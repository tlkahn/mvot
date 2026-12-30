// app/javascript/controllers/global_meta_controller.js
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["label"]
  static values = { always: Boolean }

  connect() {
    // Restore state from localStorage, default to hidden. Some pages always show the meta data.
    const savedState = localStorage.getItem("meta-state")
    const isHidden = !this.alwaysValue && (savedState === null || savedState === "hidden")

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
