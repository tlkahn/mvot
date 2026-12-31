import { Controller } from "@hotwired/stimulus"

// The dictionary entry of a word in the search analysis, over the page
export default class extends Controller {
  static targets = ["dialog", "entry"]

  async open(event) {
    event.preventDefault()
    const { lemma } = event.currentTarget.dataset
    this.entryTarget.textContent = "Loading…"
    document.body.classList.add("modal-open")
    this.dialogTarget.showModal()

    const request = this.request = {}
    const entry = await this.entry(lemma)
    if (request === this.request) this.entryTarget.innerHTML = entry
  }

  async entry(lemma) {
    try {
      const response = await fetch(`/words/${encodeURIComponent(lemma)}`, { headers: { Accept: "text/html" } })
      if (!response.ok) throw new Error(response.status)
      return await response.text()
    } catch {
      return `<div class="alert alert-danger">Error loading word details.</div>`
    }
  }

  close() {
    if (this.dialogTarget.open) this.dialogTarget.close()
  }

  closed() {
    document.body.classList.remove("modal-open")
  }

  // The page must not hear these: a click would close the search results, and Escape the verse
  click(event) {
    event.stopPropagation()
    if (event.target === this.dialogTarget) this.close()
  }

  keydown(event) {
    event.stopPropagation()
  }
}
