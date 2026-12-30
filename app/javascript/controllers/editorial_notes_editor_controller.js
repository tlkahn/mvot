// app/javascript/controllers/editorial_notes_editor_controller.js
import InlineEditor from "inline_editor"

export default class extends InlineEditor {
  static targets = ["editButton"]
  static values = { readingId: Number, editorialNotes: String }

  get text() { return this.editorialNotesValue }
  set text(text) { this.editorialNotesValue = text }

  get url() { return `/readings/${this.readingIdValue}` }
  params(text) { return { reading: { editorial_notes: text } } }
  failure() { return "Failed to save editorial notes. Please try again." }

  // The editor may still be open, with a draft
  editIfEmpty() {
    if (this.isEmpty && !this.isOpen) this.edit()
  }

  showSaved(data) {
    this.displayTarget.innerHTML = data.editorial_notes_html
    this.dispatch("saved", { detail: { present: !this.isEmpty } })
  }

  // Without a note there is nothing to show
  showEditor(open) {
    super.showEditor(open)
    this.editButtonTarget.disabled = open
    if (!open && this.isEmpty) this.dispatch("closed")
  }

  get isEmpty() {
    return !this.text.trim()
  }
}
