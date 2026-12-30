import { Controller } from "@hotwired/stimulus"

// The panel that shows a verse in a manuscript over the page. A link opens it with data-turbo-frame="manuscript-panel".
export default class extends Controller {
  static targets = ["frame"]

  open() {
    if (this.element.open) return

    document.body.classList.add("modal-open") // First, because the page hears at once that the focus moves
    this.element.showModal()
  }

  // The new content has replaced the button that had the focus. A panel that was closed while it loaded stays empty.
  loaded() {
    if (this.element.open) this.element.focus()
    else this.empty()
  }

  close() {
    if (!this.element.open) return

    this.element.close()
    this.closed()
  }

  closed() {
    if (this.element.open) return

    document.body.classList.remove("modal-open")
    this.empty()
  }

  // Without the address, the same link opens the panel again
  empty() {
    this.frameTarget.removeAttribute("src")
    this.frameTarget.replaceChildren()
  }

  backdropClick({ target }) {
    if (target === this.element) this.close()
  }

  // The page under the panel must not hear Escape: it would close something there, and keep the panel open
  keydown(event) {
    event.stopPropagation()
  }
}
