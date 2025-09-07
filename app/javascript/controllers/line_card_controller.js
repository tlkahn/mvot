import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["original", "decomp", "details", "translation", "token"]

  connect() {
    // Cache translation HTML if present; never touch translationTarget directly without a guard.
    this.translationHTML = this.hasTranslationTarget ? this.translationTarget.innerHTML : ""
    this.showOriginal()
  }

  toggleView(e) {
    // If we're already showing decomp and container was clicked, go back to original; else show decomp.
    if (!this.decompTarget.classList.contains("hidden")) {
      this.showOriginal(e)
    } else {
      this.showDecomp(e)
    }
  }

  showOriginal(e) {
    if (e) e.stopPropagation()
    this.originalTarget.classList.remove("hidden")
    this.decompTarget.classList.add("hidden")
    this.showTranslation()
  }

  showDecomp(e) {
    if (e) e.stopPropagation()
    this.originalTarget.classList.add("hidden")
    this.decompTarget.classList.remove("hidden")
  }

  showItemDetails(e) {
    e.preventDefault()
    e.stopPropagation()
    const el = e.currentTarget
    const form  = el.dataset.form  || ""
    const lemma = el.dataset.lemma || ""
    const pos   = el.dataset.pos   || ""
    const gram  = el.dataset.gram  || ""
    const gloss = el.dataset.gloss || ""

    this.detailsTarget.innerHTML = `
      <div class="detail-card">
        <div class="detail-row"><strong>${this.escape(form)}</strong> → ${this.escape(lemma)}</div>
        <div class="detail-row">${this.escape(pos)}; ${this.escape(gram)}</div>
        <div class="detail-row">${this.escape(gloss)}</div>
        <div class="detail-actions">
          <button type="button" data-action="click->line-card#showTranslation">Back to translation</button>
        </div>
      </div>
    `
  }

  showTranslation(e) {
    if (e) e.stopPropagation()
    // Don’t call this.translationTarget directly unless it exists; use cached HTML.
    this.detailsTarget.innerHTML = this.translationHTML || ""
  }

  escape(s) {
    return s.replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]))
  }
}
