class GemFeature < ApplicationRecord
  belongs_to :ruby_gem
  belongs_to :feature_tag

  validates :relevance_score, numericality: { only_integer: true, greater_than_or_equal_to: 1, less_than_or_equal_to: 100 }
  validates :feature_tag_id, uniqueness: { scope: :ruby_gem_id }

  after_commit :refresh_ruby_gem_search_vector

  private

  def refresh_ruby_gem_search_vector
    ruby_gem&.refresh_search_vector! unless ruby_gem&.destroyed?
  end
end
