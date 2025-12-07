// app/javascript/controllers/ai_notes_controller.js
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = {
    readingId: Number,
    url: String,
    hasNotes: Boolean
  }

  async generate(event) {
    event.preventDefault()
    event.stopPropagation()

    // Confirm if regenerating existing notes
    if (this.hasNotesValue) {
      if (!confirm("This will overwrite existing editorial notes. Continue?")) {
        return
      }
    }

    // Show loading state
    this.showLoading()

    try {
      const response = await fetch(this.urlValue, {
        method: "POST",
        headers: {
          "X-CSRF-Token": this.csrfToken(),
          "Accept": "text/vnd.turbo-stream.html, text/html, application/json"
        },
        body: new URLSearchParams({
          force: this.hasNotesValue ? "true" : "false"
        })
      })

      if (!response.ok) {
        throw new Error(`HTTP error! status: ${response.status}`)
      }

      const contentType = response.headers.get("content-type")
      if (contentType && contentType.includes("turbo-stream")) {
        // Turbo will handle the replacement automatically
        const text = await response.text()
        Turbo.renderStreamMessage(text)
      } else {
        // JSON or HTML response - just log it
        console.log("Editorial notes job enqueued for reading", this.readingIdValue)
      }
    } catch (error) {
      console.error("Failed to generate editorial notes:", error)
      this.showError(error.message)
    }
  }

  showLoading() {
    this.element.disabled = true
    this.element.classList.add("loading")
    this.element.innerHTML = '<span class="spinner">⟳</span>'
    this.element.title = "Generating notes..."
  }

  showError(message) {
    this.element.disabled = false
    this.element.classList.remove("loading")
    this.element.classList.add("btn-outline-danger")
    this.element.classList.remove("btn-outline-primary", "btn-outline-secondary")
    this.element.innerHTML = "⚠"
    this.element.title = `Error: ${message}. Click to retry.`
  }

  csrfToken() {
    const meta = document.querySelector('meta[name="csrf-token"]')
    return meta ? meta.content : ""
  }
}
