// app/javascript/controllers/global_meta_controller.js
import { Controller } from "@hotwired/stimulus"

// One button to toggle ALL meta (work/locus/translation/details) across the page
export default class extends Controller {
  static targets = ["btn"]

  connect() {
    this.sync()
  }

  toggle(e) {
    e.preventDefault()
    document.body.classList.toggle("meta-hidden")
    this.sync()
  }

  sync() {
    const hidden = document.body.classList.contains("meta-hidden")
    if (this.hasBtnTarget) {
      this.btnTarget.textContent = hidden ? "Show meta" : "Hide meta"
      this.btnTarget.setAttribute("aria-pressed", hidden ? "true" : "false")
    }
  }
}
