// Remembers the pages of this tab, for the back button in the header.
//
// Turbo numbers the entries of the browser history, but starts again at 0 after a full page load.
// Import this file before Turbo: it writes down the number that Turbo has to go on from.
const KEY = "visited-pages"

const load = () => JSON.parse(sessionStorage.getItem(KEY)) || { pages: [] }
const save = data => sessionStorage.setItem(KEY, JSON.stringify(data))
const position = () => history.state?.turbo?.restorationIndex ?? 0
const here = () => location.pathname + location.search

if (!history.state?.turbo) {
  const { left } = load()
  const cameFromMvot = document.referrer.startsWith(`${location.origin}/`)
  let index = 0
  // The same address again is a new entry only if the length of the history has changed, as after sending a form
  if (left?.url === here() && left.length === history.length) index = left.index
  else if (left && cameFromMvot) index = left.index + 1
  history.replaceState({ turbo: { restorationIndex: index } }, "")
}

addEventListener("pagehide", () => save({ ...load(), left: { index: position(), url: here(), length: history.length } }))

export function rememberPage(title) {
  const data = load()
  data.pages[position()] = { url: here(), title }
  save(data)
}

// Skips entries of the same page, which links to a footnote leave behind.
export function previousPage() {
  const { pages } = load()
  for (let steps = 1; steps <= position(); steps++) {
    const page = pages[position() - steps]
    if (page?.url !== here()) return { ...page, steps }
  }
}
