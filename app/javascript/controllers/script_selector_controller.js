// app/javascript/controllers/script_selector_controller.js
import { Controller } from "@hotwired/stimulus"
import { currentScript, showScript } from "verse_script"

export default class extends Controller {
  static targets = ["button"]

  connect() {
    // Defer initialization to avoid forcing layout before page is fully loaded
    requestAnimationFrame(() => {
      // Save the current scroll position and target element before making changes
      const hash = window.location.hash
      let targetElement = null
      if (hash) {
        targetElement = document.querySelector(hash)
      }

      this.setActiveScript(currentScript())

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

    document.querySelectorAll("[data-controller~='line-card']").forEach(card => showScript(card, scriptKey))
  }
}
