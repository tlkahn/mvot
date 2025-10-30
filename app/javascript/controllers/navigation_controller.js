import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="navigation"
export default class extends Controller {
  static targets = ["menu", "toggle", "themeIcon", "chapterNav", "prevBtn", "nextBtn"]
  static values = {
    workId: Number,
    currentChapter: Number,
    availableChapters: { type: Array, default: [] }
  }

  connect() {
    // Defer initialization to avoid blocking Turbo
    queueMicrotask(() => this.initialize())
  }

  initialize() {
    try {
      this.isExpanded = false
      // Load saved theme preference or default to light
      const savedTheme = localStorage.getItem("theme") || "light"
      this.setTheme(savedTheme)
      this.updateChapterNav()

      // Bind event handlers
      this.handleClickOutside = this.handleClickOutside.bind(this)
      this.handleEscKey = this.handleEscKey.bind(this)
    } catch (e) {
      console.error("[navigation#initialize]", e)
      // Fail gracefully - ensure basic functionality
      this.isExpanded = false
    }
  }

  disconnect() {
    // Clean up event listeners
    document.removeEventListener('click', this.handleClickOutside)
    document.removeEventListener('keydown', this.handleEscKey)
  }

  toggleMenu(event) {
    event?.stopPropagation()
    this.isExpanded = !this.isExpanded

    if (this.isExpanded) {
      this.menuTarget.classList.remove("hidden")
      this.toggleTarget.textContent = "×"
      // Add event listeners to document after a small delay to avoid immediate trigger
      setTimeout(() => {
        document.addEventListener('click', this.handleClickOutside)
        document.addEventListener('keydown', this.handleEscKey)
      }, 0)
    } else {
      this.menuTarget.classList.add("hidden")
      this.toggleTarget.textContent = "+"
      document.removeEventListener('click', this.handleClickOutside)
      document.removeEventListener('keydown', this.handleEscKey)
    }
  }

  handleClickOutside(event) {
    // Check if click is outside both the menu and toggle button
    if (!this.element.contains(event.target)) {
      this.closeMenu()
    }
  }

  handleEscKey(event) {
    // Close menu when ESC key is pressed
    if (event.key === 'Escape') {
      this.closeMenu()
    }
  }

  closeMenu() {
    if (this.isExpanded) {
      this.isExpanded = false
      this.menuTarget.classList.add("hidden")
      this.toggleTarget.textContent = "+"
      document.removeEventListener('click', this.handleClickOutside)
      document.removeEventListener('keydown', this.handleEscKey)
    }
  }

  toggleTheme() {
    const currentTheme = document.documentElement.getAttribute("data-theme")
    const newTheme = currentTheme === "night" ? "light" : "night"
    this.setTheme(newTheme)
    localStorage.setItem("theme", newTheme)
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
    try {
      // Ensure chapters is always an array
      const chapters = Array.isArray(this.availableChaptersValue) ? this.availableChaptersValue : []

      // Always show the navigation menu (it contains theme toggle, meta toggle, etc.)
      if (this.hasChapterNavTarget) {
        this.chapterNavTarget.classList.remove("hidden")
      }

      // Only proceed with chapter button logic if we have work and chapters
      if (!this.hasWorkIdValue || chapters.length === 0) {
        // Disable chapter navigation buttons if no chapters
        if (this.hasPrevBtnTarget) {
          this.prevBtnTarget.disabled = true
          this.prevBtnTarget.classList.add("disabled")
        }
        if (this.hasNextBtnTarget) {
          this.nextBtnTarget.disabled = true
          this.nextBtnTarget.classList.add("disabled")
        }
        return
      }

      const currentChapter = this.currentChapterValue || null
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
    } catch (e) {
      console.error("[navigation#updateChapterNav]", e)
      // Fail gracefully - but still show the nav menu
      if (this.hasChapterNavTarget) {
        this.chapterNavTarget.classList.remove("hidden")
      }
    }
  }

  prevChapter(event) {
    event.preventDefault()
    try {
      const currentChapter = this.currentChapterValue || null
      const chapters = Array.isArray(this.availableChaptersValue) ? this.availableChaptersValue : []
      const currentIndex = currentChapter ? chapters.indexOf(currentChapter) : -1

      if (currentIndex > 0) {
        const prevChapter = chapters[currentIndex - 1]
        this.closeMenu()
        window.location.href = `/works/${this.workIdValue}/lines?chapter=${prevChapter}`
      }
    } catch (e) {
      console.error("[navigation#prevChapter]", e)
    }
  }

  nextChapter(event) {
    event.preventDefault()
    try {
      const currentChapter = this.currentChapterValue || null
      const chapters = Array.isArray(this.availableChaptersValue) ? this.availableChaptersValue : []
      const currentIndex = currentChapter ? chapters.indexOf(currentChapter) : -1

      if (currentIndex >= 0 && currentIndex < chapters.length - 1) {
        const nextChapter = chapters[currentIndex + 1]
        this.closeMenu()
        window.location.href = `/works/${this.workIdValue}/lines?chapter=${nextChapter}`
      }
    } catch (e) {
      console.error("[navigation#nextChapter]", e)
    }
  }
}
