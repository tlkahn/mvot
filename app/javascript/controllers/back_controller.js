import { Controller } from "@hotwired/stimulus"
import { previousPage, rememberPage } from "visited_pages"

// The back button in the header. Without a previous page it is a link to the fallback.
export default class extends Controller {
  static targets = ["label"]
  static values = { title: String, fallbackUrl: String, fallbackLabel: String }

  connect() {
    this.update()
  }

  update() {
    rememberPage(this.titleValue)
    const previous = previousPage()
    const label = previous ? previous.title || "Back" : this.fallbackLabelValue

    this.element.hidden = !previous && !this.fallbackUrlValue
    this.element.href = previous?.url || this.fallbackUrlValue || "/"
    this.element.setAttribute("aria-label", label === "Back" ? label : `Back to ${label}`)
    this.labelTarget.textContent = label
  }

  go(event) {
    const previous = previousPage()
    if (!previous || event.metaKey || event.ctrlKey || event.shiftKey) return

    event.preventDefault()
    history.go(-previous.steps)
  }
}
