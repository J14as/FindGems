class GemsController < ApplicationController
  allow_unauthenticated_access

  def index
    @query = params[:q].to_s.strip
    @intent = IntentQueryParser.parse(@query)
    @sort = params[:sort].presence || (@query.present? ? "relevance" : "featured")
    @active_only = params[:active_only] == "1"
    @with_rails_alt = params[:with_rails_alt] == "1"
    @selected_category = Category.find_by(slug: params[:category]) if params[:category].present?
    @selected_tag = FeatureTag.find_by(slug: params[:tag]) if params[:tag].present?

    @categories = Category.ordered.left_joins(:ruby_gems)
                          .select("categories.*, COUNT(ruby_gems.id) AS ruby_gems_count")
                          .group("categories.id")
    @popular_tags = FeatureTag.popular(10)

    scope = RubyGem.search_by_feature(@query)
    scope = scope.where(category: @selected_category) if @selected_category.present?
    scope = scope.active if @active_only
    scope = scope.where.not(rails_builtin_alternative: [ nil, "" ]) if @with_rails_alt

    if @selected_tag.present?
      scope = scope.where(id: RubyGem.joins(:feature_tags).where(feature_tags: { id: @selected_tag.id }).select(:id))
    end

    scope = apply_sort(scope, @sort, @query)

    @ruby_gems = scope.limit(60).to_a
    ActiveRecord::Associations::Preloader.new(
      records: @ruby_gems,
      associations: [ :category, :feature_tags ]
    ).call

    @live_gems = if @query.present? && !@with_rails_alt
      RubygemsSyncService.search_live(@query, exclude_names: @ruby_gems.map(&:name), limit: 18, sort: @sort)
    else
      []
    end
  end

  def show
    @ruby_gem = RubyGem.includes(:category, :feature_tags, :gem_features).find_by(slug: params[:slug]) ||
                RubyGem.includes(:category, :feature_tags, :gem_features).find_by("LOWER(name) = LOWER(?)", params[:slug])

    if @ruby_gem
      if @ruby_gem.updated_at < 6.hours.ago
        SyncGemMetadataJob.perform_later(@ruby_gem.id)
      end

      @related_gems = RubyGem.includes(:category, :feature_tags)
                             .where(category: @ruby_gem.category)
                             .where.not(id: @ruby_gem.id)
                             .featured_first
                             .limit(3)

      if turbo_frame_request_id == "gem_drawer"
        render partial: "gems/drawer", locals: { ruby_gem: @ruby_gem, related_gems: @related_gems }
      end
    else
      result = Rails.cache.fetch("rubygems_live_gem/#{params[:slug].downcase}", expires_in: 5.minutes) do
        RubygemsSyncService.fetch_metadata(params[:slug])
      end
      raise ActiveRecord::RecordNotFound, "Gem not found" unless result.success?

      @live_gem = result.data
      if turbo_frame_request_id == "gem_drawer"
        render partial: "gems/live_drawer", locals: { live_gem: @live_gem }
      else
        render :live_show
      end
    end
  end

  def compare
    names = params[:gems].to_s.split(",").map(&:strip).reject(&:blank?).uniq.first(3)
    @compared_items = names.filter_map { |name| resolve_gem_for_comparison(name) }
  end

  private

  def apply_sort(scope, sort, query)
    case sort
    when "downloads"
      scope.reorder(downloads_count: :desc, name: :asc)
    when "recent"
      scope.reorder(Arel.sql("ruby_gems.last_release_at DESC NULLS LAST, ruby_gems.downloads_count DESC"))
    when "featured"
      query.present? ? scope : scope.reorder(featured: :desc, downloads_count: :desc, name: :asc)
    else
      scope
    end
  end

  def resolve_gem_for_comparison(name)
    curated = RubyGem.includes(:category, :feature_tags).find_by(slug: name) ||
              RubyGem.includes(:category, :feature_tags).find_by("LOWER(name) = LOWER(?)", name)

    if curated
      return {
        curated: true,
        record: curated,
        name: curated.name,
        slug: curated.slug,
        category_name: curated.category.name,
        tagline: curated.tagline,
        latest_version: curated.latest_version,
        downloads_count: curated.downloads_count,
        last_release_at: curated.last_release_at,
        maintenance_status: curated.maintenance_status,
        install_command: curated.install_command,
        feature_tags: curated.feature_tags.pluck(:name),
        when_to_use: curated.when_to_use,
        rails_builtin_alternative: curated.rails_builtin_alternative,
        rubygems_url: curated.rubygems_url,
        github_url: curated.github_url
      }
    end

    result = Rails.cache.fetch("rubygems_live_gem/#{name.downcase}", expires_in: 5.minutes) do
      RubygemsSyncService.fetch_metadata(name)
    end
    return nil unless result.success?

    live = result.data
    {
      curated: false,
      name: live[:name],
      slug: live[:name],
      category_name: "RubyGems.org Live",
      tagline: live[:summary],
      latest_version: live[:latest_version],
      downloads_count: live[:downloads_count],
      last_release_at: live[:last_release_at],
      maintenance_status: "active",
      install_command: live[:install_command],
      feature_tags: [],
      when_to_use: nil,
      rails_builtin_alternative: nil,
      rubygems_url: live[:rubygems_url],
      github_url: live[:github_url]
    }
  end
end
