import { Controller } from "@hotwired/stimulus"

// Reading mode controller - provides a distraction-free reading experience
// with larger fonts and cleaner layout for elderly users or those who prefer
// a more comfortable reading experience.
export default class extends Controller {
  static targets = ["toggle"]

  connect() {
    // Restore reading mode preference from localStorage
    const isReadingMode = localStorage.getItem("readingMode") === "true"
    if (isReadingMode) {
      this.enableReadingMode(false)
    }
    this.updateToggleState()
  }

  toggle() {
    const isCurrentlyEnabled = document.body.classList.contains("reading-mode")
    if (isCurrentlyEnabled) {
      this.disableReadingMode()
    } else {
      this.enableReadingMode(true)
    }
  }

  enableReadingMode(save = true) {
    document.body.classList.add("reading-mode")
    if (save) {
      localStorage.setItem("readingMode", "true")
    }
    this.updateToggleState()
    this.dispatchModeChange(true)
  }

  disableReadingMode() {
    document.body.classList.remove("reading-mode")
    localStorage.setItem("readingMode", "false")
    this.updateToggleState()
    this.dispatchModeChange(false)
  }

  dispatchModeChange(enabled) {
    document.dispatchEvent(new CustomEvent('reading-mode:changed', {
      detail: { enabled }
    }))
  }

  updateToggleState() {
    const isEnabled = document.body.classList.contains("reading-mode")
    if (this.hasToggleTarget) {
      this.toggleTarget.setAttribute("aria-pressed", isEnabled)
      // Update the icon/label in nav menu
      const label = this.toggleTarget.querySelector(".nav-menu-label")
      if (label) {
        label.textContent = isEnabled ? "Exit Reader" : "Reader Mode"
      }
      const icon = this.toggleTarget.querySelector("span:first-child")
      if (icon) {
        icon.textContent = isEnabled ? "✕" : "📖"
      }
    }
  }
}
