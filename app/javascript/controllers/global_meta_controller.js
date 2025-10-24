// app/javascript/controllers/global_meta_controller.js
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["btn"]

  connect() {
    // Restore state from localStorage, default to hidden
    const savedState = localStorage.getItem("meta-state")
    const isHidden = savedState === null ? true : savedState === "hidden"

    if (isHidden) {
      document.body.classList.add("meta-hidden")
    } else {
      document.body.classList.remove("meta-hidden")
    }

    this.sync()
  }

  toggle(e) {
    e.preventDefault()
    document.body.classList.toggle("meta-hidden")
    this.saveState()
    this.sync()
  }

  saveState() {
    const hidden = document.body.classList.contains("meta-hidden")
    localStorage.setItem("meta-state", hidden ? "hidden" : "visible")
  }

  sync() {
    const hidden = document.body.classList.contains("meta-hidden")
    if (this.hasBtnTarget) {
      // Update only the icon span (first child)
      const iconSpan = this.btnTarget.querySelector("span:first-child")
      if (iconSpan) {
        iconSpan.textContent = hidden ? "▶" : "▼"
      } else {
        // Fallback for old structure
        this.btnTarget.innerHTML = hidden ? "▶" : "▼"
      }
      this.btnTarget.setAttribute("aria-pressed", hidden ? "true" : "false")
      this.btnTarget.setAttribute("aria-label", hidden ? "Show meta" : "Hide meta")
    }
    this.dispatch("changed", { bubbles: true, detail: { hidden } })
  }
}
