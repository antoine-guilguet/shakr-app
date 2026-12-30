Rails.application.routes.draw do
  devise_for :users, controllers: { registrations: "users/registrations" }

  get "up" => "rails/health#show", as: :rails_health_check

  resources :recipes do
    resources :notes, only: :destroy, controller: "recipe_notes"
  end
  resources :realtime_sessions, only: :create
  namespace :agent do
    post "tools/:name", to: "tools#create", as: :tool
  end
  get "voice", to: "voice#show", as: :voice
  get "home", to: "home#index"

  # Signed-in users land on the voice agent, everyone else on the marketing page.
  authenticated :user do
    root "voice#show", as: :authenticated_root
  end
  root "home#index"
end
