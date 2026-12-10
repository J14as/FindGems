import { Controller } from "@hotwired/stimulus"

// Debounced live search with keyboard shortcut (/ or Cmd+K) and quick-pill fill
export default class extends Controller {
  static targets = ["input", "spinner"]
  static values = { delay: { type: Number, default: 320 } }

  connect() {
    this.timeout = null
    this.handleShortcut = this.onKeydown.bind(this)
    this.handleSubmitStart = () => this.toggleSpinner(true)
    this.handleSubmitEnd = () => this.toggleSpinner(false)

    window.addEventListener("keydown", this.handleShortcut)
    this.element.addEventListener("turbo:submit-start", this.handleSubmitStart)
    this.element.addEventListener("turbo:submit-end", this.handleSubmitEnd)
  }

  disconnect() {
    clearTimeout(this.timeout)
    window.removeEventListener("keydown", this.handleShortcut)
    this.element.removeEventListener("turbo:submit-start", this.handleSubmitStart)
    this.element.removeEventListener("turbo:submit-end", this.handleSubmitEnd)
  }

  search() {
    clearTimeout(this.timeout)
    this.timeout = setTimeout(() => {
      this.element.requestSubmit()
    }, this.delayValue)
  }

  clear() {
    clearTimeout(this.timeout)
    if (this.hasInputTarget) {
      this.inputTarget.value = ""
      this.inputTarget.focus()
    }
    this.element.requestSubmit()
  }

  toggleSpinner(active) {
    if (this.hasSpinnerTarget) {
      this.spinnerTarget.classList.toggle("hidden", !active)
    }
  }

  onKeydown(event) {
    if (!this.hasInputTarget) return
    const tag = document.activeElement?.tagName
    const isEditing = ["INPUT", "TEXTAREA", "SELECT"].includes(tag) || document.activeElement?.isContentEditable

    if ((event.key === "k" && (event.metaKey || event.ctrlKey)) || (event.key === "/" && !isEditing)) {
      event.preventDefault()
      this.inputTarget.focus()
      this.inputTarget.select()
    }
  }
}
