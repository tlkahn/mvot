// app/javascript/controllers/global_meta_controller.js
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["label"]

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
    this.labelTarget.textContent = hidden ? "Show Meta" : "Hide Meta"
    this.dispatch("changed", { bubbles: true, detail: { hidden } })
  }
}
