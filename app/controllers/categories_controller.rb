class CategoriesController < ApplicationController
  allow_unauthenticated_access

  def show
    @category = Category.find_by!(slug: params[:slug])
    @categories = Category.ordered
    @query = params[:q].to_s.strip

    scope = @category.ruby_gems.search_by_feature(@query)
    @ruby_gems = scope.limit(60).to_a
    ActiveRecord::Associations::Preloader.new(
      records: @ruby_gems,
      associations: [ :category, :feature_tags ]
    ).call
  end
end
