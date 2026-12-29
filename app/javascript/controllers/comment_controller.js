import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["display", "form", "input", "editBtn"]

  toggleEdit() {
    this.showForm(this.formTarget.classList.contains("hidden"))
  }

  cancel() {
    this.showForm(false)
  }

  submitEnd(event) {
    if (event.detail.success) {
      this.cancel()
    }
  }

  showForm(open) {
    this.displayTarget.classList.toggle("hidden", open)
    this.formTarget.classList.toggle("hidden", !open)
    this.editBtnTarget.setAttribute("aria-pressed", open)
    if (open) this.inputTarget.focus()
  }
}
