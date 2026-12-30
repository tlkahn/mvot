// app/javascript/controllers/translation_editor_controller.js
import InlineEditor from "inline_editor"

export default class extends InlineEditor {
  static values = { lineId: Number, translationEn: String }

  get text() { return this.translationEnValue }
  set text(text) { this.translationEnValue = text }

  get url() { return `/lines/${this.lineIdValue}` }
  params(text) { return { line: { translation_en: text } } }
  failure() { return "Failed to save translation. Please try again." }

  showSaved() {
    // Update the display with the new markdown-rendered content
    // For now, we'll just update with plain text, but ideally we'd render markdown
    this.displayTarget.innerHTML = this.escapeAndFormatMarkdown(this.text)
    this.dispatch("saved")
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
}
