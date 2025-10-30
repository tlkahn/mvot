import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["dropdown"]

  connect() {
    // Close dropdown when clicking outside
    this.boundClickOutside = this.clickOutside.bind(this)
  }

  disconnect() {
    document.removeEventListener("click", this.boundClickOutside)
  }

  toggle(event) {
    event.stopPropagation()
    const isExpanded = this.element.querySelector(".user-menu-toggle").getAttribute("aria-expanded") === "true"

    if (isExpanded) {
      this.close()
    } else {
      this.open()
    }
  }

  open() {
    this.dropdownTarget.classList.add("active")
    this.element.querySelector(".user-menu-toggle").setAttribute("aria-expanded", "true")

    // Add click listener to close when clicking outside
    setTimeout(() => {
      document.addEventListener("click", this.boundClickOutside)
    }, 0)
  }

  close() {
    this.dropdownTarget.classList.remove("active")
    this.element.querySelector(".user-menu-toggle").setAttribute("aria-expanded", "false")
    document.removeEventListener("click", this.boundClickOutside)
  }

  clickOutside(event) {
    if (!this.element.contains(event.target)) {
      this.close()
    }
  }
}
