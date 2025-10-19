// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails
import "@hotwired/turbo-rails"
import "controllers"

// FOUC Prevention: Mark DOM as loading until Turbo finishes
document.documentElement.setAttribute("data-turbo-preview", "true")

// Remove loading state after Turbo load
addEventListener("turbo:load", () => {
  document.documentElement.removeAttribute("data-turbo-preview")
}, { once: false })

// Also remove on DOMContentLoaded as fallback
addEventListener("DOMContentLoaded", () => {
  document.documentElement.removeAttribute("data-turbo-preview")
}, { once: true })
