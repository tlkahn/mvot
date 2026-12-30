// app/javascript/controllers/line_script_selector_controller.js
import { Controller } from "@hotwired/stimulus"
import { showScript } from "verse_script"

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

    showScript(lineCard, scriptKey)
  }
}
