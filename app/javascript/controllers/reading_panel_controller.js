import { Controller } from "@hotwired/stimulus"

// A reading with its panels: the diff, and the note of each witness. At most one of them is open.
export default class extends Controller {
  static targets = ["row", "panel", "button"]

  toggle({ currentTarget }) {
    const panel = this.panelTargets.find(panel => panel.id === currentTarget.getAttribute("aria-controls"))
    this.opener = currentTarget
    this.show(panel.hidden ? panel : null)
  }

  // The panel may be hidden already, if saving its note took long and the user opened another one
  close({ target }) {
    const panel = target.closest(".reading-panel")
    if (panel.hidden) return

    const focused = panel.contains(document.activeElement)
    this.show(null)
    if (focused) this.witnessOf(panel).querySelector(".siglum").focus()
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

  // All witnesses share the diff. It belongs to the one that opened it.
  witnessOf(panel) {
    const buttons = this.buttonTargets.filter(button => button.getAttribute("aria-controls") === panel.id)
    return (buttons.includes(this.opener) ? this.opener : buttons[0]).closest(".witness")
  }
}
