import { Controller } from "@hotwired/stimulus"

// Scroll anchor controller - tracks scroll position and updates URL hash
// with the currently visible verse's locus for easy navigation and bookmarking.
export default class extends Controller {
  static values = {
    enabled: { type: Boolean, default: true }
  }

  connect() {
    this.lineCards = []
    this.currentAnchor = null
    this.isScrolling = false
    this.scrollTimeout = null

    // Debounced URL update to avoid excessive history entries
    this.updateUrlDebounced = this.debounce(this.updateUrl.bind(this), 150)

    // Initialize after a short delay to let the page settle
    queueMicrotask(() => this.initialize())
  }

  initialize() {
    // Collect all line cards with their locus/anchor info
    this.collectLineCards()

    if (this.lineCards.length === 0) return

    // Set up IntersectionObserver to track visible lines
    this.setupIntersectionObserver()

    // Handle initial anchor in URL
    this.scrollToInitialAnchor()

    // Listen for popstate to handle back/forward navigation
    this.handlePopStateBinding = this.handlePopState.bind(this)
    window.addEventListener('popstate', this.handlePopStateBinding)

    // Listen for reading mode changes
    this.handleReadingModeBinding = this.handleReadingModeChange.bind(this)
    document.addEventListener('reading-mode:changed', this.handleReadingModeBinding)
  }

  disconnect() {
    if (this.observer) {
      this.observer.disconnect()
    }
    if (this.scrollTimeout) {
      clearTimeout(this.scrollTimeout)
    }
    window.removeEventListener('popstate', this.handlePopStateBinding)
    document.removeEventListener('reading-mode:changed', this.handleReadingModeBinding)
  }

  collectLineCards() {
    const cards = this.element.querySelectorAll('.line-card')
    this.lineCards = Array.from(cards).map(card => {
      const lineId = card.id // e.g., "line-123"
      const headerInfo = card.querySelector('.line-header-info')
      const locusSpan = headerInfo?.querySelector('span:first-child')
      let locus = locusSpan?.textContent?.trim() || ''

      // Clean up locus (remove bullet point prefix if present)
      if (locus.startsWith('•')) {
        locus = locus.replace(/^•\s*/, '')
      }

      // Use locus as anchor if available, otherwise fall back to line ID
      const anchor = locus || lineId

      // Store the anchor on the element for easy access
      card.dataset.scrollAnchor = anchor
      this.addTarget(card, anchor)

      return {
        element: card,
        lineId: lineId,
        locus: locus,
        anchor: anchor
      }
    })
  }

  // After going back, Turbo shows its copy of the page only if the copy has an element for the anchor in the address.
  // The address holds the anchor encoded, so the name is too. A copy of the page has it already.
  addTarget(card, anchor) {
    const name = encodeURIComponent(anchor)
    if (anchor === card.id || card.querySelector(`a[name="${CSS.escape(name)}"]`)) return

    const target = document.createElement('a')
    target.setAttribute('name', name) // what Turbo looks for
    target.hidden = true
    card.prepend(target)
  }

  setupIntersectionObserver() {
    // Observer options - trigger when line is in the top portion of viewport
    const options = {
      root: null,
      rootMargin: '-20% 0px -60% 0px', // Focus on top 40% of viewport
      threshold: 0
    }

    this.observer = new IntersectionObserver((entries) => {
      if (!this.enabledValue) return

      entries.forEach(entry => {
        if (entry.isIntersecting) {
          const anchor = entry.target.dataset.scrollAnchor
          if (anchor && anchor !== this.currentAnchor) {
            this.currentAnchor = anchor
            this.updateUrlDebounced(anchor)
          }
        }
      })
    }, options)

    // Observe all line cards
    this.lineCards.forEach(card => {
      this.observer.observe(card.element)
    })
  }

  updateUrl(anchor) {
    // Don't update if we're programmatically scrolling
    if (this.isScrolling) return

    const encodedAnchor = encodeURIComponent(anchor)
    const newUrl = window.location.pathname + window.location.search + '#' + encodedAnchor

    // Use replaceState to avoid creating too many history entries while scrolling
    // This makes back button behavior more intuitive
    window.history.replaceState(window.history.state || {}, '', newUrl)
  }

  scrollToInitialAnchor() {
    const hash = decodeURIComponent(window.location.hash.slice(1))
    if (!hash) return

    this.scrollToAnchor(hash)
  }

  scrollToAnchor(anchor) {
    // Find the line card with this anchor
    const card = this.lineCards.find(c => c.anchor === anchor || c.lineId === anchor)

    if (card) {
      this.isScrolling = true
      this.currentAnchor = card.anchor

      // Scroll to the element
      card.element.scrollIntoView({ behavior: 'smooth', block: 'start' })

      // Add a brief highlight effect
      card.element.classList.add('scroll-highlight')
      setTimeout(() => {
        card.element.classList.remove('scroll-highlight')
      }, 1500)

      // Reset scrolling flag after animation completes
      setTimeout(() => {
        this.isScrolling = false
      }, 1000)
    }
  }

  handlePopState() {
    const hash = decodeURIComponent(window.location.hash.slice(1))
    if (hash) {
      this.scrollToAnchor(hash)
    }
  }

  handleReadingModeChange() {
    // When entering/exiting reading mode, maintain scroll position
    // The anchor in the URL will ensure we stay at the same verse
    if (this.currentAnchor) {
      // Save the anchor to preserve - layout changes may cause observer to detect different verse
      const anchorToPreserve = this.currentAnchor

      // Immediately disable observer updates to prevent anchor drift during layout change
      this.isScrolling = true

      // Small delay to let reading mode CSS take effect
      setTimeout(() => {
        const card = this.lineCards.find(c => c.anchor === anchorToPreserve || c.lineId === anchorToPreserve)
        if (card) {
          card.element.scrollIntoView({ behavior: 'smooth', block: 'start' })
          card.element.classList.add('scroll-highlight')
          setTimeout(() => {
            card.element.classList.remove('scroll-highlight')
          }, 1500)
        }

        // After scroll animation completes, restore the correct anchor and re-enable observer
        setTimeout(() => {
          this.currentAnchor = anchorToPreserve
          // Force URL to preserved anchor in case observer detected a different one
          const encodedAnchor = encodeURIComponent(anchorToPreserve)
          const newUrl = window.location.pathname + window.location.search + '#' + encodedAnchor
          window.history.replaceState(window.history.state || {}, '', newUrl)
          this.isScrolling = false
        }, 1000)
      }, 100)
    }
  }

  debounce(func, wait) {
    let timeout
    return (...args) => {
      clearTimeout(timeout)
      timeout = setTimeout(() => func.apply(this, args), wait)
    }
  }
}
