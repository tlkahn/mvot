// app/javascript/controllers/word_sidebar_controller.js
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["content", "backdrop"] // ⟵ no modal targets here

  connect() {
    this.onResize  = this.handleResize.bind(this)
    this.onKeydown = this.handleKeydown.bind(this)
    window.addEventListener("resize", this.onResize)
    window.addEventListener("keydown", this.onKeydown)
    this.ensureModalInBody()
  }

  disconnect() {
    window.removeEventListener("resize", this.onResize)
    window.removeEventListener("keydown", this.onKeydown)
    document.documentElement.classList.remove("no-scroll")
    if (this.modalEl?.parentNode === document.body) document.body.removeChild(this.modalEl)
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
            <strong class="mono">${this.escape(form)}</strong>
            → <a href="#" data-action="click->word-sidebar#showWordModal"
                 data-iast="${this.escape(iast)}" class="iast-link">${this.escape(iast)}</a>
          </div>
          <div class="word-pos"><em>${this.escape(pos)}${gram ? '; ' + this.escape(gram) : ''}</em></div>
          <div class="word-gloss">${this.escape(gloss)}</div>
        </div>
      </div>
    `
    this.showBackdrop()
  }

  async showWordModal(e) {
    e.preventDefault()
    const iast = e.currentTarget?.dataset?.iast || ""
    this.ensureModalInBody()
    this.openModal("Loading…")
    try {
      const resp = await fetch(`/words/${encodeURIComponent(iast)}`, { headers: { Accept: "text/html" } })
      if (!resp.ok) throw new Error(String(resp.status))
      this.modalBodyEl.innerHTML = await resp.text()
    } catch {
      this.modalBodyEl.innerHTML = `<div class="alert alert-danger">Error loading word details.</div>`
    }
  }

  openModal(html) {
    if (html) this.modalBodyEl.innerHTML = html
    this.modalEl.classList.add("ws-open")
    this.modalEl.setAttribute("aria-modal", "true")
    this.modalEl.setAttribute("role", "dialog")
    document.body.classList.add("modal-open")
  }

  closeModal(e) {
    if (e) e.preventDefault()
    this.modalEl.classList.remove("ws-open")
    this.modalEl.removeAttribute("aria-modal")
    this.modalEl.removeAttribute("role")
    document.body.classList.remove("modal-open")
  }

  handleKeydown(e) {
    if (e.key !== "Escape") return
    // If modal is open, close it and stop others (e.g., line-card) from handling Esc
    if (this.modalEl?.classList.contains("ws-open")) {
      e.preventDefault()
      e.stopImmediatePropagation()
      this.closeModal()
    }
  }

  // ---- overlay helpers (unchanged) ----
  isOverlay() { return window.matchMedia("(max-width: 992px)").matches }
  showBackdrop() { if (this.isOverlay()) { document.documentElement.classList.add("no-scroll"); if (this.hasBackdropTarget) this.backdropTarget.classList.remove("hidden") } }
  hideBackdrop() { document.documentElement.classList.remove("no-scroll"); if (this.hasBackdropTarget) this.backdropTarget.classList.add("hidden") }
  handleResize() { if (!this.isOverlay()) this.hideBackdrop(); else if (this.element.classList.contains("open")) this.showBackdrop() }

  // Create modal under <body>, keep refs
  ensureModalInBody() {
    if (this.modalEl) return
    const el = document.createElement("div")
    el.className = "ws-modal"
    el.innerHTML = `
      <div class="ws-modal-backdrop"></div>
      <div class="ws-modal-dialog" role="document">
        <div class="ws-modal-content">
          <div class="ws-modal-header">
            <div class="ws-modal-title">Word Details</div>
            <button type="button" class="ws-modal-close" aria-label="Close">×</button>
          </div>
          <div class="ws-modal-body"></div>
        </div>
      </div>
    `
    document.body.appendChild(el)
    this.modalEl      = el
    this.modalBodyEl  = el.querySelector(".ws-modal-body")
    // close handlers
    el.querySelector(".ws-modal-backdrop").addEventListener("click", () => this.closeModal())
    el.querySelector(".ws-modal-close").addEventListener("click", (evt) => this.closeModal(evt))
  }

  escapeHTML(s) { return String(s).replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c])) }
  escape(s) { return this.escapeHTML(s) }
}
