import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["container", "template", "translation"]

  addTranslation(event) {
    event.preventDefault()

    const content = this.templateTarget.innerHTML.replace(/NEW_RECORD/g, new Date().getTime())
    this.containerTarget.insertAdjacentHTML('beforeend', content)
  }

  removeTranslation(event) {
    event.preventDefault()

    const translationField = event.target.closest('[data-translations-target="translation"]')
    const destroyField = translationField.querySelector('input[name*="_destroy"]')

    if (destroyField) {
      // If the record exists in the database, mark it for destruction
      destroyField.value = '1'
      translationField.style.display = 'none'
    } else {
      // If it's a new record, just remove the element
      translationField.remove()
    }
  }

  handleTranslationWorkChange(event) {
    if (event.target.value === 'new') {
      // Navigate to new translation work form in the same window
      window.location.href = '/translation_works/new'
    }
  }
}
