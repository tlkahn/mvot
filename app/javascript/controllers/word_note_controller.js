import { Controller } from "@hotwired/stimulus"

const GAP = 6
const MARGIN = 8
const GRACE = 250 // ms to move the pointer from the word to the note

// The note on a word of the analysis, at the word. Pointing at the word with Cmd (or Ctrl) shows it.
export default class extends Controller {
  static targets = ["text"]

  disconnect() {
    clearTimeout(this.closing)
  }

  get isShown() { return this.element.matches(":popover-open") }

  point({ target, metaKey, ctrlKey }) {
    if (document.querySelector("dialog[open]")) return // over the note, opened by a link in it

    this.pointed = target.closest("[data-item-id]")
    if (this.element.contains(target) || (this.pointed && this.pointed === this.word)) clearTimeout(this.closing)
    else if (this.isShown) this.closeSoon()
    if (metaKey || ctrlKey) this.show(this.pointed)
  }

  key(event) {
    if (["Meta", "Control"].includes(event.key)) this.show(this.pointed)
    if (event.key === "Enter" && event.target.matches(".has-note")) this.show(event.target)
    if (event.key === "Escape" && this.isShown) {
      event.stopPropagation() // the verse would react to it
      this.close()
    }
  }

  // A finger cannot point
  click({ target, pointerType }) {
    const word = target.closest(".has-note")
    if (word && pointerType === "touch") this.show(word)
    else if (!this.element.contains(target)) this.close()
  }

  show(word) {
    if (!word?.matches(".has-note") || word === this.word) return

    clearTimeout(this.closing)
    this.word = word
    this.textTarget.innerHTML = word.dataset.notesHtml
    this.element.showPopover()
    this.place()
  }

  closeSoon() {
    clearTimeout(this.closing)
    this.closing = setTimeout(() => this.close(), GRACE)
  }

  close() {
    clearTimeout(this.closing)
    if (this.isShown) this.element.hidePopover()
    this.word = null
  }

  // Below the word, or above it, and always inside the window
  place() {
    if (!this.isShown) return

    const word = this.word.getClientRects()[0]
    const { offsetWidth: width, offsetHeight: height, style } = this.element
    const right = document.documentElement.clientWidth - MARGIN
    const bottom = window.innerHeight - MARGIN
    const above = word.top - GAP - height
    const top = word.bottom + GAP + height <= bottom ? word.bottom + GAP : above >= MARGIN ? above : bottom - height
    style.left = `${Math.max(MARGIN, Math.min(word.left, right - width))}px`
    style.top = `${Math.max(MARGIN, top)}px`
  }
}
