// app/javascript/controllers/iast_editor_controller.js
import InlineEditor from "inline_editor"
import { showScript } from "verse_script"

export default class extends InlineEditor {
  static values = { lineId: Number, iast: String }

  get text() { return this.iastValue }
  set text(text) { this.iastValue = text }

  get url() { return `/lines/${this.lineIdValue}` }
  params(text) { return { line: { iast: text } } }
  failure(error) { return `Failed to save: ${error.message}` }

  showSaved(data) {
    this.displayTarget.querySelector("[data-lines]").dataset.lines = JSON.stringify(data.verse_lines)
    showScript(this.element)
  }
}
