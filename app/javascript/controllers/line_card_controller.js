// app/javascript/controllers/line_card_controller.js
import { Controller } from "@hotwired/stimulus"
import { ask } from "dialogs"

export default class extends Controller {
  static targets = ["original", "decomp", "details", "translation", "token", "mask", "actions", "criticalApparatus", "translationsToggle", "translationsList"]
  static values  = { lineId: Number, ingestUrl: String, newReadingUrl: String }

  connect() {
    this.translationHTML = this.hasTranslationTarget ? this.translationTarget.innerHTML : ""

    // AbortController for canceling pending fetch requests
    this.abortController = null

    // Before the element is replaced by Turbo Stream, save current script selection
    this.beforeStreamRenderBinding = this.beforeStreamRender.bind(this)
    document.addEventListener('turbo:before-stream-render', this.beforeStreamRenderBinding)

    // Check if this card was just replaced by Turbo Stream after ingestion
    const sessionKey = `line-${this.lineIdValue}-ingested`
    const scriptSessionKey = `line-${this.lineIdValue}-selected-script`
    const wasJustIngested = sessionStorage.getItem(sessionKey) === "true"
    const selectedScript = sessionStorage.getItem(scriptSessionKey)

    console.log('[connect]', {
      lineId: this.lineIdValue,
      wasJustIngested: wasJustIngested,
      selectedScript: selectedScript
    })

    if (wasJustIngested) {
      // Clear the ingestion flag immediately
      sessionStorage.removeItem(sessionKey)

      // Only show decomposed view if we actually have content loaded
      // This prevents showing an empty decomp view if the request never completed
      const hasContent = this.decompTarget.dataset.loaded === "true"

      console.log('[connect] hasContent:', hasContent)

      if (hasContent) {
        this.originalTarget.classList.add("hidden")
        this.decompTarget.classList.remove("hidden")
        if (this.hasActionsTarget) {
          this.actionsTarget.classList.remove("hidden")
        }

        // Restore the selected script if one was saved, otherwise use localStorage
        const scriptToApply = selectedScript || localStorage.getItem("preferredScript") || "devanagari"
        console.log('[connect] Applying script:', scriptToApply)
        sessionStorage.removeItem(scriptSessionKey)
        // Apply the script to this line card
        this.applyScript(scriptToApply)
      } else {
        // Request never completed successfully, show original view
        this.originalTarget.classList.remove("hidden")
        this.decompTarget.classList.add("hidden")
        if (this.hasActionsTarget) {
          this.actionsTarget.classList.add("hidden")
        }
        // Clean up the script session key too
        sessionStorage.removeItem(scriptSessionKey)
      }
    } else {
      // Check if this line already has content loaded
      // If so, check the radio button state to see if a script was already selected
      const hasContent = this.decompTarget.dataset.loaded === "true"

      // HACK: The HTML always renders with devanagari checked, but user may have a different
      // preference in localStorage. Use localStorage as the source of truth.
      const preferredScript = localStorage.getItem("preferredScript") || "devanagari"

      console.log('[connect] Normal init - hasContent:', hasContent, 'preferredScript:', preferredScript)

      // Always apply the user's preferred script from localStorage
      if (preferredScript !== 'devanagari') {
        console.log('[connect] Applying preferred script from localStorage:', preferredScript)
        this.applyScript(preferredScript)
      }

      // Normal initialization - show original view
      this.originalTarget.classList.remove("hidden")
      this.decompTarget.classList.add("hidden")
      if (this.hasActionsTarget) {
        this.actionsTarget.classList.add("hidden")
      }
    }

    this.handleEscapeBinding = this.handleEscape.bind(this)
    this.handleItemUpdateBinding = this.handleItemUpdate.bind(this)
    this.handlePopStateBinding = this.handlePopState.bind(this)
    window.addEventListener('keydown', this.handleEscapeBinding)
    window.addEventListener('item:updated', this.handleItemUpdateBinding)
    window.addEventListener('popstate', this.handlePopStateBinding)

    // Restore translations toggle state from localStorage
    this.restoreTranslationsState()

    // Check if URL has anchor for this line and scroll to it (but don't auto-expand)
    this.checkAndScrollToAnchor()
  }

  beforeStreamRender(event) {
    // The event.target is the <turbo-stream> element
    const streamElement = event.target
    const action = streamElement?.getAttribute('action')
    const target = streamElement?.getAttribute('target')

    // Check if this stream is replacing/updating our line card or decomp
    const isReplacingCard = (action === 'replace' && target === `line-${this.lineIdValue}`)
    const isUpdatingDecomp = (action === 'update' && target === `line-${this.lineIdValue}-decomp`)

    // The job updates only the text if the analysis failed
    if (isUpdatingDecomp) this.hideLoadingMask()

    if (isReplacingCard || isUpdatingDecomp) {
      console.log('[beforeStreamRender] MATCH! Event for our line:', {
        lineId: this.lineIdValue,
        action: action,
        target: target,
        isReplacingCard: isReplacingCard,
        isUpdatingDecomp: isUpdatingDecomp
      })

      // Save current script selection before replacement/update
      const scriptSessionKey = `line-${this.lineIdValue}-selected-script`
      const currentScript = this.getCurrentScript()

      console.log('[beforeStreamRender] Saving script:', currentScript)

      if (currentScript) {
        sessionStorage.setItem(scriptSessionKey, currentScript)
        console.log('[beforeStreamRender] Saved to sessionStorage:', scriptSessionKey, currentScript)
      }

      // Set flag that this line was just ingested
      const sessionKey = `line-${this.lineIdValue}-ingested`
      sessionStorage.setItem(sessionKey, "true")
      console.log('[beforeStreamRender] Set ingestion flag:', sessionKey)

      if (isReplacingCard && this.element.querySelector(".witness-text")) this.keepWitness(event.detail)
    }
  }

  // The new card is the same for all pages, so it shows the edition. Load the one with the chosen manuscript instead.
  keepWitness(detail) {
    const { render } = detail
    detail.render = async stream => {
      try {
        const response = await fetch(`/lines/${this.lineIdValue}${location.search}`)
        const page = new DOMParser().parseFromString(await response.text(), "text/html")
        stream.templateElement.innerHTML = page.getElementById(this.element.id).outerHTML
      } catch {
        if (this.element.isConnected) location.reload()
        return
      }
      // Otherwise another manuscript was chosen in the meantime, and that page is newer
      if (this.element.isConnected) await render(stream)
    }
  }

  applyScript(scriptKey) {
    console.log('[applyScript] Called with:', scriptKey)

    // Update card-level class for font styling
    this.element.classList.toggle("devanagari", scriptKey === "devanagari")
    this.element.classList.toggle("sharada", scriptKey === "sharada")
    this.element.classList.remove("iast") // Remove iast class if it exists

    // Find and check the appropriate radio button
    const lineScriptSelector = this.element.querySelector('.line-script-selector')
    if (lineScriptSelector) {
      const radioToCheck = lineScriptSelector.querySelector(`input[value="${scriptKey}"]`)
      if (radioToCheck) {
        radioToCheck.checked = true
        console.log('[applyScript] Checked radio button for:', scriptKey)
      }
    }

    // Update original line text
    if (this.hasOriginalTarget) {
      const paragraph = this.originalTarget.querySelector("p")
      if (paragraph) {
        const devanagariText = paragraph.dataset.devanagari || paragraph.textContent
        const iastText = paragraph.dataset.iast || ""
        const sharadaText = paragraph.dataset.sharada || ""

        console.log('[applyScript] Original text data:', {
          devanagari: devanagariText?.substring(0, 50),
          iast: iastText?.substring(0, 50),
          sharada: sharadaText?.substring(0, 50)
        })

        let displayText = ""
        switch(scriptKey) {
          case "iast":
            displayText = iastText || devanagariText
            break
          case "sharada":
            displayText = sharadaText || devanagariText
            break
          default: // devanagari
            displayText = devanagariText
        }

        paragraph.textContent = displayText
        console.log('[applyScript] Set paragraph text to:', displayText?.substring(0, 50))
      }
    }

    // Update decomposed tokens
    const tokens = this.element.querySelectorAll("[data-line-card-target='token']")
    tokens.forEach(token => {
      const devanagariText = token.dataset.form || token.textContent
      const iastText = token.dataset.iast || ""
      const sharadaText = token.dataset.sharada || ""

      let displayText = ""
      switch(scriptKey) {
        case "iast":
          displayText = iastText || devanagariText
          break
        case "sharada":
          displayText = sharadaText || devanagariText
          break
        default: // devanagari
          displayText = devanagariText
      }

      token.textContent = displayText
    })
  }

  disconnect() {
    // Cancel any pending fetch requests
    if (this.abortController) {
      this.abortController.abort()
      this.abortController = null
    }

    window.removeEventListener('keydown', this.handleEscapeBinding)
    window.removeEventListener('item:updated', this.handleItemUpdateBinding)
    window.removeEventListener('popstate', this.handlePopStateBinding)
    document.removeEventListener('turbo:before-stream-render', this.beforeStreamRenderBinding)
  }

  handleItemUpdate(e) {
    const { id, pos, gram, gloss, notes, notesHtml } = e.detail || {}
    if (!id) return

    // Find all tokens with this ID in this card and update their data attributes
    const tokens = this.element.querySelectorAll(`[data-id="${id}"]`)
    tokens.forEach(token => {
      if (pos !== undefined) token.dataset.pos = pos
      if (gram !== undefined) token.dataset.gram = gram
      if (gloss !== undefined) token.dataset.gloss = gloss
      if (notes !== undefined) token.dataset.notes = notes
      if (notesHtml !== undefined) token.dataset.notesHtml = notesHtml
    })
  }

  handleEscape(event) {
    if (event.key !== 'Escape') return

    // If a modal is open, let the word-sidebar controller handle it
    if (document.body.classList.contains('modal-open')) {
      return
    }

    this.hidePeek(event)
    this.showOriginal(event)
  }

  handlePopState(event) {
    // When user navigates back/forward, scroll to anchor if present (but don't auto-expand)
    this.checkAndScrollToAnchor()
  }

  checkAndScrollToAnchor() {
    const hash = window.location.hash
    const expectedAnchor = `#line-${this.lineIdValue}`

    if (hash === expectedAnchor) {
      // Just scroll to the line without automatically expanding it
      this.element.scrollIntoView({ behavior: 'smooth', block: 'center' })
    }
  }

  onGlobalMetaChanged(e) {
    const hidden = !!(e.detail && e.detail.hidden)
    if (hidden) {
      this.hidePeek()        // collapse meta for this card
      this.showOriginal()    // ensure original view
    } else {
      this.showTranslation() // restore translation
    }
  }

  // Manual decompose button handler
  async manualDecompose(e) {
    if (e) { e.preventDefault(); e.stopPropagation() }

    this.peekMeta()
    await this.ensureDecompLoaded()  // fetch if originals missing
    this.showDecomp(e)
    // Update URL with anchor when decomposing
    this.updateUrlWithAnchor()
  }

  updateUrlWithAnchor() {
    const lineId = this.lineIdValue
    const anchor = `#line-${lineId}`
    const newUrl = window.location.pathname + window.location.search + anchor

    // No new history entry: going back has to leave the page, not only undo the anchor
    window.history.replaceState(window.history.state, '', newUrl)
  }

  showOriginal(e) {
    if (e) e.stopPropagation()
    this.originalTarget.classList.remove("hidden")
    this.decompTarget.classList.add("hidden")
    if (this.hasActionsTarget) {
      this.actionsTarget.classList.add("hidden")
    }
    // Always restore translation when user interacts, only skip on initial load
    if (e || !this.translationTarget.innerHTML.trim()) {
      this.showTranslation?.()
    }
  }

  showDecomp(e) {
    if (e) e.stopPropagation()
    this.originalTarget.classList.add("hidden")
    this.decompTarget.classList.remove("hidden")
    if (this.hasActionsTarget) {
      this.actionsTarget.classList.remove("hidden")
    }
  }

  async ensureDecompLoaded() {
    if (this.decompTarget.dataset.loaded === "true") return
    this.showLoadingMask()

    // Save the currently selected script before replacement
    const scriptSessionKey = `line-${this.lineIdValue}-selected-script`
    const currentScript = this.getCurrentScript()
    if (currentScript) {
      sessionStorage.setItem(scriptSessionKey, currentScript)
    }

    // Set a flag in sessionStorage to indicate this line was just ingested
    const sessionKey = `line-${this.lineIdValue}-ingested`
    sessionStorage.setItem(sessionKey, "true")

    // Create an AbortController with timeout
    // Timeout is only for enqueuing the job, not the job itself
    this.abortController = new AbortController()
    const timeoutId = setTimeout(() => {
      this.abortController.abort()
    }, 30000) // 30 second timeout for enqueue request

    try {
      const resp = await fetch(this.ingestUrlValue, {
        method: "POST",
        headers: {
          "X-CSRF-Token": this.csrfToken(),
          "Accept": "text/vnd.turbo-stream.html, text/html"
        },
        signal: this.abortController.signal
      })

      clearTimeout(timeoutId)

      if (!resp.ok) throw new Error(String(resp.status))

      const contentType = resp.headers.get("content-type")
      if (contentType && contentType.includes("turbo-stream")) {
        // Turbo will handle the replacement automatically
        // After replacement, the connect() method of the new controller will be called
        // and it will check the sessionStorage flag
        const text = await resp.text()
        document.body.insertAdjacentHTML('beforeend', text)
      } else {
        // Fallback to old behavior for HTML response
        sessionStorage.removeItem(sessionKey) // Clear the flag if not using turbo stream
        sessionStorage.removeItem(scriptSessionKey)
        this.decompTarget.innerHTML = await resp.text()
        this.decompTarget.dataset.loaded = "true"
        this.hideLoadingMask()
      }
    } catch (err) {
      clearTimeout(timeoutId)

      // Clear the flags on error or timeout
      sessionStorage.removeItem(sessionKey)
      sessionStorage.removeItem(scriptSessionKey)

      // Provide different error messages for timeout vs other errors
      if (err.name === 'AbortError') {
        this.decompTarget.innerHTML = `<div class="error">Request timed out. Please try again.</div>`
      } else {
        this.decompTarget.innerHTML = `<div class="error">Failed to load.</div>`
      }
      this.hideLoadingMask()
    } finally {
      this.abortController = null
    }
  }

  getCurrentScript() {
    // Check for selected radio button in per-line script selector
    const lineScriptSelector = this.element.querySelector('.line-script-selector')
    if (lineScriptSelector) {
      const checkedRadio = lineScriptSelector.querySelector('input[type="radio"]:checked')
      if (checkedRadio) {
        return checkedRadio.value
      }
    }
    // Fall back to checking the card's class
    if (this.element.classList.contains("sharada")) return "sharada"
    if (this.element.classList.contains("iast")) return "iast"
    if (this.element.classList.contains("devanagari")) return "devanagari"

    return "iast"
  }

  navigateToNewReading(e) {
    if (e) { e.preventDefault(); e.stopPropagation() }
    if (this.hasNewReadingUrlValue) {
      window.location.href = this.newReadingUrlValue
    }
  }

  async copyRawLine(e) {
    if (e) { e.preventDefault(); e.stopPropagation() }

    // Capture button reference before async operations
    const button = e ? e.currentTarget : null
    if (!button) return

    // Get the raw line text from the original target's paragraph
    const paragraph = this.originalTarget.querySelector('p')
    if (!paragraph) return

    // Determine the currently active script for this line
    // First, check if there's a per-line script selector with a checked radio button
    let preferredScript = null
    const lineScriptSelector = this.element.querySelector('.line-script-selector')
    if (lineScriptSelector) {
      const checkedRadio = lineScriptSelector.querySelector('input[type="radio"]:checked')
      if (checkedRadio) {
        preferredScript = checkedRadio.value
      }
    }

    // Fall back to global preference from localStorage
    if (!preferredScript) {
      preferredScript = localStorage.getItem("preferredScript") || "devanagari"
    }

    // Get text in the currently active script
    let rawLine = ""
    switch(preferredScript) {
      case "iast":
        rawLine = paragraph.dataset.iast || paragraph.dataset.devanagari || paragraph.textContent
        break
      case "sharada":
        rawLine = paragraph.dataset.sharada || paragraph.dataset.devanagari || paragraph.textContent
        break
      default: // devanagari
        rawLine = paragraph.dataset.devanagari || paragraph.textContent
    }

    try {
      await navigator.clipboard.writeText(rawLine)
      // Visual feedback - a check mark for a moment
      button.classList.add('is-copied')
      setTimeout(() => button.classList.remove('is-copied'), 1000)
    } catch (err) {
      console.error('Failed to copy text:', err)
      alert('Failed to copy to clipboard')
    }
  }

  async reanalyze(e) {
    if (e) { e.preventDefault(); e.stopPropagation() }

    if (!await ask("Re-analyze this verse? This will delete existing analysis and fetch new data from the AI.")) {
      return
    }

    this.showLoadingMask()

    // Save the currently selected script before replacement
    const scriptSessionKey = `line-${this.lineIdValue}-selected-script`
    const currentScript = this.getCurrentScript()
    if (currentScript) {
      sessionStorage.setItem(scriptSessionKey, currentScript)
    }

    // Set a flag in sessionStorage to indicate this line was just ingested
    const sessionKey = `line-${this.lineIdValue}-ingested`
    sessionStorage.setItem(sessionKey, "true")

    // Create an AbortController with timeout
    // Timeout is only for enqueuing the job, not the job itself
    this.abortController = new AbortController()
    const timeoutId = setTimeout(() => {
      this.abortController.abort()
    }, 30000) // 30 second timeout for enqueue request

    try {
      const url = new URL(this.ingestUrlValue, window.location.origin)
      url.searchParams.set('force', 'true')

      const resp = await fetch(url, {
        method: "POST",
        headers: {
          "X-CSRF-Token": this.csrfToken(),
          "Accept": "text/vnd.turbo-stream.html, text/html"
        },
        signal: this.abortController.signal
      })

      clearTimeout(timeoutId)

      if (!resp.ok) throw new Error(String(resp.status))

      const contentType = resp.headers.get("content-type")
      if (contentType && contentType.includes("turbo-stream")) {
        // Turbo will handle the replacement automatically
        // After replacement, the connect() method of the new controller will be called
        const text = await resp.text()
        document.body.insertAdjacentHTML('beforeend', text)
      } else {
        // Fallback to old behavior for HTML response
        sessionStorage.removeItem(sessionKey)
        sessionStorage.removeItem(scriptSessionKey)
        this.decompTarget.innerHTML = await resp.text()
        this.decompTarget.dataset.loaded = "true"
        this.hideLoadingMask()
      }
    } catch (err) {
      clearTimeout(timeoutId)

      // Clear the flags on error or timeout
      sessionStorage.removeItem(sessionKey)
      sessionStorage.removeItem(scriptSessionKey)

      // Provide different error messages for timeout vs other errors
      if (err.name === 'AbortError') {
        this.decompTarget.innerHTML = `<div class="error">Request timed out. Please try again.</div>`
      } else {
        this.decompTarget.innerHTML = `<div class="error">Failed to re-analyze.</div>`
      }
      this.hideLoadingMask()
    } finally {
      this.abortController = null
    }
  }

  stop(e) { e.stopPropagation() }

  showLoadingMask() {
    // Turbo's copy of the page would keep the mask, and the result may arrive while the page is closed
    window.Turbo?.cache.exemptPageFromCache()
    this.ensureMaskPresent()
    this.element.classList.add("is-loading")
    this.element.setAttribute("aria-busy", "true")
    this.maskTarget.classList.remove("hidden")
  }

  hideLoadingMask() {
    this.maskTarget.classList.add("hidden")
    this.element.classList.remove("is-loading")
    this.element.setAttribute("aria-busy", "false")
  }

  ensureMaskPresent() {
    if (this.hasMaskTarget) return
    const el = document.createElement("div")
    el.className = "loading-mask hidden"
    el.setAttribute("data-line-card-target", "mask")
    el.setAttribute("role", "status")
    el.setAttribute("aria-live", "polite")
    el.innerHTML = `<div class="loading-text">Analyzing with AI... This may take up to 5 minutes.</div>`
    this.element.appendChild(el)
    // Stimulus auto-detects new targets on next microtask; no extra wiring needed.
  }

  csrfToken() {
    const m = document.querySelector('meta[name="csrf-token"]')
    return m ? m.content : ""
  }

  // Clicking a token shows details and peeks meta for this line
  showItemDetails(e) {
    e.preventDefault()
    e.stopPropagation()
    this.peekMeta()

    const el    = e.currentTarget
    const id    = el.dataset.id    || ""
    const form  = el.dataset.form  || ""
    const lemma = el.dataset.lemma || ""
    const pos   = el.dataset.pos   || ""
    const gram  = el.dataset.gram  || ""
    const gloss = el.dataset.gloss || ""
    const iast = el.dataset.iast || ""
    const notes = el.dataset.notes || ""
    const notesHtml = el.dataset.notesHtml || ""

     // Get translation from this line card
    const translationEn = this.hasTranslationTarget ? this.translationTarget.textContent.trim() : ""

    // highlight clicked token within this card
    this.tokenTargets?.forEach(t => t.classList.remove("selected"))
    el.classList.add("selected")

    // send details to the global sidebar including line translation
    window.dispatchEvent(new CustomEvent("word:show", {
      detail: { id, form, lemma, pos, gram, gloss, iast, notes, notesHtml, translationEn }
    }))
  }

  // showTranslation puts this text back after the meta data was hidden
  rememberTranslation() { this.translationHTML = this.translationTarget.innerHTML }

  // Return to translation (respects global meta)
  showTranslation(e) {
    if (e) e.stopPropagation()
    if (document.body.classList.contains("meta-hidden") && !this.element.classList.contains("meta-peek")) {
      this.translationTarget.innerHTML = ""
      this.detailsTarget.classList.add("hidden")
      return
    }
    this.detailsTarget.classList.remove("hidden")
    this.translationTarget.innerHTML = this.translationHTML || ""
  }

  // Reveal meta for THIS line even if global meta is hidden
  peekMeta() {
    if (!document.body.classList.contains("meta-hidden")) return
    this.element.classList.add("meta-peek")
    // show translation pane when peeking
    this.detailsTarget.classList.remove("hidden")
    if (!this.translationTarget.innerHTML.trim()) this.showTranslation()
  }

  // Hide meta for THIS line (only meaningful when global meta is hidden)
  hidePeek(e) {
    if (e) { e.preventDefault(); e.stopPropagation() }
    this.element.classList.remove("meta-peek")
    if (document.body.classList.contains("meta-hidden")) {
      this.translationTarget.innerHTML = ""
      this.detailsTarget.classList.add("hidden")
    }
  }

  escape(s) {
    return s.replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]))
  }

  toggleCriticalApparatus(e) {
    if (e) { e.preventDefault(); e.stopPropagation() }
    if (!this.hasCriticalApparatusTarget) return

    const isHidden = this.criticalApparatusTarget.classList.contains("hidden")

    if (isHidden) {
      this.criticalApparatusTarget.classList.remove("hidden")
    } else {
      this.criticalApparatusTarget.classList.add("hidden")
    }
  }

  toggleTranslations(e) {
    if (e) { e.preventDefault(); e.stopPropagation() }
    if (!this.hasTranslationsListTarget || !this.hasTranslationsToggleTarget) return

    const isHidden = this.translationsListTarget.classList.contains("hidden")
    const toggleIcon = this.translationsToggleTarget.querySelector('.toggle-icon')
    const toggleText = this.translationsToggleTarget.querySelector('.toggle-text')

    if (isHidden) {
      this.translationsListTarget.classList.remove("hidden")
      this.translationsToggleTarget.setAttribute("aria-expanded", "true")
      if (toggleIcon) toggleIcon.textContent = "▼"
      if (toggleText) toggleText.textContent = toggleText.textContent.replace("Show", "Hide")
      // Save expanded state to localStorage
      localStorage.setItem('translationsExpanded', 'true')
    } else {
      this.translationsListTarget.classList.add("hidden")
      this.translationsToggleTarget.setAttribute("aria-expanded", "false")
      if (toggleIcon) toggleIcon.textContent = "▶"
      if (toggleText) toggleText.textContent = toggleText.textContent.replace("Hide", "Show")
      // Save collapsed state to localStorage
      localStorage.setItem('translationsExpanded', 'false')
    }
  }

  restoreTranslationsState() {
    if (!this.hasTranslationsListTarget || !this.hasTranslationsToggleTarget) return

    const isExpanded = localStorage.getItem('translationsExpanded') === 'true'
    const toggleIcon = this.translationsToggleTarget.querySelector('.toggle-icon')
    const toggleText = this.translationsToggleTarget.querySelector('.toggle-text')

    if (isExpanded) {
      this.translationsListTarget.classList.remove("hidden")
      this.translationsToggleTarget.setAttribute("aria-expanded", "true")
      if (toggleIcon) toggleIcon.textContent = "▼"
      if (toggleText) toggleText.textContent = toggleText.textContent.replace("Show", "Hide")
    }
  }
}
