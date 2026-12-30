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
      // Turbo may bring back a page that was left with the menu open
      this.showMenu(false)

      // Set up system theme preference detection
      this.systemThemeQuery = window.matchMedia('(prefers-color-scheme: dark)')
      this.handleSystemThemeChange = this.handleSystemThemeChange.bind(this)
      this.systemThemeQuery.addEventListener('change', this.handleSystemThemeChange)

      // Load saved theme preference or follow system preference
      const savedTheme = localStorage.getItem("theme")
      if (savedTheme) {
        this.setTheme(savedTheme)
      } else {
        // No saved preference - follow system
        this.setTheme(this.getSystemTheme())
      }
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
    // Clean up system theme listener
    if (this.systemThemeQuery) {
      this.systemThemeQuery.removeEventListener('change', this.handleSystemThemeChange)
    }
  }

  getSystemTheme() {
    return this.systemThemeQuery?.matches ? "night" : "light"
  }

  handleSystemThemeChange() {
    // Only auto-switch if user hasn't set a manual preference
    if (!localStorage.getItem("theme")) {
      this.setTheme(this.getSystemTheme())
    }
  }

  toggleMenu(event) {
    event?.stopPropagation()
    this.showMenu(!this.isExpanded)

    if (this.isExpanded) {
      // Add event listeners to document after a small delay to avoid immediate trigger
      setTimeout(() => {
        document.addEventListener('click', this.handleClickOutside)
        document.addEventListener('keydown', this.handleEscKey)
      }, 0)
    } else {
      document.removeEventListener('click', this.handleClickOutside)
      document.removeEventListener('keydown', this.handleEscKey)
    }
  }

  showMenu(open) {
    this.isExpanded = open
    this.menuTarget.classList.toggle("hidden", !open)
    if (this.hasToggleTarget) this.toggleTarget.setAttribute("aria-expanded", open)
  }

  handleClickOutside(event) {
    // Check if click is outside both the menu and toggle button
    const clickedInMenu = this.hasMenuTarget && this.menuTarget.contains(event.target)
    const clickedOnToggle = this.hasToggleTarget && this.toggleTarget.contains(event.target)

    if (!clickedInMenu && !clickedOnToggle) {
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
      this.showMenu(false)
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

  resetToSystem() {
    localStorage.removeItem("theme")
    this.setTheme(this.getSystemTheme())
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

      if (!this.hasChapterNavTarget) {
        return
      }

      // Always show the navigation items (Theme, Meta, Top buttons are always useful)
      this.chapterNavTarget.classList.remove("hidden")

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
      // Fail gracefully - hide chapter nav if there's an error
      if (this.hasChapterNavTarget) {
        this.chapterNavTarget.classList.add("hidden")
      }
    }
  }

  // The rest of the address stays, such as the chosen manuscript
  chapterUrl(chapter) {
    const params = new URLSearchParams(location.search)
    params.set("chapter", chapter)
    return `/works/${this.workIdValue}/lines?${params}`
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
        window.location.href = this.chapterUrl(prevChapter)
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
        window.location.href = this.chapterUrl(nextChapter)
      }
    } catch (e) {
      console.error("[navigation#nextChapter]", e)
    }
  }
}
