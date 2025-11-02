import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "overlay", "results", "loading", "empty", "clearBtn"]
  static values = { url: String }

  connect() {
    this.debounceTimer = null
    this.debounceDelay = 300 // milliseconds
    this.currentQuery = ""

    // Get current script preference for proper font rendering
    this.currentScript = localStorage.getItem("preferredScript") || "devanagari"

    // Restore search state from sessionStorage
    this.restoreSearchState()

    // Add click outside listener
    this.handleClickOutside = this.handleClickOutside.bind(this)
    document.addEventListener('click', this.handleClickOutside)

    // Listen for script changes from script selector
    this.handleScriptChange = this.handleScriptChange.bind(this)
    window.addEventListener('script:changed', this.handleScriptChange)

    // Listen for script changes from other tabs
    window.addEventListener('storage', (e) => {
      if (e.key === 'preferredScript') {
        this.currentScript = e.newValue || "devanagari"
      }
    })
  }

  handleScriptChange(event) {
    this.currentScript = event.detail.script
    // If there are search results visible, re-render them with the new script
    if (this.currentQuery && this.resultsTarget.innerHTML) {
      // Re-fetch and re-render results to update font styling
      this.performSearch()
    }
  }

  disconnect() {
    // Save search state when controller disconnects
    this.saveSearchState()

    // Remove click outside listener
    document.removeEventListener('click', this.handleClickOutside)

    // Remove script change listener
    window.removeEventListener('script:changed', this.handleScriptChange)
  }

  saveSearchState() {
    const state = {
      query: this.inputTarget.value,
      currentQuery: this.currentQuery,
      resultsHTML: this.resultsTarget.innerHTML,
      hasEmpty: !this.emptyTarget.classList.contains("hidden")
    }
    sessionStorage.setItem('searchState', JSON.stringify(state))
  }

  restoreSearchState() {
    const savedState = sessionStorage.getItem('searchState')
    if (savedState) {
      try {
        const state = JSON.parse(savedState)
        this.inputTarget.value = state.query
        this.currentQuery = state.currentQuery
        this.resultsTarget.innerHTML = state.resultsHTML

        if (state.hasEmpty) {
          this.emptyTarget.classList.remove("hidden")
        }

        // Show clear button if there's a query
        if (state.query.length > 0) {
          this.clearBtnTarget.style.display = "block"
        }
      } catch (e) {
        console.error('Failed to restore search state:', e)
      }
    }
  }

  query(event) {
    const query = this.inputTarget.value.trim()

    // Show/hide clear button
    if (query.length > 0) {
      this.clearBtnTarget.style.display = "block"
    } else {
      this.clearBtnTarget.style.display = "none"
    }

    // Debounce the search
    clearTimeout(this.debounceTimer)

    if (query.length === 0) {
      this.currentQuery = ""
      this.hideOverlay()
      return
    }

    // Show loading state immediately for better UX
    if (query.length >= 2) {
      this.showLoading()
    }

    this.debounceTimer = setTimeout(() => {
      if (query.length >= 2) {
        this.performSearch(query)
      }
    }, this.debounceDelay)
  }

  async performSearch(query) {
    if (this.currentQuery === query) return
    this.currentQuery = query

    // Convert IAST to Devanagari if the query appears to be romanized
    const searchQuery = this.convertToDevanagari(query)

    try {
      const url = `${this.urlValue}?q=${encodeURIComponent(searchQuery)}`
      const response = await fetch(url, {
        headers: {
          'Accept': 'application/json',
          'X-Requested-With': 'XMLHttpRequest'
        }
      })

      if (!response.ok) throw new Error('Search failed')

      const data = await response.json()
      this.displayResults(data)
    } catch (error) {
      console.error('Search error:', error)
      this.hideLoading()
      this.showEmpty()
    }
  }

  convertToDevanagari(query) {
    // Check if Sanscript is available
    if (typeof Sanscript === 'undefined') {
      console.warn('Sanscript library not available, searching with original query')
      return query
    }

    // Check if query contains only ASCII characters (likely IAST)
    // Devanagari range: \u0900-\u097F
    const hasDevanagari = /[\u0900-\u097F]/.test(query)

    if (hasDevanagari) {
      // Already in Devanagari, return as-is
      return query
    }

    // Check if query contains romanized Sanskrit characters (a-z, special vowels with diacritics)
    const hasRomanChars = /[a-zA-Z]/.test(query)

    if (!hasRomanChars) {
      // Not roman script, return as-is
      return query
    }

    try {
      // Convert from IAST to Devanagari
      const devanagari = Sanscript.t(query, 'iast', 'devanagari')
      // console.log(`Converted IAST "${query}" to Devanagari "${devanagari}"`)
      return devanagari
    } catch (error) {
      console.error('Error converting IAST to Devanagari:', error)
      return query
    }
  }

  displayResults(data) {
    this.hideLoading()

    const hasResults = data.verses.length > 0 ||
                      data.word_definitions.length > 0 ||
                      data.word_usages.length > 0 ||
                      data.translations.length > 0

    if (hasResults) {
      this.renderResults(data)
      this.resultsTarget.classList.remove("hidden")
      this.emptyTarget.classList.add("hidden")
      this.showOverlay()
    } else {
      this.renderNoResults(data.query)
      this.resultsTarget.classList.remove("hidden")
      this.emptyTarget.classList.add("hidden")
      this.showOverlay()
    }
  }

  renderResults(data) {
    let html = ""

    // Verses
    if (data.verses.length > 0) {
      const devanagariClass = this.currentScript === "devanagari" ? "devanagari" : ""
      html += this.renderCategory("📜", "Verses", data.verses.length, data.verses.map(verse => `
        <a href="${verse.url}" class="search-result-item" data-action="click->search#hideOverlay">
          <div class="result-main ${devanagariClass}">${this.highlightText(verse.text)}</div>
          ${verse.iast ? `<div class="result-meta mono">${this.highlightText(verse.iast)}</div>` : ''}
          <div class="result-meta">
            <strong>${this.highlightText(verse.work_name)}</strong>
            ${verse.locus ? `<span>• ${this.escapeHtml(verse.locus)}</span>` : ''}
          </div>
          ${verse.translation ? `<div class="result-translation">${this.highlightText(verse.translation)}</div>` : ''}
        </a>
      `).join(''))
    }

    // Word Definitions
    if (data.word_definitions.length > 0) {
      const devanagariClass = this.currentScript === "devanagari" ? "devanagari" : ""
      html += this.renderCategory("📖", "Word Definitions", data.word_definitions.length, data.word_definitions.map(word => `
        <a href="${word.url}" class="search-result-item" data-action="click->search#hideOverlay">
          <div class="result-main ${devanagariClass}">${this.highlightText(word.lemma)}</div>
          ${word.iast ? `<div class="result-meta mono">${this.highlightText(word.iast)}</div>` : ''}
        </a>
      `).join(''))
    }

    // Word Usages
    if (data.word_usages.length > 0) {
      const devanagariClass = this.currentScript === "devanagari" ? "devanagari" : ""
      html += this.renderCategory("🔍", "Word Usages", data.word_usages.length, data.word_usages.map(usage => `
        <a href="${usage.url}" class="search-result-item" data-action="click->search#hideOverlay">
          <div class="result-main ${devanagariClass}">${this.highlightText(usage.text)}</div>
          <div class="result-meta">
            <strong>${this.highlightText(usage.work_name)}</strong>
            ${usage.locus ? `<span>• ${this.escapeHtml(usage.locus)}</span>` : ''}
            <span>• ${usage.occurrences} occurrence${usage.occurrences > 1 ? 's' : ''}</span>
          </div>
          ${usage.matching_words && usage.matching_words.length > 0 ? `
            <div class="result-matches">
              ${usage.matching_words.slice(0, 3).map(word => `
                <span class="match-pill ${devanagariClass}" title="${this.escapeHtml(word.gloss)}">${this.escapeHtml(word.form)}</span>
              `).join('')}
            </div>
          ` : ''}
        </a>
      `).join(''))
    }

    // Translations
    if (data.translations.length > 0) {
      const devanagariClass = this.currentScript === "devanagari" ? "devanagari" : ""
      html += this.renderCategory("💬", "Translations", data.translations.length, data.translations.map(trans => `
        <a href="${trans.url}" class="search-result-item" data-action="click->search#hideOverlay">
          <div class="result-translation">${this.highlightText(trans.translation)}</div>
          <div class="result-main ${devanagariClass}">${this.highlightText(trans.text)}</div>
          <div class="result-meta">
            <strong>${this.highlightText(trans.work_name)}</strong>
            ${trans.locus ? `<span>• ${this.escapeHtml(trans.locus)}</span>` : ''}
          </div>
        </a>
      `).join(''))
    }

    this.resultsTarget.innerHTML = html
  }

  renderCategory(icon, title, count, items) {
    return `
      <div class="search-category">
        <h3 class="category-title">
          <span class="category-icon">${icon}</span>
          ${title} (${count})
        </h3>
        <div class="category-results">
          ${items}
        </div>
      </div>
    `
  }

  renderNoResults(query) {
    this.resultsTarget.innerHTML = `
      <div class="search-category">
        <h3 class="category-title">
          <span class="category-icon">🔬</span>
          Sanskrit Analysis
        </h3>
        <div class="category-results">
          <div class="search-result-item analysis-suggestion">
            <div class="result-main">No results found for "${this.escapeHtml(query)}"</div>
            <div class="result-meta">Try analyzing this Sanskrit fragment:</div>
            <button class="btn btn-outline" data-action="click->search#analyzeSanskrit">
              Analyze "${this.escapeHtml(query)}"
            </button>
          </div>
        </div>
      </div>
    `
    this.showOverlay()
  }

  showLoading() {
    this.loadingTarget.classList.remove("hidden")
    this.resultsTarget.innerHTML = ""
    this.emptyTarget.classList.add("hidden")
    this.showOverlay()
  }

  hideLoading() {
    this.loadingTarget.classList.add("hidden")
  }

  showEmpty() {
    this.loadingTarget.classList.add("hidden")
    this.emptyTarget.classList.remove("hidden")
    this.resultsTarget.classList.add("hidden")
    this.showOverlay()
  }

  showOverlay() {
    this.overlayTarget.classList.remove("hidden")
  }

  hideOverlay() {
    this.overlayTarget.classList.add("hidden")
    this.saveSearchState()
  }

  showResultsIfAvailable() {
    // Only show overlay if there are actual results and the input has content
    const hasInputValue = this.inputTarget.value.trim().length > 0
    const hasResults = this.resultsTarget.innerHTML.trim() !== ""
    const hasEmptyState = !this.emptyTarget.classList.contains("hidden")

    if (hasInputValue && (hasResults || hasEmptyState)) {
      this.showOverlay()
    }
  }

  closeOverlay(event) {
    if (event.target === this.overlayTarget) {
      this.hideOverlay()
    }
  }

  stopPropagation(event) {
    event.stopPropagation()
  }

  clear() {
    this.inputTarget.value = ""
    this.clearBtnTarget.style.display = "none"
    this.hideOverlay()
    this.currentQuery = ""
    this.resultsTarget.innerHTML = ""
    this.emptyTarget.classList.add("hidden")
    sessionStorage.removeItem('searchState')
    this.inputTarget.focus()
  }

  handleKeydown(event) {
    // Escape key closes the overlay
    if (event.key === "Escape") {
      this.hideOverlay()
      this.inputTarget.blur()
    }
  }

  handleClickOutside(event) {
    // Check if click is outside both search input wrapper and search results container
    const searchInputWrapper = this.element.querySelector('.search-input-wrapper')
    const searchResultsContainer = this.element.querySelector('.search-results-container')

    if (!searchInputWrapper.contains(event.target) &&
        !searchResultsContainer.contains(event.target)) {
      this.hideOverlay()
    }
  }

  highlightText(text) {
    if (!text || !this.currentQuery) return this.escapeHtml(text)

    const escapedText = this.escapeHtml(text)
    const escapedQuery = this.escapeHtml(this.currentQuery)

    // Create a case-insensitive regex to match the search term
    const regex = new RegExp(`(${escapedQuery.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')})`, 'gi')

    return escapedText.replace(regex, '<mark>$1</mark>')
  }

  escapeHtml(text) {
    const div = document.createElement('div')
    div.textContent = text
    return div.innerHTML
  }

  async analyzeSanskrit(event) {
    event.preventDefault()
    const query = this.currentQuery || this.inputTarget.value.trim()

    // Show loading state
    this.resultsTarget.innerHTML = `
      <div class="search-category">
        <h3 class="category-title">
          <span class="category-icon">🔬</span>
          Analyzing...
        </h3>
        <div class="category-results">
          <div class="search-result-item">
            <div class="result-main">Analyzing Sanskrit fragment...</div>
          </div>
        </div>
      </div>
    `

    try {
      const response = await fetch('/search/analyze', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'X-CSRF-Token': document.querySelector('meta[name="csrf-token"]').content
        },
        body: JSON.stringify({ q: query })
      })

      if (!response.ok) throw new Error('Analysis failed')

      const data = await response.json()
      this.renderAnalysisResults(data)
    } catch (error) {
      console.error('Analysis error:', error)
      this.resultsTarget.innerHTML = `
        <div class="search-category">
          <h3 class="category-title">
            <span class="category-icon">⚠️</span>
            Analysis Failed
          </h3>
          <div class="category-results">
            <div class="search-result-item">
              <div class="result-main">Failed to analyze Sanskrit fragment</div>
              <div class="result-meta">${this.escapeHtml(error.message)}</div>
            </div>
          </div>
        </div>
      `
    }
  }

  renderAnalysisResults(data) {
    if (!data || !data.analysis) {
      this.renderNoResults(this.currentQuery)
      return
    }

    const analysis = data.analysis
    let html = `
      <div class="search-category">
        <h3 class="category-title">
          <span class="category-icon">🔬</span>
          Sanskrit Analysis
        </h3>
        <div class="category-results">
    `

    const devanagariClass = this.currentScript === "devanagari" ? "devanagari" : ""

    analysis.forEach((group, idx) => {
      html += `
        <div class="search-result-item analysis-group">
          <div class="result-main ${devanagariClass}">${this.escapeHtml(group.original)}</div>
          <div class="analysis-items">
      `

      group.items.forEach((item, itemIdx) => {
        // Convert lemma (or form if lemma is null) to IAST using Sanscript
        const devanagariText = item.lemma || item.form
        const iast = devanagariText && typeof Sanscript !== 'undefined'
          ? Sanscript.t(devanagariText, 'devanagari', 'iast')
          : ''

        html += `
          <div class="analysis-item">
            <div class="item-form ${devanagariClass}">${this.escapeHtml(item.form)}</div>
            <div class="item-details">
              <span class="item-lemma">${this.escapeHtml(item.lemma)}</span>
              ${iast ? `→ <a href="#" data-action="click->word-sidebar#showWordModal"
                   data-iast="${this.escapeHtml(iast)}" class="iast-link">${this.escapeHtml(iast)}</a>` : ''}
              <span class="item-pos">${this.escapeHtml(item.pos)}</span>
              <span class="item-gram">${this.escapeHtml(item.gram)}</span>
            </div>
            <div class="item-gloss">${this.escapeHtml(item.gloss)}</div>
          </div>
        `
      })

      html += `
          </div>
        </div>
      `
    })

    html += `
        </div>
      </div>
    `

    this.resultsTarget.innerHTML = html
  }
}
