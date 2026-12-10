import { Controller } from "@hotwired/stimulus"

// One-click copy for `bundle add` commands and syntax-highlighted code snippets
export default class extends Controller {
  static targets = ["label"]
  static values = { text: String }

  async copy(event) {
    event.preventDefault()
    const text = this.hasTextValue ? this.textValue : (event.currentTarget.dataset.clipboardTextValue || "")
    if (!text) return

    try {
      if (navigator.clipboard && window.isSecureContext) {
        await navigator.clipboard.writeText(text)
      } else {
        this.fallbackCopy(text)
      }
      this.showFeedback("Copied!")
    } catch {
      this.fallbackCopy(text)
      this.showFeedback("Copied!")
    }
  }

  fallbackCopy(text) {
    const textarea = document.createElement("textarea")
    textarea.value = text
    textarea.setAttribute("readonly", "")
    textarea.style.position = "fixed"
    textarea.style.opacity = "0"
    document.body.appendChild(textarea)
    textarea.select()
    document.execCommand("copy")
    document.body.removeChild(textarea)
  }

  showFeedback(message) {
    if (!this.hasLabelTarget) return
    const original = this.originalLabel || this.labelTarget.textContent
    this.originalLabel = original
    this.labelTarget.textContent = message

    clearTimeout(this.resetTimer)
    this.resetTimer = setTimeout(() => {
      if (this.hasLabelTarget) {
        this.labelTarget.textContent = this.originalLabel
      }
    }, 1800)
  }
}
