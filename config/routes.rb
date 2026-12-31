Rails.application.routes.draw do
  # Static pages
  get "about", to: "pages#about"
  resource :settings, only: [ :show, :update ]

  resources :translation_works
  resources :works, except: [ :new, :create ] do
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
    resources :lines, only: [ :index ]
    resources :manuscripts, shallow: true do
      member do
        get :readings
      end
    end
  end
  resources :items, except: [ :index, :new, :create ] do
    resource :history, only: [ :show ], controller: "histories"
  end
  resources :originals, only: [] do
    resource :history, only: [ :show ], controller: "histories"
  end
  resources :translations, only: [] do
    resource :history, only: [ :show ], controller: "histories"
  end
  resources :readings, only: [ :index ]
  resources :lines, except: [ :index, :new, :create ] do
    member do
      get :export_latex
      post :ingest  # POST /lines/:id/ingest
    end
    resource :history, only: [ :show ], controller: "histories"
    resources :readings, shallow: true do
      resource :history, only: [ :show ], controller: "histories"
    end
    collection do
      post :analyze_text  # POST /lines/analyze_text
    end
  end
  get "/lines/:line_id/witnesses/:manuscript_id", to: "witnesses#show", as: :line_witness
  get "/manuscript_images/:name", to: "manuscript_images#show", as: :manuscript_image, format: false, constraints: { name: /\h{64}\.(jpg|png)/ }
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
    post :transliterate_file, to: "transliterations#convert"
    post :transliterate_text, to: "transliterations#text"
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
  root "works#index"
end
