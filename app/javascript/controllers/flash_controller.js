import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="flash"
export default class extends Controller {
  dismiss() {
    this.element.style.opacity = "0"

    // Wait for fade-out transition to complete before removing
    setTimeout(() => {
      this.element.remove()
    }, 300)
  }
}
