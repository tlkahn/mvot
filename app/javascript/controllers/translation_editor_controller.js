// app/javascript/controllers/translation_editor_controller.js
import InlineEditor from "inline_editor"

export default class extends InlineEditor {
  static values = { lineId: Number, translationEn: String }

  get text() { return this.translationEnValue }
  set text(text) { this.translationEnValue = text }

  get url() { return `/lines/${this.lineIdValue}` }
  params(text) { return { line: { translation_en: text } } }
  failure() { return "Failed to save translation. Please try again." }

  showSaved(data) {
    this.displayTarget.innerHTML = data.translation_en_html
    this.dispatch("saved")
  }
}
