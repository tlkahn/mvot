import { Controller } from "@hotwired/stimulus"

const MARGIN = 8

// A marked word of a manuscript. Pointing at it, Tab or a tap shows the word of the edition.
export default class extends Controller {
  static targets = ["tip"]

  connect() {
    this.hide() // it may be open on Turbo's copy of the page
  }

  // A tap gives the focus as well, and is not followed by a pointer that leaves
  enter({ pointerType }) {
    if (pointerType !== "touch") this.show()
  }

  leave({ pointerType }) {
    if (pointerType !== "touch" && document.activeElement !== this.element) this.hide()
  }

  show() {
    const tip = this.tipTarget
    tip.hidden = false
    tip.style.left = ""
    tip.classList.remove("is-below")

    const { left, right, top } = tip.getBoundingClientRect()
    const space = document.documentElement.clientWidth - MARGIN
    tip.style.left = `${Math.max(MARGIN - left, Math.min(0, space - right))}px`
    tip.classList.toggle("is-below", top < document.querySelector(".site-header").getBoundingClientRect().bottom)
  }

  hide() {
    this.tipTarget.hidden = true
  }
}
