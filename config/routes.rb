Rails.application.routes.draw do
  resources :works do
    collection do
      get :edit_all
      patch :update_all
    end
  end
  resources :items
  resources :originals
  resources :works do
    resources :lines, shallow: true
  end
  resources :lines do
    post :ingest, on: :member  # POST /lines/:id/ingest
    collection do
      post :analyze_text  # POST /lines/analyze_text
    end
  end
  get "/words/:lemma", to: "items#browse", as: :query_word_entry
  get "/search", to: "search#index", as: :search
  post "/search/analyze", to: "search#analyze", as: :analyze_search

  # Authentication routes
  get "/signup", to: "registrations#new", as: :signup
  post "/signup", to: "registrations#create"
  get "/login", to: "sessions#new", as: :login
  post "/login", to: "sessions#create"
  delete "/logout", to: "sessions#destroy", as: :logout
  get "/password/edit", to: "passwords#edit", as: :edit_password
  patch "/password", to: "passwords#update", as: :update_password

  # Email verification routes
  get "/verify_email/:token", to: "email_verifications#show", as: :verify_email
  post "/resend_verification", to: "email_verifications#resend", as: :resend_verification

  # Admin routes
  namespace :admin do
    resources :markdown_imports, only: [ :new, :create ]
    resources :users, only: [ :index, :edit, :update ] do
      member do
        post :reset_password
      end
    end
  end

  # Password reset routes (user-facing)
  get "/password_reset/:token/edit", to: "password_resets#edit", as: :edit_user_password_reset
  patch "/password_reset/:token", to: "password_resets#update", as: :update_user_password_reset

  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  root "works#index"
end
