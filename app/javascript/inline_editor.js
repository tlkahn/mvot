import { Controller } from "@hotwired/stimulus"

// The last save of each text. Turbo keeps copies of the pages, with their drafts, and a copy may be older.
const saves = new Map()
let count = 0

// A text that is edited in its place on the page. A subclass says which one:
//   text                 the saved text (get and set)
//   url, params(text)    where and how it is saved
//   failure(error)       what the user is told if that fails
//   showSaved(data)      puts the saved text on the page
export default class extends Controller {
  static targets = ["display", "editor", "textarea", "saveButton", "cancelButton"]

  connect() {
    this.setSaving(false) // Turbo may have kept a copy of the page from the middle of a save
    this.element.dataset.savesBefore ??= count // a copy has it already, a page from the server does not
    this.catchUp()
  }

  // Shows what was saved since the server made this page
  catchUp() {
    const save = saves.get(this.key)
    if (!save || save.number <= this.element.dataset.savesBefore) return

    // A field that was only opened still has the old text
    const hasDraft = this.isOpen && ![this.text, save.text].includes(this.textareaTarget.value)
    this.text = save.text
    this.showSaved(save.data)
    if (!hasDraft) this.showEditor(false)
  }

  get key() { return `${this.identifier} ${this.url}` }

  edit(e) {
    this.stop(e)
    if (this.isOpen) return this.textareaTarget.focus() // with a draft, or with a text that is being saved

    this.showEditor(true)
    this.textareaTarget.value = this.text
    this.textareaTarget.focus()
    this.resizeTextarea()
  }

  // The key must not reach the page during a save either: the line card would react to Esc
  cancel(e) {
    this.stop(e)
    if (this.saving) return

    this.textareaTarget.value = this.text
    this.showEditor(false)
  }

  async save(e) {
    this.stop(e)
    if (this.saving) return

    const text = this.textareaTarget.value
    this.textareaTarget.focus() // a click on Save took it, and the button is about to be disabled
    this.setSaving(true)
    try {
      const response = await fetch(this.url, {
        method: "PATCH",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": this.csrfToken(),
          "Accept": "application/json"
        },
        body: JSON.stringify(this.params(text))
      })
      if (!response.ok) throw new Error(await this.reason(response))

      const data = await response.json()
      saves.set(this.key, { text, data, number: ++count })
      // The user may have left the page, and may have come back to a copy of it
      this.application.controllers.filter(({ key }) => key === this.key).forEach(editor => editor.catchUp())
    } catch (error) {
      console.error("Failed to save:", error)
      alert(this.failure(error))
    } finally {
      this.setSaving(false)
    }
  }

  // A record that is not valid comes back as { field: [messages] }, with "base" for the record as a whole
  async reason(response) {
    const errors = Object.entries(await response.json().catch(() => ({})))
    const messages = errors.filter(([, list]) => Array.isArray(list))
                           .flatMap(([field, list]) => list.map(message => field === "base" ? message : `${field} ${message}`))
    return messages.join(" ") || `HTTP error! status: ${response.status}`
  }

  // The field is not disabled, because that would take the focus away
  setSaving(saving) {
    this.saving = saving
    this.textareaTarget.readOnly = saving
    this.saveButtonTarget.disabled = saving
    this.cancelButtonTarget.disabled = saving
    this.saveButtonTarget.textContent = saving ? "Saving..." : "Save"
  }

  get isOpen() {
    return !this.editorTarget.classList.contains("hidden")
  }

  showEditor(open) {
    this.displayTarget.classList.toggle("hidden", open)
    this.editorTarget.classList.toggle("hidden", !open)
  }

  resizeTextarea() {
    const textarea = this.textareaTarget
    textarea.style.height = "auto"
    textarea.style.height = textarea.scrollHeight + "px"
  }

  handleKeydown(e) {
    if ((e.metaKey || e.ctrlKey) && e.key === "Enter") this.save(e)
    if (e.key === "Escape") this.cancel(e)
  }

  stop(e) {
    e?.preventDefault()
    e?.stopPropagation()
  }

  csrfToken() {
    return document.querySelector('meta[name="csrf-token"]')?.content || ""
  }
}
