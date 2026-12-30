// The script of the verses. The reader chooses it at the top of a page, and it stays for the other pages.
export const currentScript = () => localStorage.getItem("preferredScript") || "devanagari"

// Shows the card of a verse in a script. What has no text in it is shown in Devanagari.
export function showScript(card, script = currentScript()) {
  card.classList.toggle("devanagari", script === "devanagari")
  card.classList.toggle("sharada", script === "sharada")

  const verse = card.querySelector("[data-lines]")
  const lines = JSON.parse(verse.dataset.lines)
  verse.replaceChildren(...(lines[script].length ? lines[script] : lines.devanagari).map(text => {
    const line = document.createElement("span")
    line.className = "verse-line"
    line.textContent = text
    return line
  }))

  card.querySelectorAll("[data-line-card-target~='token']").forEach(word => {
    word.textContent = (script === "devanagari" ? "" : word.dataset[script]) || word.dataset.form
  })
}
