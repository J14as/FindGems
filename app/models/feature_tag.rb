class FeatureTag < ApplicationRecord
  has_many :gem_features, dependent: :destroy
  has_many :ruby_gems, through: :gem_features

  before_validation :normalize_name_and_slug

  validates :name, presence: true, uniqueness: { case_sensitive: false }
  validates :slug, presence: true, uniqueness: true

  scope :ordered, -> { order(:name) }
  scope :popular, lambda { |limit = 10|
    left_joins(:gem_features)
      .group("feature_tags.id")
      .order(Arel.sql("COUNT(gem_features.id) DESC, feature_tags.name ASC"))
      .limit(limit)
  }

  def to_param
    slug
  end

  private

  def normalize_name_and_slug
    self.name = name.to_s.strip.squeeze(" ") if name.present?
    self.slug = name.to_s.parameterize if slug.blank? && name.present?
  end
end
