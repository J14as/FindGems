Rails.application.routes.draw do
  root "gems#index"

  get "compare", to: "gems#compare", as: :compare_gems
  resources :gems, only: %i[index show], param: :slug, constraints: { slug: /[^\/]+/ }
  resources :categories, only: :show, param: :slug

  resource :session
  resources :passwords, param: :token

  namespace :admin do
    root to: "ruby_gems#index"
    resources :ruby_gems, param: :slug do
      collection do
        post :fetch_rubygems_info
        post :preview_markdown
      end
      member do
        post :sync
      end
    end
  end

  get "up" => "rails/health#show", as: :rails_health_check
end
