// app/javascript/controllers/word_sidebar_controller.js
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["content", "backdrop", "posInput", "gramInput", "glossInput", "notesInput", "headerTitle"]

  // SVG icons
  get editIconSvg() {
    return `<svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.5">
      <path d="M11 2L14 5L5 14H2V11L11 2Z"/>
    </svg>`
  }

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
     const { id = "", form = "", lemma = "", pos = "", gram = "", gloss = "", iast = "", notes = "", notesHtml = "", translationEn = "" } = e.detail || {}

    // Store current item data
    this.currentItem = { id, form, lemma, pos, gram, gloss, iast, notes, notesHtml }
    this.currentTranslationEn = translationEn
    this.isEditMode = false

    this.element.classList.add("open")
    this.element.setAttribute("role", "dialog")
    this.element.setAttribute("aria-modal", "true")
    this.renderContent()
    this.showBackdrop()
  }

  renderContent() {
    const { id, form, lemma, pos, gram, gloss, iast, notes, notesHtml } = this.currentItem || {}
    const hasId = id && id !== ""

    // Update header title
    if (this.hasHeaderTitleTarget) {
      if (hasId && !this.isEditMode) {
        this.headerTitleTarget.innerHTML = `<a href="#" class="header-edit-link" data-action="click->word-sidebar#enterEditMode">Details</a>`
      } else {
        this.headerTitleTarget.textContent = 'Details'
      }
    }

    if (this.isEditMode && hasId) {
      this.contentTarget.innerHTML = `
        <div class="detail-card">
          <div class="word-entry">
            <div class="word-form">
              <strong class="mono">${this.escape(form)}</strong>
              ${lemma ? `→ <a href="#" data-action="click->word-sidebar#showWordModal"
                   data-lemma="${this.escape(this.toIast(lemma))}" class="iast-link">${this.escape(lemma)}</a>` : ''}
            </div>
            <div class="word-pos">
              <label class="edit-label">POS:</label>
              <input type="text" class="form-control form-control-sm" data-word-sidebar-target="posInput" value="${this.escape(pos)}">
            </div>
            <div class="word-gram">
              <label class="edit-label">Grammar:</label>
              <input type="text" class="form-control form-control-sm" data-word-sidebar-target="gramInput" value="${this.escape(gram)}">
            </div>
            <div class="word-gloss">
              <label class="edit-label">Gloss:</label>
              <textarea class="form-control form-control-sm" data-word-sidebar-target="glossInput" rows="3">${this.escape(gloss)}</textarea>
            </div>
            <div class="word-notes">
              <label class="edit-label">Notes (Markdown):</label>
              <textarea class="form-control form-control-sm" data-word-sidebar-target="notesInput" rows="3">${this.escape(notes)}</textarea>
            </div>
            <div class="edit-actions">
              <button class="btn btn-sm btn-primary" data-action="click->word-sidebar#saveItem">Save</button>
              <button class="btn btn-sm btn-secondary" data-action="click->word-sidebar#cancelEdit">Cancel</button>
            </div>
          </div>
        </div>
      `
    } else {
      this.contentTarget.innerHTML = `
        <div class="detail-card">
          <div class="word-entry">
            <div class="word-form">
              <strong class="mono">${this.escape(form)}</strong>
              ${lemma ? `→ <a href="#" data-action="click->word-sidebar#showWordModal"
                   data-lemma="${this.escape(this.toIast(lemma))}" class="iast-link">${this.escape(lemma)}</a>` : ''}
            </div>
            <div class="word-pos"><em>${this.escape(pos)}${gram ? '; ' + this.escape(gram) : ''}</em></div>
            <div class="word-gloss">${this.escape(gloss)}</div>
            ${notesHtml && notesHtml.trim() ? `<div class="word-notes markdown-content">${notesHtml}</div>` : ''}
          </div>
        </div>
      `
    }

    // Set up handlers for custom protocol links (obsidian://, etc.)
    this.setupCustomProtocolHandlers()
  }

  setupCustomProtocolHandlers() {
    // Find all links in the markdown content
    const markdownLinks = this.contentTarget.querySelectorAll('.markdown-content a')
    markdownLinks.forEach(link => {
      const href = link.getAttribute('href')
      // Check if it's a custom protocol (has :// but not http:// or https://)
      if (href && href.includes('://') && !href.startsWith('http://') && !href.startsWith('https://')) {
        link.addEventListener('click', (e) => {
          e.preventDefault()
          e.stopPropagation()
          // Use window.location.href to trigger the custom protocol
          window.location.href = href
        })
      }
    })
  }

  enterEditMode(e) {
    if (e) { e.preventDefault(); e.stopPropagation() }
    this.isEditMode = true
    this.renderContent()
  }

  cancelEdit(e) {
    if (e) { e.preventDefault(); e.stopPropagation() }
    this.isEditMode = false
    this.renderContent()
  }

  async saveItem(e) {
    if (e) { e.preventDefault(); e.stopPropagation() }

    const id = this.currentItem.id
    if (!id) return

    // Get updated values from inputs
    const posInput = this.contentTarget.querySelector('[data-word-sidebar-target="posInput"]')
    const gramInput = this.contentTarget.querySelector('[data-word-sidebar-target="gramInput"]')
    const glossInput = this.contentTarget.querySelector('[data-word-sidebar-target="glossInput"]')
    const notesInput = this.contentTarget.querySelector('[data-word-sidebar-target="notesInput"]')

    const updatedPos = posInput ? posInput.value : this.currentItem.pos
    const updatedGram = gramInput ? gramInput.value : this.currentItem.gram
    const updatedGloss = glossInput ? glossInput.value : this.currentItem.gloss
    const updatedNotes = notesInput ? notesInput.value : this.currentItem.notes

    try {
      const response = await fetch(`/items/${id}`, {
        method: 'PATCH',
        headers: {
          'Content-Type': 'application/json',
          'X-CSRF-Token': this.csrfToken(),
          'Accept': 'application/json'
        },
        body: JSON.stringify({
          item: {
            pos: updatedPos,
            gram: updatedGram,
            gloss: updatedGloss,
            notes: updatedNotes
          }
        })
      })

      if (!response.ok) throw new Error(`HTTP ${response.status}`)

      // Get the rendered HTML from the server response
      const data = await response.json()
      const updatedNotesHtml = data.notes_html || ""

      // Update current item with new values
      this.currentItem.pos = updatedPos
      this.currentItem.gram = updatedGram
      this.currentItem.gloss = updatedGloss
      this.currentItem.notes = updatedNotes
      this.currentItem.notesHtml = updatedNotesHtml

      // Exit edit mode and refresh display
      this.isEditMode = false
      this.renderContent()

      // Dispatch event to notify other controllers that item was updated
      window.dispatchEvent(new CustomEvent('item:updated', {
        detail: { id, pos: updatedPos, gram: updatedGram, gloss: updatedGloss, notes: updatedNotes, notesHtml: updatedNotesHtml }
      }))

    } catch (error) {
      alert('Failed to save changes: ' + error.message)
    }
  }

  csrfToken() {
    const meta = document.querySelector('meta[name="csrf-token"]')
    return meta ? meta.content : ''
  }

  clear(e) {
    if (e) { e.preventDefault(); e.stopPropagation(); e.stopImmediatePropagation(); }

    // If the modal (ported to <body>) is open, close it first
    if (this.modalEl?.classList.contains("ws-open")) this.closeModal();

    this.element.classList.remove("open");
    this.element.removeAttribute("aria-modal");
    this.element.removeAttribute("role");
    this.contentTarget.innerHTML = `<div class="empty">Click a word to see details.</div>`;
    if (this.hasHeaderTitleTarget) {
      this.headerTitleTarget.textContent = 'Details';
    }
    this.hideBackdrop();
  }

  stop(e) { e.preventDefault(); e.stopPropagation(); e.stopImmediatePropagation(); }

  async showWordModal(e) {
    e.preventDefault()
    const lemma = e.currentTarget?.dataset?.lemma || ""
    if (!lemma) {
      console.error("No lemma provided for word modal")
      return
    }
    this.ensureModalInBody()
    this.openModal("Loading…")
    try {
      const resp = await fetch(`/words/${encodeURIComponent(lemma)}`, { headers: { Accept: "text/html" } })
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

  // Convert Devanagari text to IAST using Sanscript library
  toIast(text) {
    if (!text) return ""
    // Check if Sanscript is available (loaded via CDN)
    if (typeof Sanscript !== 'undefined') {
      return Sanscript.t(text, 'devanagari', 'iast')
    }
    // Fallback: return original text if Sanscript not loaded
    return text
  }
}
