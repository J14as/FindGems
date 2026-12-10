class RubyGem < ApplicationRecord
  belongs_to :category
  has_many :gem_features, dependent: :destroy
  has_many :feature_tags, through: :gem_features

  enum :maintenance_status, {
    active: 0,
    maintenance_mode: 1,
    deprecated: 2
  }, default: :active

  attr_writer :feature_tag_list

  before_validation :normalize_defaults
  after_save :sync_feature_tag_list
  after_commit :refresh_search_vector!, on: %i[create update]

  validates :name, presence: true, uniqueness: { case_sensitive: false }
  validates :slug, presence: true, uniqueness: true
  validates :tagline, presence: true, length: { maximum: 220 }
  validates :problem_solved, presence: true

  scope :featured_first, -> { order(featured: :desc, downloads_count: :desc, name: :asc) }
  scope :by_category, ->(category) { category.present? ? where(category: category) : all }

  def to_param
    slug
  end

  def feature_tag_list
    return @feature_tag_list if defined?(@feature_tag_list) && !@feature_tag_list.nil?

    feature_tags.order(:name).pluck(:name).join(", ")
  end

  def ordered_feature_tags
    feature_tags
      .select("feature_tags.*, gem_features.relevance_score AS relevance_score")
      .order("gem_features.relevance_score DESC, feature_tags.name ASC")
  end

  def refresh_search_vector!
    return unless persisted?

    tag_names = feature_tags.reload.pluck(:name).join(" ")
    conn = self.class.connection

    sql = <<~SQL.squish
      UPDATE ruby_gems
      SET search_vector = (
        setweight(to_tsvector('english', #{conn.quote(name.to_s)} || ' ' || #{conn.quote(tag_names)}), 'A') ||
        setweight(to_tsvector('english', #{conn.quote(tagline.to_s)}), 'B') ||
        setweight(to_tsvector('english', #{conn.quote(problem_solved.to_s)} || ' ' || #{conn.quote(rails_builtin_alternative.to_s)}), 'C') ||
        setweight(to_tsvector('english', #{conn.quote(when_to_use.to_s)} || ' ' || #{conn.quote(quick_start_guide.to_s)}), 'D')
      )
      WHERE id = #{conn.quote(id)}
    SQL

    conn.execute(sql)
  end

  def self.search_by_feature(raw_query)
    query = raw_query.to_s.strip.squeeze(" ")
    return featured_first if query.blank?

    intent = IntentQueryParser.parse(query)
    conn = connection
    quoted_query = conn.quote(query)
    like_pattern = conn.quote("%#{sanitize_sql_like(query)}%")
    tsquery_sql = "websearch_to_tsquery('english', #{quoted_query})"

    or_tokens = (intent.core_tokens + intent.expanded_tokens).map { |t| t.gsub(/[^a-z0-9]/i, "") }.select { |t| t.length >= 2 }.uniq
    or_tsquery_sql = if or_tokens.any?
      "to_tsquery('english', #{conn.quote(or_tokens.map { |t| "#{t}:*" }.join(' | '))})"
    else
      tsquery_sql
    end

    core_phrase = intent.core_tokens.join(" ")
    core_like_pattern = core_phrase.present? ? conn.quote("%#{sanitize_sql_like(core_phrase)}%") : like_pattern

    tag_exact_sql = "MAX(CASE WHEN LOWER(feature_tags.name) = LOWER(#{quoted_query}) THEN 120 + gem_features.relevance_score ELSE 0 END)"
    tag_partial_sql = "MAX(CASE WHEN feature_tags.name ILIKE #{like_pattern} OR feature_tags.name ILIKE #{core_like_pattern} THEN 60 + gem_features.relevance_score ELSE 0 END)"
    tag_trgm_sql = "COALESCE(MAX(similarity(feature_tags.name, #{quoted_query})), 0) * 50"

    name_exact_sql = "CASE WHEN LOWER(ruby_gems.name) = LOWER(#{quoted_query}) THEN 100 ELSE 0 END"
    name_partial_sql = "CASE WHEN ruby_gems.name ILIKE #{like_pattern} OR ruby_gems.name ILIKE #{core_like_pattern} THEN 35 ELSE 0 END"
    tagline_partial_sql = "CASE WHEN ruby_gems.tagline ILIKE #{like_pattern} OR ruby_gems.tagline ILIKE #{core_like_pattern} THEN 25 ELSE 0 END"
    problem_partial_sql = "CASE WHEN ruby_gems.problem_solved ILIKE #{like_pattern} OR ruby_gems.problem_solved ILIKE #{core_like_pattern} THEN 15 ELSE 0 END"
    builtin_partial_sql = "CASE WHEN COALESCE(ruby_gems.rails_builtin_alternative, '') ILIKE #{like_pattern} THEN 12 ELSE 0 END"

    fts_rank_sql = "COALESCE(ts_rank_cd(ruby_gems.search_vector, #{tsquery_sql}), 0) * 50 + COALESCE(ts_rank_cd(ruby_gems.search_vector, #{or_tsquery_sql}), 0) * 18"
    trgm_rank_sql = "GREATEST(similarity(ruby_gems.name, #{quoted_query}) * 35, similarity(ruby_gems.tagline, #{quoted_query}) * 25)"

    total_rank_sql = <<~SQL.squish
      (
        #{tag_exact_sql} +
        #{tag_partial_sql} +
        #{tag_trgm_sql} +
        #{name_exact_sql} +
        #{name_partial_sql} +
        #{tagline_partial_sql} +
        #{problem_partial_sql} +
        #{builtin_partial_sql} +
        #{fts_rank_sql} +
        #{trgm_rank_sql}
      )
    SQL

    where_sql = <<~SQL.squish
      ruby_gems.search_vector @@ #{tsquery_sql}
      OR ruby_gems.search_vector @@ #{or_tsquery_sql}
      OR ruby_gems.name ILIKE #{like_pattern}
      OR ruby_gems.name ILIKE #{core_like_pattern}
      OR ruby_gems.tagline ILIKE #{like_pattern}
      OR ruby_gems.tagline ILIKE #{core_like_pattern}
      OR ruby_gems.problem_solved ILIKE #{like_pattern}
      OR ruby_gems.problem_solved ILIKE #{core_like_pattern}
      OR COALESCE(ruby_gems.rails_builtin_alternative, '') ILIKE #{like_pattern}
      OR feature_tags.name ILIKE #{like_pattern}
      OR feature_tags.name ILIKE #{core_like_pattern}
      OR similarity(ruby_gems.name, #{quoted_query}) > 0.25
      OR similarity(ruby_gems.tagline, #{quoted_query}) > 0.2
      OR similarity(feature_tags.name, #{quoted_query}) > 0.25
    SQL

    left_joins(gem_features: :feature_tag)
      .where(where_sql)
      .group("ruby_gems.id")
      .select("ruby_gems.*, #{total_rank_sql} AS search_rank")
      .order(Arel.sql("search_rank DESC, ruby_gems.featured DESC, ruby_gems.downloads_count DESC, ruby_gems.name ASC"))
  end

  private

  def normalize_defaults
    self.name = name.to_s.strip if name.present?
    self.slug = name.to_s.parameterize if slug.blank? && name.present?
    self.install_command = "bundle add #{name}" if install_command.blank? && name.present?
    self.rubygems_url = "https://rubygems.org/gems/#{name}" if rubygems_url.blank? && name.present?
  end

  def sync_feature_tag_list
    return unless defined?(@feature_tag_list) && !@feature_tag_list.nil?

    tag_names = @feature_tag_list.to_s.split(",").map { |t| t.strip.squeeze(" ") }.reject(&:blank?).uniq(&:downcase)
    desired_tags = tag_names.map do |tag_name|
      FeatureTag.where("LOWER(name) = LOWER(?)", tag_name).first_or_create!(name: tag_name)
    end

    desired_ids = desired_tags.map(&:id)
    gem_features.where.not(feature_tag_id: desired_ids).destroy_all

    desired_tags.each_with_index do |tag, idx|
      score = [ 100 - (idx * 5), 10 ].max
      gf = gem_features.find_or_initialize_by(feature_tag: tag)
      gf.relevance_score = score if gf.new_record?
      gf.save! if gf.changed?
    end

    remove_instance_variable(:@feature_tag_list)
  end
end
