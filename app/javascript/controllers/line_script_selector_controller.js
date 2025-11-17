// app/javascript/controllers/line_script_selector_controller.js
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["radio"]
  static values = {
    scripts: Object
  }

  connect() {
    // Listen for global script changes to sync the radio buttons
    this.handleGlobalScriptChange = this.handleGlobalScriptChange.bind(this)
    window.addEventListener('script:changed', this.handleGlobalScriptChange)

    // Initialize from localStorage or default
    const saved = localStorage.getItem("preferredScript") || "devanagari"
    const radioToCheck = this.radioTargets.find(r => r.value === saved)
    if (radioToCheck) {
      radioToCheck.checked = true
    }
  }

  disconnect() {
    window.removeEventListener('script:changed', this.handleGlobalScriptChange)
  }

  selectScript(event) {
    event.stopPropagation()
    const scriptKey = event.target.value

    // Update only this line card
    this.updateLineCard(scriptKey)
  }

  handleGlobalScriptChange(event) {
    const scriptKey = event.detail.script

    // Sync the radio buttons to match global selection
    const radioToCheck = this.radioTargets.find(r => r.value === scriptKey)
    if (radioToCheck) {
      radioToCheck.checked = true
    }

    // Update this line card
    this.updateLineCard(scriptKey)
  }

  updateLineCard(scriptKey) {
    const lineCard = this.element.closest("[data-controller~='line-card']")
    if (!lineCard) return

    // Update card-level class for font styling
    lineCard.classList.toggle("devanagari", scriptKey === "devanagari")
    lineCard.classList.toggle("sharada", scriptKey === "sharada")

    // Update original line text
    const originalTarget = lineCard.querySelector("[data-line-card-target='original']")
    if (originalTarget) {
      const paragraph = originalTarget.querySelector("p")
      if (paragraph) {
        // Get the appropriate text content from data attributes
        const devanagariText = paragraph.dataset.devanagari || paragraph.textContent
        const iastText = paragraph.dataset.iast || ""
        const sharadaText = paragraph.dataset.sharada || ""

        // Store original text if not already stored
        if (!paragraph.dataset.devanagari) {
          paragraph.dataset.devanagari = devanagariText
        }

        // Update display based on selected script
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
      }
    }

    // Update decomposed tokens
    const tokens = lineCard.querySelectorAll("[data-line-card-target='token']")
    tokens.forEach(token => {
      const devanagariText = token.dataset.form || token.textContent
      const iastText = token.dataset.iast || ""
      const sharadaText = token.dataset.sharada || ""

      // Store original text if not already stored
      if (!token.dataset.form) {
        token.dataset.form = devanagariText
      }

      // Update display based on selected script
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
}
