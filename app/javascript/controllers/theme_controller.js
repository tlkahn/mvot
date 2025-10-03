import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="theme"
export default class extends Controller {
  static targets = ["icon"]

  connect() {
    // Load saved theme preference or default to light
    const savedTheme = localStorage.getItem("theme") || "light"
    this.setTheme(savedTheme)
  }

  toggle() {
    const currentTheme = document.documentElement.getAttribute("data-theme")
    const newTheme = currentTheme === "night" ? "light" : "night"
    this.setTheme(newTheme)
    localStorage.setItem("theme", newTheme)
  }

  setTheme(theme) {
    if (theme === "night") {
      document.documentElement.setAttribute("data-theme", "night")
      this.iconTarget.textContent = "☀"
    } else {
      document.documentElement.removeAttribute("data-theme")
      this.iconTarget.textContent = "☾"
    }
  }
}
