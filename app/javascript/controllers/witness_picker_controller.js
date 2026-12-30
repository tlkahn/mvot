import { Controller } from "@hotwired/stimulus"

// The menu with the edition and the manuscripts. The choice is a part of the address.
export default class extends Controller {
  // Turbo keeps its copy of the page as it was left, after the choice
  connect() {
    this.element.value = this.element.querySelector("[selected]").value
  }

  choose() {
    const url = new URL(location)
    url.hash = "" // the verse stays where it is
    if (this.element.value) url.searchParams.set("witness", this.element.value)
    else url.searchParams.delete("witness")

    const stay = this.rememberPlace()
    addEventListener("turbo:load", () => {
      if (location.search === url.search) requestAnimationFrame(() => requestAnimationFrame(stay)) // after the scripts are applied
    }, { once: true })
    window.Turbo.visit(url, { action: "replace", refresh: { scroll: "preserve" } })
  }

  // The verses above get another height with another text. Returns a function that puts the first visible one back.
  rememberPlace() {
    const top = id => document.querySelector(`#${id} .orig-text`)?.getBoundingClientRect().top
    const header = document.querySelector(".site-header").getBoundingClientRect().bottom
    const verse = [...document.querySelectorAll(".line-card .orig-text")].find(verse => verse.getBoundingClientRect().bottom > header)
    const id = scrollY > 0 && verse?.closest(".line-card").id
    const before = id && top(id)

    return () => {
      document.querySelector(".witness-picker")?.focus({ preventScroll: true })
      if (id) scrollBy({ top: top(id) - before, behavior: "instant" })
    }
  }
}
