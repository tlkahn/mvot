import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["display", "form", "input", "editBtn"]

  toggleEdit() {
    this.displayTarget.classList.toggle("hidden")
    this.formTarget.classList.toggle("hidden")
    this.editBtnTarget.textContent = this.formTarget.classList.contains("hidden") ? "Edit" : "Cancel"
    if (!this.formTarget.classList.contains("hidden")) {
      this.inputTarget.focus()
    }
  }

  cancel() {
    this.displayTarget.classList.remove("hidden")
    this.formTarget.classList.add("hidden")
    this.editBtnTarget.textContent = "Edit"
  }

  submitEnd(event) {
    if (event.detail.success) {
      this.cancel()
    }
  }
}
