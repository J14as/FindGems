class Category < ApplicationRecord
  has_many :ruby_gems, dependent: :restrict_with_error

  before_validation :assign_slug

  validates :name, presence: true, uniqueness: { case_sensitive: false }
  validates :slug, presence: true, uniqueness: true

  scope :ordered, -> { order(:name) }

  def to_param
    slug
  end

  private

  def assign_slug
    self.slug = name.to_s.parameterize if slug.blank? && name.present?
  end
end
