// app/javascript/controllers/word_sidebar_controller.js
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["content"]

  show(e) {
    const { form = "", lemma = "", pos = "", gram = "", gloss = "" } = e.detail || {}
    this.element.classList.add("open")
    this.contentTarget.innerHTML = `
      <div class="detail-card">
        <div class="detail-row"><strong class="mono">${this.escape(form)}</strong> → <a href="http://localhost:3000/words/${encodeURIComponent(lemma)}" class="mono">${this.escape(lemma)}</a></div>
        <div class="detail-row">${this.escape(pos)}; ${this.escape(gram)}</div>
        <div class="detail-row">${this.escape(gloss)}</div>
      </div>
    `
  }

  clear(e) {
    if (e) e.preventDefault()
    this.element.classList.remove("open")
    this.contentTarget.innerHTML = `<div class="empty">Click a word to see details.</div>`
  }

  escape(e) {
    return String(e).replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]))
  }

  escapeToClose(e) {
    if (e.key === "Escape") this.clear()
  }
}
