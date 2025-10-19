// app/javascript/controllers/variant_toggle_controller.js
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["original", "decomp"]
  static values = { text: String }

  async toggle(e) {
    e.stopPropagation()

    // If switching to decomp view and not yet loaded, fetch analysis
    if (this.originalTarget.classList.contains("hidden") === false &&
        this.decompTarget.dataset.loaded !== "true") {
      await this.loadDecomposition()
    }

    // Toggle visibility
    this.originalTarget.classList.toggle("hidden")
    this.decompTarget.classList.toggle("hidden")
  }

  async loadDecomposition() {
    try {
      this.decompTarget.innerHTML = '<span class="decomp-placeholder">Analyzing...</span>'

      const response = await fetch('/lines/analyze_text', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'X-CSRF-Token': this.csrfToken()
        },
        body: JSON.stringify({ text: this.textValue })
      })

      if (!response.ok) {
        throw new Error(`HTTP ${response.status}`)
      }

      const html = await response.text()
      this.decompTarget.innerHTML = html
      this.decompTarget.dataset.loaded = "true"

      // Attach click handlers to tokens
      this.attachTokenHandlers()
    } catch (error) {
      this.decompTarget.innerHTML = '<span class="decomp-placeholder" style="color: red;">Failed to analyze</span>'
      console.error('Analysis failed:', error)
    }
  }

  attachTokenHandlers() {
    // Find all tokens in the decomp target and attach click handlers
    const tokens = this.decompTarget.querySelectorAll('.token')
    tokens.forEach(token => {
      token.addEventListener('click', (e) => this.showItemDetails(e))
    })
  }

  showItemDetails(e) {
    e.preventDefault()
    e.stopPropagation()

    const el = e.currentTarget
    const id = el.dataset.id || ""
    const form = el.dataset.form || ""
    const lemma = el.dataset.lemma || ""
    const pos = el.dataset.pos || ""
    const gram = el.dataset.gram || ""
    const gloss = el.dataset.gloss || ""
    const iast = el.dataset.iast || ""
    const notes = el.dataset.notes || ""
    const notesHtml = el.dataset.notesHtml || ""

    // Dispatch the same event that line-card uses
    window.dispatchEvent(new CustomEvent("word:show", {
      detail: { id, form, lemma, pos, gram, gloss, iast, notes, notesHtml, translationEn: "" }
    }))
  }

  csrfToken() {
    const meta = document.querySelector('meta[name="csrf-token"]')
    return meta ? meta.content : ''
  }
}
