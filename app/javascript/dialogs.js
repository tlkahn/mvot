// The desktop window has no confirm() and alert(): its web view answers "no" without asking.
// Resolves to true if the user agrees.
export function ask(message, _form, _submitter, { cancel = true } = {}) {
  const dialog = document.createElement("dialog")
  dialog.className = "ask-dialog"
  dialog.innerHTML = `<form method="dialog"><p></p><div class="form-actions">
    ${cancel ? '<button class="btn btn-secondary">Cancel</button>' : ""}
    <button class="btn btn-primary" value="ok" autofocus>OK</button></div></form>`
  dialog.querySelector("p").textContent = message
  dialog.setAttribute("aria-label", message)
  // Escape closes only the dialog. Behind it, the same key would throw away an unsaved edit.
  dialog.addEventListener("keydown", event => event.stopPropagation())
  document.body.append(dialog)
  dialog.showModal()

  return new Promise(resolve => dialog.addEventListener("close", () => {
    dialog.remove()
    // The browser gives the focus back, but Chrome has moved the caret to the button that was clicked
    const focused = document.activeElement
    focused.blur()
    focused.focus({ preventScroll: true })
    resolve(dialog.returnValue === "ok")
  }, { once: true }))
}

window.alert = message => { ask(message, null, null, { cancel: false }) }
