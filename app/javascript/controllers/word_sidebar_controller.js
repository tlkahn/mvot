// app/javascript/controllers/word_sidebar_controller.js
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["content", "backdrop", "modal", "modalBody"]

  connect() {
    this.onResize = this.handleResize.bind(this)
    window.addEventListener("resize", this.onResize)

    this.onKeydown = this.handleKeydown.bind(this)
    window.addEventListener("keydown", this.onKeydown)

    this.ensureModalPresent()
  }

  disconnect() {
    window.removeEventListener("resize", this.onResize)
    window.removeEventListener("keydown", this.onKeydown)
    document.documentElement.classList.remove("no-scroll")
  }

  // NEW: own the Escape key when modal is open
  handleKeydown(e) {
    if (e.key !== "Escape") return
    if (this.hasModalTarget && this.modalTarget.classList.contains("ws-open")) {
      e.preventDefault()
      e.stopImmediatePropagation()   // <- prevents line_card from handling this Escape
      this.closeModal()
    }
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
            → <a href="#" data-action="click->word-sidebar#showWordModal" data-iast="${this.escape(iast)}" class="iast-link">${this.escape(iast)}</a>
          </div>
          <div class="word-pos">
            <em>${this.escape(pos)}${gram ? '; ' + this.escape(gram) : ''}</em>
          </div>
          <div class="word-gloss">${this.escape(gloss)}</div>
        </div>
      </div>
    `
    this.showBackdrop()
  }

  async showWordModal(e) {
    e.preventDefault()
    const iast = e.currentTarget.dataset.iast || ""
    this.ensureModalPresent()
    this.openModal("Loading…")
    try {
      const resp = await fetch(`/words/${encodeURIComponent(iast)}`, { headers: { "Accept": "text/html" } })
      if (!resp.ok) throw new Error(String(resp.status))
      this.modalBodyTarget.innerHTML = await resp.text()
    } catch {
      this.modalBodyTarget.innerHTML = `<div class="alert alert-danger">Error loading word details.</div>`
    }
  }

  openModal(html) {
    if (html) this.modalBodyTarget.innerHTML = html
    this.modalTarget.classList.add("ws-open")
    document.body.classList.add("modal-open")
    this.modalTarget.setAttribute("aria-modal", "true")
    this.modalTarget.setAttribute("role", "dialog")
  }

  closeModal(e) {
    if (e) e.preventDefault()
    this.modalTarget.classList.remove("ws-open")
    this.modalTarget.removeAttribute("aria-modal")
    this.modalTarget.removeAttribute("role")
    document.body.classList.remove("modal-open")
  }

  clear(e) {
    if (e) e.preventDefault()
    this.element.classList.remove("open")
    this.element.removeAttribute("aria-modal")
    this.element.removeAttribute("role")
    this.contentTarget.innerHTML = `<div class="empty">Click a word to see details.</div>`
    this.hideBackdrop()
  }

  escape(e) {
    if (e.key === "Escape") {
      if (this.modalTarget?.classList.contains("ws-open")) this.closeModal()
      else this.clear()
    }
  }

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
    if (!this.isOverlay()) this.hideBackdrop()
    else if (this.element.classList.contains("open")) this.showBackdrop()
  }

  ensureModalPresent() {
    if (this.hasModalTarget) return
    const wrap = document.createElement("div")
    wrap.className = "ws-modal"
    wrap.setAttribute("data-word-sidebar-target", "modal")
    wrap.innerHTML = `
      <div class="ws-modal-backdrop" data-action="click->word-sidebar#closeModal"></div>
      <div class="ws-modal-dialog" role="document">
        <div class="ws-modal-content">
          <div class="ws-modal-header">
            <div class="ws-modal-title">Word Details</div>
            <button type="button" class="ws-modal-close" aria-label="Close" data-action="click->word-sidebar#closeModal">×</button>
          </div>
          <div class="ws-modal-body" data-word-sidebar-target="modalBody"></div>
        </div>
      </div>
    `
    this.element.appendChild(wrap)
  }

  escapeHTML(s) { return String(s).replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c])) }
  escape(s) { return this.escapeHTML(s) }
}
