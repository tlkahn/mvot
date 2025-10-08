import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="category-dropdown"
export default class extends Controller {
  static targets = ["button", "content"]

  connect() {
    // Initialize all dropdowns as open
    this.buttonTargets.forEach((button, index) => {
      button.classList.add("active")
      this.contentTargets[index].classList.add("active")
    })
  }

  toggle(event) {
    const button = event.currentTarget
    const index = this.buttonTargets.indexOf(button)
    const content = this.contentTargets[index]

    // Toggle active state
    button.classList.toggle("active")
    content.classList.toggle("active")
  }
}
