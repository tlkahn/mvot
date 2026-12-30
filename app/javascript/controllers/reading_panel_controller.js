import { Controller } from "@hotwired/stimulus"

// A reading with its panels: the diff, and the note of each witness. At most one of them is open.
export default class extends Controller {
  static targets = ["row", "panel", "button"]

  toggle({ currentTarget }) {
    const panel = this.panelTargets.find(panel => panel.id === currentTarget.getAttribute("aria-controls"))
    this.show(panel.hidden ? panel : null)
  }

  close() {
    const open = this.panelTargets.find(panel => !panel.hidden)
    const focused = open?.contains(document.activeElement)
    this.show(null)
    if (focused) this.witnessOf(open).querySelector(".siglum").focus()
  }

  show(open) {
    this.panelTargets.forEach(panel => { panel.hidden = panel !== open })
    this.rowTarget.hidden = !open
    this.buttonTargets.forEach(button => {
      button.setAttribute("aria-expanded", button.getAttribute("aria-controls") === open?.id)
    })
    if (open) this.dispatch("opened", { target: open, bubbles: false })
  }

  noteSaved({ target, detail: { present } }) {
    this.witnessOf(target).classList.toggle("witness--noted", present)
  }

  witnessOf(panel) {
    return this.buttonTargets.find(button => button.getAttribute("aria-controls") === panel.id).closest(".witness")
  }
}
