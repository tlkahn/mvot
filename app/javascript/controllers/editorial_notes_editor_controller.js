// app/javascript/controllers/editorial_notes_editor_controller.js
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["display", "editButton", "editor", "textarea", "saveButton", "cancelButton"]
  static values = { readingId: Number, editorialNotes: String }

  connect() {
    this.originalContent = this.editorialNotesValue || ""
  }

  // The editor may still be open, with a draft
  editIfEmpty() {
    if (this.isEmpty && !this.editButtonTarget.disabled) this.edit()
  }

  edit(e) {
    if (e) { e.preventDefault(); e.stopPropagation() }

    this.showEditor(true)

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

    this.showEditor(false)
    this.closeIfEmpty()
  }

  showEditor(open) {
    this.displayTarget.classList.toggle("hidden", open)
    this.editorTarget.classList.toggle("hidden", !open)
    this.editButtonTarget.disabled = open // it would reset the text
  }

  // Without a note there is nothing to show
  closeIfEmpty() {
    if (this.isEmpty) this.dispatch("closed")
  }

  get isEmpty() {
    return !this.originalContent.trim()
  }

  async save(e) {
    if (e) { e.preventDefault(); e.stopPropagation() }

    const newContent = this.textareaTarget.value

    // Disable buttons while saving
    this.saveButtonTarget.disabled = true
    this.cancelButtonTarget.disabled = true
    this.saveButtonTarget.textContent = "Saving..."

    try {
      const response = await fetch(`/readings/${this.readingIdValue}`, {
        method: "PATCH",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": this.csrfToken(),
          "Accept": "application/json"
        },
        body: JSON.stringify({
          reading: {
            editorial_notes: newContent
          }
        })
      })

      if (!response.ok) {
        throw new Error(`HTTP error! status: ${response.status}`)
      }

      const data = await response.json()

      // Update the original content
      this.originalContent = newContent
      this.editorialNotesValue = newContent

      this.displayTarget.innerHTML = data.editorial_notes_html

      this.showEditor(false)
      this.dispatch("saved", { detail: { present: !this.isEmpty } })
      this.closeIfEmpty()
    } catch (error) {
      console.error("Failed to save editorial notes:", error)
      alert("Failed to save editorial notes. Please try again.")
    } finally {
      // Re-enable buttons
      this.saveButtonTarget.disabled = false
      this.cancelButtonTarget.disabled = false
      this.saveButtonTarget.textContent = "Save"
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
}
