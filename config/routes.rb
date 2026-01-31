Rails.application.routes.draw do
  # Static pages
  get "about", to: "pages#about"

  # Authentication routes
  get    "login",  to: "sessions#new"
  post   "login",  to: "sessions#create"
  delete "logout", to: "sessions#destroy"

  get  "signup", to: "registrations#new"
  post "signup", to: "registrations#create"

  # Email verification
  get "verify_email/:token", to: "email_verifications#show", as: :verify_email
  post "resend_verification", to: "email_verifications#create", as: :resend_verification

  # Password reset
  get   "password_reset",             to: "password_resets#new",    as: :new_password_reset
  post  "password_reset",             to: "password_resets#create"
  get   "password_reset/:token/edit", to: "password_resets#edit",   as: :edit_password_reset
  patch "password_reset/:token/edit", to: "password_resets#update"

  # Password change (when logged in)
  get   "password", to: "passwords#edit"
  patch "password", to: "passwords#update"

  resources :translation_works
  resources :works do
    member do
      get :export_latex
      get :export_pdf
      post :generate_pdf
      post :generate_latex
    end
    collection do
      get :edit_all
      patch :update_all
    end
  end
  resources :items do
    resource :history, only: [ :show ], controller: "histories"
  end
  resources :originals do
    resource :history, only: [ :show ], controller: "histories"
  end
  resources :translations do
    resource :history, only: [ :show ], controller: "histories"
  end
  resources :readings, only: [ :index ]
  resources :works do
    resources :lines, shallow: true
    resources :manuscripts, shallow: true do
      member do
        get :readings
      end
    end
  end
  resources :lines do
    member do
      get :export_latex
      post :ingest  # POST /lines/:id/ingest
      post :adopt_variant  # POST /lines/:id/adopt_variant
      delete :unadopt_variant  # DELETE /lines/:id/unadopt_variant
    end
    resource :history, only: [ :show ], controller: "histories"
    resources :readings, shallow: true do
      member do
        post :generate_editorial_notes  # POST /readings/:id/generate_editorial_notes
      end
      resource :history, only: [ :show ], controller: "histories"
    end
    collection do
      post :analyze_text  # POST /lines/analyze_text
    end
  end
  get "/words/:lemma", to: "items#browse", as: :query_word_entry
  get "/search", to: "search#index", as: :search
  post "/search/analyze", to: "search#analyze", as: :analyze_search

  # Sanskrit Fragments - analyze arbitrary Sanskrit paragraphs
  resources :sanskrit_fragments, only: [ :index, :show ] do
    collection do
      get :analyze   # GET /sanskrit_fragments/analyze?paragraphs[]=...
      post :analyze  # POST /sanskrit_fragments/analyze
      post :analyze_text  # POST /sanskrit_fragments/analyze_text
    end
  end

  # Admin routes
  namespace :admin do
    resources :markdown_imports, only: [ :new, :create ]
    post :transliterate_file, to: "transliterations#convert"
    post :transliterate_text, to: "transliterations#text"
    resources :users, only: [ :index, :edit, :update ] do
      member do
        post :reset_password
      end
    end
    resources :versions, only: [ :index, :show, :destroy ] do
      collection do
        get :trash
      end
      member do
        post :restore
        delete :permanently_delete
      end
      resources :comments, controller: "version_comments", only: [ :create, :update, :destroy ]
    end
  end

  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  # Root is login page - authenticated users are redirected to works
  root "sessions#new"
end
