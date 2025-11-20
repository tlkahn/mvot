// app/javascript/controllers/script_selector_controller.js
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["button"]
  static values = {
    scripts: Object,
    defaultScript: { type: String, default: "devanagari" }
  }

  connect() {
    // Defer initialization to avoid forcing layout before page is fully loaded
    requestAnimationFrame(() => {
      // Save the current scroll position and target element before making changes
      const hash = window.location.hash
      let targetElement = null
      if (hash) {
        targetElement = document.querySelector(hash)
      }

      // Load saved preference or use default
      const saved = localStorage.getItem("preferredScript") || this.defaultScriptValue

      // Initialize card classes before setting active script
      const lineCards = document.querySelectorAll("[data-controller~='line-card']")
      lineCards.forEach(card => {
        // Only add devanagari class if it's the selected script
        if (saved !== "devanagari" && card.classList.contains("devanagari")) {
          card.classList.remove("devanagari")
        } else if (saved === "devanagari" && !card.classList.contains("devanagari")) {
          card.classList.add("devanagari")
        }

        // Only add sharada class if it's the selected script
        if (saved !== "sharada" && card.classList.contains("sharada")) {
          card.classList.remove("sharada")
        } else if (saved === "sharada" && !card.classList.contains("sharada")) {
          card.classList.add("sharada")
        }
      })

      this.setActiveScript(saved)

      // Restore scroll position to the target element after script changes
      if (targetElement) {
        requestAnimationFrame(() => {
          targetElement.scrollIntoView({ behavior: 'instant', block: 'center' })
        })
      }
    })
  }

  selectScript(event) {
    const scriptKey = event.currentTarget.dataset.scriptKey
    this.setActiveScript(scriptKey)
    localStorage.setItem("preferredScript", scriptKey)

    // Dispatch custom event for other controllers to listen to
    window.dispatchEvent(new CustomEvent('script:changed', {
      detail: { script: scriptKey }
    }))
  }

  setActiveScript(scriptKey) {
    // Update button states
    this.buttonTargets.forEach(btn => {
      if (btn.dataset.scriptKey === scriptKey) {
        btn.classList.add("active")
        btn.setAttribute("aria-pressed", "true")
      } else {
        btn.classList.remove("active")
        btn.setAttribute("aria-pressed", "false")
      }
    })

    // Update all line cards
    this.updateLineCards(scriptKey)
  }

  updateLineCards(scriptKey) {
    const lineCards = document.querySelectorAll("[data-controller~='line-card']")

    lineCards.forEach(card => {
      // Update card-level class for font styling
      card.classList.toggle("devanagari", scriptKey === "devanagari")
      card.classList.toggle("sharada", scriptKey === "sharada")

      // Update original line text
      const originalTarget = card.querySelector("[data-line-card-target='original']")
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
      const tokens = card.querySelectorAll("[data-line-card-target='token']")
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
    })
  }
}
