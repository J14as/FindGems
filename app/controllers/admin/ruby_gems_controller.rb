module Admin
  class RubyGemsController < BaseController
    before_action :set_ruby_gem, only: %i[edit update destroy sync]
    before_action :load_categories, only: %i[new create edit update]

    def index
      @query = params[:q].to_s.strip
      scope = RubyGem.search_by_feature(@query)
      @ruby_gems = scope.limit(100).to_a
      ActiveRecord::Associations::Preloader.new(
        records: @ruby_gems,
        associations: [ :category, :feature_tags ]
      ).call
    end

    def new
      @ruby_gem = RubyGem.new(name: params[:name], maintenance_status: :active)
    end

    def create
      @ruby_gem = RubyGem.new(ruby_gem_params)

      if @ruby_gem.save
        SyncGemMetadataJob.perform_later(@ruby_gem.id)
        redirect_to admin_ruby_gems_path, notice: "Created '#{@ruby_gem.name}' and queued RubyGems.org metadata sync."
      else
        render :new, status: :unprocessable_entity
      end
    end

    def edit
    end

    def update
      if @ruby_gem.update(ruby_gem_params)
        SyncGemMetadataJob.perform_later(@ruby_gem.id)
        redirect_to admin_ruby_gems_path, notice: "Updated '#{@ruby_gem.name}' and queued RubyGems.org metadata sync."
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      name = @ruby_gem.name
      @ruby_gem.destroy!
      redirect_to admin_ruby_gems_path, notice: "Removed '#{name}' from the directory."
    end

    def sync
      result = RubygemsSyncService.new(@ruby_gem).call

      respond_to do |format|
        format.turbo_stream do
          @sync_result = result
          render :sync
        end
        format.html do
          if result.success?
            redirect_to admin_ruby_gems_path, notice: "Synced '#{@ruby_gem.name}' (v#{@ruby_gem.latest_version})."
          else
            redirect_to admin_ruby_gems_path, alert: "Sync failed for '#{@ruby_gem.name}': #{result.error}"
          end
        end
      end
    end

    def fetch_rubygems_info
      result = RubygemsSyncService.fetch_metadata(params[:name])

      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.replace(
            "rubygems_fetch_panel",
            partial: "admin/ruby_gems/fetch_result",
            locals: { result: result }
          )
        end
        format.json do
          if result.success?
            render json: result.data
          else
            render json: { error: result.error }, status: :unprocessable_entity
          end
        end
      end
    end

    def preview_markdown
      @markdown_html = helpers.render_markdown(params[:content].to_s)
      @target_id = params[:target_id].presence || "markdown_preview_output"

      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.update(@target_id, @markdown_html)
        end
        format.html do
          render html: @markdown_html
        end
      end
    end

    private

    def set_ruby_gem
      @ruby_gem = RubyGem.find_by!(slug: params[:slug])
    end

    def load_categories
      @categories = Category.ordered
    end

    def ruby_gem_params
      params.require(:ruby_gem).permit(
        :name,
        :slug,
        :category_id,
        :tagline,
        :problem_solved,
        :install_command,
        :quick_start_guide,
        :when_to_use,
        :rails_builtin_alternative,
        :official_docs_url,
        :github_url,
        :rubygems_url,
        :latest_version,
        :downloads_count,
        :stars_count,
        :last_release_at,
        :maintenance_status,
        :featured,
        :feature_tag_list
      )
    end
  end
end
