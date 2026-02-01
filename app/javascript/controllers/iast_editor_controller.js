// app/javascript/controllers/iast_editor_controller.js
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["display", "editor", "textarea", "saveButton", "cancelButton"]
  static values = { lineId: Number, iast: String }

  connect() {
    this.originalContent = this.iastValue || ""
  }

  edit(e) {
    if (e) { e.preventDefault(); e.stopPropagation() }

    // Hide display, show editor
    this.displayTarget.classList.add("hidden")
    this.editorTarget.classList.remove("hidden")

    // Set textarea content and focus it
    this.textareaTarget.value = this.originalContent
    this.textareaTarget.focus()

    // Auto-resize textarea to fit content
    this.resizeTextarea()
  }

  cancel(e) {
    if (e) { e.preventDefault(); e.stopPropagation() }

    // Reset textarea to original content
    this.textareaTarget.value = this.originalContent

    // Hide editor, show display
    this.editorTarget.classList.add("hidden")
    this.displayTarget.classList.remove("hidden")
  }

  async save(e) {
    if (e) { e.preventDefault(); e.stopPropagation() }

    const newContent = this.textareaTarget.value
    let saveSucceeded = false

    // Disable buttons while saving
    this.saveButtonTarget.disabled = true
    this.cancelButtonTarget.disabled = true
    this.saveButtonTarget.textContent = "Saving..."

    try {
      const response = await fetch(`/lines/${this.lineIdValue}`, {
        method: "PATCH",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": this.csrfToken(),
          "Accept": "application/json"
        },
        body: JSON.stringify({
          line: {
            iast: newContent
          }
        })
      })

      if (!response.ok) {
        const errorData = await response.json().catch(() => ({}))
        throw new Error(errorData.errors?.join(", ") || `HTTP error! status: ${response.status}`)
      }

      const data = await response.json()

      // Update the original content
      this.originalContent = newContent
      this.iastValue = newContent

      // Update all script displays with server-generated values
      this.updateScriptDisplays(data)

      // Hide editor, show display
      this.editorTarget.classList.add("hidden")
      this.displayTarget.classList.remove("hidden")

      saveSucceeded = true

    } catch (error) {
      console.error("Failed to save IAST:", error)
      alert(`Failed to save: ${error.message}`)
    } finally {
      // Re-enable buttons
      this.saveButtonTarget.disabled = false
      this.cancelButtonTarget.disabled = false
      this.saveButtonTarget.textContent = "Save"
    }

    // Show success feedback
    if (saveSucceeded) {
      this.showFeedback("Saved")
    }
  }

  updateScriptDisplays(data) {
    // Find the text paragraph in the display target
    const textP = this.displayTarget.querySelector("p")
    if (textP) {
      // Update data attributes with new script values
      textP.dataset.devanagari = data.raw_line || ""
      textP.dataset.iast = data.iast || ""
      textP.dataset.sharada = data.sharada || ""

      // Update displayed text based on current script selection
      // Check which script is currently active by looking at radio buttons
      const lineCard = this.element.closest(".line-card")
      if (lineCard) {
        const checkedRadio = lineCard.querySelector(".line-script-radio:checked")
        const currentScript = checkedRadio?.value || "devanagari"
        textP.textContent = textP.dataset[currentScript] || data.raw_line
      } else {
        // Default to Devanagari
        textP.textContent = data.raw_line
      }
    }
  }

  resizeTextarea() {
    const textarea = this.textareaTarget
    textarea.style.height = "auto"
    textarea.style.height = Math.max(textarea.scrollHeight, 60) + "px"
  }

  handleKeydown(e) {
    // Save on Cmd/Ctrl + Enter
    if ((e.metaKey || e.ctrlKey) && e.key === "Enter") {
      e.preventDefault()
      this.save(e)
    }

    // Cancel on Escape
    if (e.key === "Escape") {
      e.preventDefault()
      this.cancel(e)
    }
  }

  csrfToken() {
    const meta = document.querySelector('meta[name="csrf-token"]')
    return meta ? meta.content : ""
  }

  showFeedback(message) {
    const originalText = this.saveButtonTarget.textContent
    this.saveButtonTarget.textContent = message
    setTimeout(() => {
      this.saveButtonTarget.textContent = originalText
    }, 1500)
  }
}
