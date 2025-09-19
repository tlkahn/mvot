import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["content", "backdrop"]

  connect() {
    this.onResize = this.handleResize.bind(this)
    window.addEventListener("resize", this.onResize)
  }

  disconnect() {
    window.removeEventListener("resize", this.onResize)
    document.documentElement.classList.remove("no-scroll")
  }

  show(e) {
    const { form = "", lemma = "", pos = "", gram = "", gloss = "", iast = "" } = e.detail || {}
      this.element.classList.add("open")
      this.element.setAttribute("role", "dialog")
      this.element.setAttribute("aria-modal", "true")
      this.contentTarget.innerHTML = `
        <div class="detail-card">
        <div class="word-entry">
            <div class="word-form">
            <strong class="mono">${this.escape(form)}</strong> → <a href="/words/${encodeURIComponent(iast)}" target="_blank" class="iast-link">${this.escape(iast)}</a>
            </div>
            <div class="word-pos">
            <em>${this.escape(pos)}${gram ? '; ' + this.escape(gram) : ''}</em>
            </div>
            <div class="word-gloss">
            ${this.escape(gloss)}
            </div>
        </div>
        </div>
      `
      this.showBackdrop()
  }

  clear(e) {
    if (e) e.preventDefault()
    this.element.classList.remove("open")
    this.element.removeAttribute("aria-modal")
    this.element.removeAttribute("role")
    this.contentTarget.innerHTML = `<div class="empty">Click a word to see details.</div>`
    this.hideBackdrop()
  }

  // Esc to close
  escape(e) { if (e.key === "Escape") this.clear() }

  // ---- overlay helpers ----
  isOverlay() { return window.matchMedia("(max-width: 992px)").matches }

  showBackdrop() {
    if (this.isOverlay()) {
      document.documentElement.classList.add("no-scroll")
      if (this.hasBackdropTarget) this.backdropTarget.classList.remove("hidden")
    }
  }

  hideBackdrop() {
    document.documentElement.classList.remove("no-scroll")
    if (this.hasBackdropTarget) this.backdropTarget.classList.add("hidden")
  }

  handleResize() {
    // If we leave overlay mode, ensure backdrop is gone and scrolling restored
    if (!this.isOverlay()) this.hideBackdrop()
    // If we enter overlay mode while open, ensure backdrop/state are correct
    else if (this.element.classList.contains("open")) this.showBackdrop()
  }

  escapeHTML(s) { return String(s).replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c])) }
  escape(s) { return this.escapeHTML(s) }
}
