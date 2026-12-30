import { Controller } from "@hotwired/stimulus"

// The witnesses in a table of readings. One at a time shows its buttons, in a bar that floats at its siglum.
export default class extends Controller {
  // A finger "leaves" with every tap. Its click opens the bar.
  enter({ currentTarget, pointerType }) {
    if (pointerType !== "touch") this.show(currentTarget)
  }

  leave({ currentTarget, pointerType }) {
    if (pointerType !== "touch" && !currentTarget.querySelector(":focus-visible")) this.hide(currentTarget)
  }

  // A click focuses as well, but only the keyboard makes it visible
  focus({ currentTarget, target }) {
    if (target.matches(":focus-visible")) this.show(currentTarget)
  }

  // Without a related target, the focus did not move to another element
  blur({ currentTarget, relatedTarget }) {
    if (relatedTarget && !currentTarget.contains(relatedTarget)) this.hide(currentTarget)
  }

  open({ currentTarget }) {
    this.show(currentTarget.closest(".witness"))
  }

  closeOutside({ target }) {
    if (!this.shown?.contains(target)) this.close()
  }

  // The first press closes the manuscript, which lies above the bar
  escape() {
    if (!this.shown || document.body.classList.contains("modal-open")) return

    const siglum = this.shown.querySelector(".siglum")
    if (this.shown.contains(document.activeElement)) siglum.focus()
    this.close()
  }

  show(witness) {
    if (this.shown !== witness) this.close()
    this.shown = witness
    this.toggle(witness, true)
    this.place()
  }

  // Above the siglum, or below it if the header is in the way, and inside the window, next to the scroll bar
  place() {
    const actions = this.shown?.querySelector(".witness-actions")
    if (!actions) return

    actions.classList.remove("witness-actions--below")
    actions.style.left = ""
    const { top, right } = actions.getBoundingClientRect()
    const header = document.querySelector(".site-header").getBoundingClientRect().bottom
    actions.classList.toggle("witness-actions--below", top < header)
    actions.style.left = `${Math.min(0, document.documentElement.clientWidth - 16 - right)}px`
  }

  close() {
    if (this.shown) this.hide(this.shown)
  }

  hide(witness) {
    if (this.shown === witness) this.shown = null
    this.toggle(witness, false)
  }

  toggle(witness, open) {
    witness.querySelector(".witness-actions").hidden = !open
    witness.querySelector(".siglum").setAttribute("aria-expanded", open)
  }
}
