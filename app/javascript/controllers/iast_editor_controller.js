// app/javascript/controllers/iast_editor_controller.js
import InlineEditor from "inline_editor"

export default class extends InlineEditor {
  static values = { lineId: Number, iast: String }

  get text() { return this.iastValue }
  set text(text) { this.iastValue = text }

  get url() { return `/lines/${this.lineIdValue}` }
  params(text) { return { line: { iast: text } } }
  failure(error) { return `Failed to save: ${error.message}` }

  // Update all script displays with server-generated values
  showSaved(data) {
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
}
