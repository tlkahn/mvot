// Remembers the pages of this tab, for the back button in the header.
//
// Turbo numbers the entries of the browser history, but starts again at 0 after a full page load.
// Import this file before Turbo: it writes down the number that Turbo has to go on from.
const KEY = "visited-pages"

const load = () => JSON.parse(sessionStorage.getItem(KEY)) || { pages: [] }
const save = data => sessionStorage.setItem(KEY, JSON.stringify(data))
const position = () => history.state?.turbo?.restorationIndex ?? 0
// The works list has two addresses
const here = () => (location.pathname === "/works" ? "/" : location.pathname) + location.search
// Tells whether the entry changed. Some web views, such as the desktop window on macOS 15, have only
// history.length, which stops growing when the history is full.
const entry = () => window.navigation?.currentEntry?.key ?? history.length

if (!history.state?.turbo) {
  const { left } = load()
  const cameFromMvot = document.referrer.startsWith(`${location.origin}/`)
  let index = 0
  // The same address again can be the same entry, or a new one, as after sending a form
  if (left?.url === here() && left.entry === entry()) index = left.index
  else if (left && cameFromMvot) index = left.index + 1
  history.replaceState({ turbo: { restorationIndex: index } }, "")
}

addEventListener("pagehide", () => save({ ...load(), left: { index: position(), url: here(), entry: entry() } }))

export function rememberPage(title, form) {
  const data = load()
  data.pages[position()] = { url: here(), title, form }
  save(data)
}

// Until rememberPage is called for this entry again, previousPage skips it.
export function markFormAsSent(sent) {
  const data = load()
  data.pages[position()].sent = sent
  save(data)
}

// Skips forms that were sent, and entries of the same page, which links to a footnote leave behind.
// A form that came back with errors has the address of the record, but is another page.
export function previousPage() {
  const { pages } = load()
  const form = pages[position()]?.form
  for (let steps = 1; steps <= position(); steps++) {
    const page = pages[position() - steps]
    if (!page?.sent && (page?.url !== here() || page.form !== form)) return { ...page, steps }
  }
}
