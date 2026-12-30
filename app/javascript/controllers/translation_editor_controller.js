// app/javascript/controllers/translation_editor_controller.js
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["display", "editor", "textarea", "saveButton", "cancelButton"]
  static values = { lineId: Number, translationEn: String }

  connect() {
    this.originalContent = this.translationEnValue || ""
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
            translation_en: newContent
          }
        })
      })

      if (!response.ok) {
        throw new Error(`HTTP error! status: ${response.status}`)
      }

      const data = await response.json()

      // Update the original content
      this.originalContent = newContent
      this.translationEnValue = newContent

      // Update the display with the new markdown-rendered content
      // For now, we'll just update with plain text, but ideally we'd render markdown
      this.displayTarget.innerHTML = this.escapeAndFormatMarkdown(newContent)
      this.dispatch("saved")

      // Hide editor, show display
      this.editorTarget.classList.add("hidden")
      this.displayTarget.classList.remove("hidden")

      saveSucceeded = true

    } catch (error) {
      console.error("Failed to save translation:", error)
      alert("Failed to save translation. Please try again.")
    } finally {
      // Re-enable buttons
      this.saveButtonTarget.disabled = false
      this.cancelButtonTarget.disabled = false
      this.saveButtonTarget.textContent = "Save"
    }

    // Show success feedback AFTER restoring button text in finally block
    if (saveSucceeded) {
      this.showFeedback("✓ Saved")
    }
  }

  resizeTextarea(e) {
    const textarea = this.textareaTarget
    textarea.style.height = "auto"
    textarea.style.height = textarea.scrollHeight + "px"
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

  escapeAndFormatMarkdown(text) {
    if (!text) return ""

    // Basic markdown-to-HTML conversion
    // This is simplified - in production you'd want to use a proper markdown library
    const escaped = this.escape(text)

    // Convert **bold** to <strong>
    let formatted = escaped.replace(/\*\*(.+?)\*\*/g, '<strong>$1</strong>')

    // Convert *italic* to <em>
    formatted = formatted.replace(/\*(.+?)\*/g, '<em>$1</em>')

    // Convert newlines to <br> tags for paragraphs
    formatted = formatted.split('\n\n').map(p => `<p>${p.replace(/\n/g, '<br>')}</p>`).join('')

    return formatted
  }

  escape(text) {
    const div = document.createElement('div')
    div.textContent = text
    return div.innerHTML
  }

  showFeedback(message) {
    const originalText = this.saveButtonTarget.textContent
    this.saveButtonTarget.textContent = message
    setTimeout(() => {
      this.saveButtonTarget.textContent = originalText
    }, 1500)
  }
}
