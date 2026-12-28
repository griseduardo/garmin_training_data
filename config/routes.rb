Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  get "activity_types" => "activity_types#index", as: :activity_types
  post "activity_types/sync" => "activity_types#sync", as: :sync_activity_types
  get "activities" => "activities#index", as: :activities
  post "activities/sync" => "activities#sync", as: :sync_activities

  # Defines the root path route ("/")
  # root "posts#index"
end
