import { Controller } from "@hotwired/stimulus"

// Live Markdown preview for Admin documentation textareas
export default class extends Controller {
  static targets = ["source", "output"]
  static values = { url: String }

  connect() {
    this.timer = null
  }

  disconnect() {
    clearTimeout(this.timer)
  }

  preview() {
    clearTimeout(this.timer)
    this.timer = setTimeout(() => this.renderPreview(), 300)
  }

  async renderPreview() {
    if (!this.hasSourceTarget || !this.hasOutputTarget) return

    const token = document.querySelector("meta[name='csrf-token']")?.content
    const body = new URLSearchParams({ content: this.sourceTarget.value })

    try {
      const response = await fetch(this.urlValue, {
        method: "POST",
        headers: {
          "Accept": "text/html",
          "Content-Type": "application/x-www-form-urlencoded",
          "X-CSRF-Token": token
        },
        body
      })
      if (response.ok) {
        this.outputTarget.innerHTML = await response.text()
      }
    } catch {
      // Ignore transient preview errors while typing
    }
  }
}
