import InlineEditor from "inline_editor"

const GAP = 6
const MARGIN = 8
const GRACE = 250 // ms to move the pointer from the word to the note

// The last save of each note, for the copies of pages that Turbo keeps
const saves = new Map()

// The note on a word of the analysis, at the word. Pointing at the word with Cmd (or Ctrl) shows it. The icon in it, or
// a click with Cmd on any word, turns it into an editor.
export default class extends InlineEditor {
  static targets = ["text", "wordLink"]

  connect() {
    super.connect()
    saves.forEach(save => { if (this.element.dataset.renderedAt < save.data.updated_at) this.mark(save) })
  }

  disconnect() {
    clearTimeout(this.closing)
  }

  get isShown() { return this.element.matches(":popover-open") }

  get text() { return this.word?.dataset.notes || "" }
  get url() { return `/items/${this.word?.dataset.itemId}` }
  params(text) { return { item: { notes: text } } }
  failure(error) { return `Failed to save the note: ${error.message}` }

  point({ target, metaKey, ctrlKey }) {
    if (document.querySelector("dialog[open]")) return // over the note, opened by a link in it

    this.pointed = target.closest("[data-item-id]")
    if (this.element.contains(target) || (this.pointed && this.pointed === this.word)) clearTimeout(this.closing)
    else if (this.isShown) this.leaveSoon()
    if (metaKey || ctrlKey) this.read(this.pointed)
  }

  key(event) {
    if (["Meta", "Control"].includes(event.key)) this.read(this.pointed)
    if (event.key === "Enter" && event.target.matches(".has-note")) {
      if (event.target === this.word) this.edit(event) // the note is the last thing on the page, too far away for Tab
      else this.read(event.target)
    }
    if (event.key === "Escape" && this.isShown && !this.isElsewhere(event.target)) this.cancel(event) // the verse would react to it
  }

  // Escape in the search closes the search, and not a draft
  isElsewhere(target) {
    return this.isOpen && target.matches("input, textarea, select") && !this.element.contains(target)
  }

  // A finger cannot point
  click({ target, metaKey, ctrlKey, pointerType }) {
    const word = target.closest("[data-item-id]")
    if (word && (metaKey || ctrlKey)) {
      if (!this.isOpen) this.open(word)
      this.edit()
    } else if (word?.matches(".has-note") && pointerType === "touch") this.read(word)
    else if (!this.element.contains(target)) this.leave()
  }

  read(word) {
    if (word?.matches(".has-note") && word !== this.word && !this.isOpen) this.open(word)
  }

  open(word) {
    clearTimeout(this.closing)
    this.word = word
    this.textTarget.innerHTML = word.dataset.notesHtml || ""
    this.textareaTarget.placeholder = `Note on ${word.dataset.iast || word.dataset.form}`
    this.wordLinkTarget.href = `${this.url}/edit`
    this.element.showPopover()
    this.place()
  }

  leaveSoon() {
    clearTimeout(this.closing)
    this.closing = setTimeout(() => this.leave(), GRACE)
  }

  // An open editor may have a draft
  leave() {
    if (!this.isOpen) this.close()
  }

  close() {
    clearTimeout(this.closing)
    if (this.isOpen) return this.showEditor(false)
    if (this.element.contains(document.activeElement)) this.word?.focus({ preventScroll: true })
    if (this.isShown) this.element.hidePopover()
    this.word = null
  }

  // Every page that is open shows the note, whatever its popover does
  publish(save) {
    saves.set(save.data.id, save)
    this.application.controllers.filter(({ identifier }) => identifier === this.identifier).forEach(page => page.show(save))
  }

  show(save) {
    this.mark(save)
    if (this.isOpen && this.word.dataset.itemId === String(save.data.id)) this.close()
  }

  // The word is in both views of the analysis
  mark({ text, data }) {
    const present = text.trim() !== ""
    document.querySelectorAll(`[data-item-id="${data.id}"]`).forEach(word => {
      word.classList.toggle("has-note", present)
      word.toggleAttribute("tabindex", present)
      if (present) Object.assign(word, { tabIndex: 0, role: "button" })
      else word.removeAttribute("role")
      Object.assign(word.dataset, { notes: text, notesHtml: data.notes_html })
    })
  }

  // The editor has the size that the user gave it last
  showEditor(open) {
    const { style, classList } = this.element
    if (!open && this.isOpen) this.size = [ style.width, style.height ]
    const [ width, height ] = open && this.size || [ "", "" ]
    Object.assign(style, { width, height, maxWidth: "", maxHeight: "" })
    super.showEditor(open)
    classList.toggle("is-editing", open)
    if (open) this.place()
    else this.close()
  }

  resizeTextarea() {} // it fills the popover

  // Below the word, or above it, and always inside the window, also when it is dragged larger. The words of the list
  // stand below each other, so there it is to their left if it has room, and covers none of them.
  place() {
    if (!this.isShown) return

    const { style } = this.element
    Object.assign(style, { maxWidth: "", maxHeight: "" })
    const word = this.position = this.word.getClientRects()[0] || this.position // a draft stays open if its word is hidden
    const { offsetWidth: width, offsetHeight: height } = this.element
    const right = document.documentElement.clientWidth - MARGIN
    const bottom = window.innerHeight - MARGIN
    const above = word.top - GAP - height
    const below = word.bottom + GAP
    const beside = word.left - GAP - width
    const isBeside = this.word.matches(".word-entry-form") && beside >= MARGIN
    const top = Math.max(MARGIN, isBeside ? Math.min(word.top, bottom - height) : below + height <= bottom ? below : above >= MARGIN ? above : bottom - height)
    const left = isBeside ? beside : Math.max(MARGIN, Math.min(word.left, right - width))
    Object.assign(style, { left: `${left}px`, top: `${top}px` })
    if (this.isOpen) Object.assign(style, { maxWidth: `${right - left}px`, maxHeight: `${bottom - top}px` })
  }
}
