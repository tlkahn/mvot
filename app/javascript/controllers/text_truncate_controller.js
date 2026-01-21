import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="text-truncate"
export default class extends Controller {
  static targets = ["content", "toggle"]
  static values = { expanded: Boolean }

  connect() {
    this.expandedValue = false
    this.checkOverflow()
  }

  checkOverflow() {
    const content = this.contentTarget
    // Check if content is overflowing (truncated)
    const isOverflowing = content.scrollHeight > content.clientHeight

    if (this.hasToggleTarget) {
      this.toggleTarget.classList.toggle("hidden", !isOverflowing)
    }
  }

  toggle() {
    this.expandedValue = !this.expandedValue
    this.contentTarget.classList.toggle("expanded", this.expandedValue)

    if (this.hasToggleTarget) {
      this.toggleTarget.textContent = this.expandedValue ? "show less" : "show more"
    }
  }
}
