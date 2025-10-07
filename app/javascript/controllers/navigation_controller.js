import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="navigation"
export default class extends Controller {
  static targets = ["menu", "toggle", "themeIcon", "chapterNav", "prevBtn", "nextBtn"]
  static values = {
    workId: Number,
    currentChapter: Number,
    availableChapters: Array
  }

  connect() {
    this.isExpanded = false
    // Load saved theme preference or default to light
    const savedTheme = localStorage.getItem("theme") || "light"
    this.setTheme(savedTheme)
    this.updateChapterNav()

    // Bind click outside handler
    this.handleClickOutside = this.handleClickOutside.bind(this)
  }

  disconnect() {
    // Clean up event listener
    document.removeEventListener('click', this.handleClickOutside)
  }

  toggleMenu(event) {
    event?.stopPropagation()
    this.isExpanded = !this.isExpanded

    if (this.isExpanded) {
      this.menuTarget.classList.remove("hidden")
      this.toggleTarget.textContent = "×"
      // Add click listener to document after a small delay to avoid immediate trigger
      setTimeout(() => {
        document.addEventListener('click', this.handleClickOutside)
      }, 0)
    } else {
      this.menuTarget.classList.add("hidden")
      this.toggleTarget.textContent = "+"
      document.removeEventListener('click', this.handleClickOutside)
    }
  }

  handleClickOutside(event) {
    // Check if click is outside both the menu and toggle button
    if (!this.element.contains(event.target)) {
      this.closeMenu()
    }
  }

  closeMenu() {
    if (this.isExpanded) {
      this.isExpanded = false
      this.menuTarget.classList.add("hidden")
      this.toggleTarget.textContent = "+"
      document.removeEventListener('click', this.handleClickOutside)
    }
  }

  toggleTheme() {
    const currentTheme = document.documentElement.getAttribute("data-theme")
    const newTheme = currentTheme === "night" ? "light" : "night"
    this.setTheme(newTheme)
    localStorage.setItem("theme", newTheme)
    this.closeMenu()
  }

  setTheme(theme) {
    if (theme === "night") {
      document.documentElement.setAttribute("data-theme", "night")
      this.themeIconTarget.textContent = "☀"
    } else {
      document.documentElement.removeAttribute("data-theme")
      this.themeIconTarget.textContent = "☾"
    }
  }

  scrollToTop(event) {
    event.preventDefault()
    window.scrollTo({ top: 0, behavior: 'smooth' })
    this.closeMenu()
  }

  updateChapterNav() {
    if (!this.hasChapterNavTarget || !this.hasWorkIdValue || !this.availableChaptersValue || this.availableChaptersValue.length === 0) {
      return
    }

    // Show chapter navigation
    this.chapterNavTarget.classList.remove("hidden")

    const currentChapter = this.currentChapterValue || null
    const chapters = this.availableChaptersValue
    const currentIndex = currentChapter ? chapters.indexOf(currentChapter) : -1

    // Enable/disable prev button
    if (this.hasPrevBtnTarget) {
      if (currentIndex > 0) {
        this.prevBtnTarget.disabled = false
        this.prevBtnTarget.classList.remove("disabled")
      } else {
        this.prevBtnTarget.disabled = true
        this.prevBtnTarget.classList.add("disabled")
      }
    }

    // Enable/disable next button
    if (this.hasNextBtnTarget) {
      if (currentIndex >= 0 && currentIndex < chapters.length - 1) {
        this.nextBtnTarget.disabled = false
        this.nextBtnTarget.classList.remove("disabled")
      } else {
        this.nextBtnTarget.disabled = true
        this.nextBtnTarget.classList.add("disabled")
      }
    }
  }

  prevChapter(event) {
    event.preventDefault()
    const currentChapter = this.currentChapterValue || null
    const chapters = this.availableChaptersValue
    const currentIndex = currentChapter ? chapters.indexOf(currentChapter) : -1

    if (currentIndex > 0) {
      const prevChapter = chapters[currentIndex - 1]
      this.closeMenu()
      window.location.href = `/works/${this.workIdValue}/lines?chapter=${prevChapter}`
    }
  }

  nextChapter(event) {
    event.preventDefault()
    const currentChapter = this.currentChapterValue || null
    const chapters = this.availableChaptersValue
    const currentIndex = currentChapter ? chapters.indexOf(currentChapter) : -1

    if (currentIndex >= 0 && currentIndex < chapters.length - 1) {
      const nextChapter = chapters[currentIndex + 1]
      this.closeMenu()
      window.location.href = `/works/${this.workIdValue}/lines?chapter=${nextChapter}`
    }
  }
}
