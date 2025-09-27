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
     const { form = "", lemma = "", pos = "", gram = "", gloss = "", iast = "", translationEn = "" } = e.detail || {}

    // Store the translation for use in clear()
    this.currentTranslationEn = translationEn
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

  clear(e) {
    if (e) { e.preventDefault(); e.stopPropagation(); e.stopImmediatePropagation(); }

    // If the modal (ported to <body>) is open, close it first
    if (this.modalEl?.classList.contains("ws-open")) this.closeModal();

    this.element.classList.remove("open");
    this.element.removeAttribute("aria-modal");
    this.element.removeAttribute("role");
      const emptyContent = this.currentTranslationEn
                         ? `<div
    class="empty"><em>${this.escape(this.currentTranslationEn)}</em></div>`
                         : `<div class="empty">Click a word to see details.</div>`;
    this.contentTarget.innerHTML = emptyContent;
    this.hideBackdrop();
  }

  stop(e) { e.preventDefault(); e.stopPropagation(); e.stopImmediatePropagation(); }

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

  handleEscape(event) {
    if (event.key !== 'Escape') return;

    // If the global modal is open or the sidebar is open, don't act
    if (document.body.classList.contains('modal-open') ||
        document.querySelector('#word-sidebar.open')) {
      return;
    }
    this.hidePeek(event);
    this.showOriginal(event);
  }

  handleKeydown(e) {
    if (e.key !== "Escape") return;
    // Close modal if open
    if (this.modalEl?.classList.contains("ws-open")) {
      e.preventDefault(); e.stopImmediatePropagation();
      this.closeModal();
      return;
    }
    // Otherwise close the sidebar itself
    if (this.element.classList.contains("open")) {
      e.preventDefault(); e.stopImmediatePropagation();
      this.clear();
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
