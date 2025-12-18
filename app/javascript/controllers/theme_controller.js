import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="theme"
export default class extends Controller {
  static targets = ["icon"]

  connect() {
    // Set up system theme preference detection
    this.systemThemeQuery = window.matchMedia('(prefers-color-scheme: dark)')
    this.handleSystemThemeChange = this.handleSystemThemeChange.bind(this)
    this.systemThemeQuery.addEventListener('change', this.handleSystemThemeChange)

    // Load saved theme preference or follow system preference
    const savedTheme = localStorage.getItem("theme")
    if (savedTheme) {
      this.setTheme(savedTheme)
    } else {
      // No saved preference - follow system
      this.setTheme(this.getSystemTheme())
    }
  }

  disconnect() {
    if (this.systemThemeQuery) {
      this.systemThemeQuery.removeEventListener('change', this.handleSystemThemeChange)
    }
  }

  getSystemTheme() {
    return this.systemThemeQuery?.matches ? "night" : "light"
  }

  handleSystemThemeChange() {
    // Only auto-switch if user hasn't set a manual preference
    if (!localStorage.getItem("theme")) {
      this.setTheme(this.getSystemTheme())
    }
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
      if (this.hasIconTarget) this.iconTarget.textContent = "☀"
    } else {
      document.documentElement.removeAttribute("data-theme")
      if (this.hasIconTarget) this.iconTarget.textContent = "☾"
    }
  }
}
