import { Controller } from "@hotwired/stimulus"

// Persistent side-by-side gem comparison tray (up to 3 gems via localStorage)
export default class extends Controller {
  static targets = ["dock", "list", "count", "compareLink", "toggleButton"]
  static values = { compareUrl: String }

  connect() {
    this.storageKey = "find_gems_compare_list"
    this.syncUI()
    this.boundFrameLoad = () => this.syncUI()
    document.addEventListener("turbo:frame-load", this.boundFrameLoad)
    document.addEventListener("turbo:load", this.boundFrameLoad)
  }

  disconnect() {
    document.removeEventListener("turbo:frame-load", this.boundFrameLoad)
    document.removeEventListener("turbo:load", this.boundFrameLoad)
  }

  toggle(event) {
    event.preventDefault()
    const name = event.currentTarget.dataset.gemName
    if (!name) return

    let items = this.items()
    if (items.includes(name)) {
      items = items.filter((item) => item !== name)
    } else {
      if (items.length >= 3) {
        items = [...items.slice(1), name]
      } else {
        items.push(name)
      }
    }

    localStorage.setItem(this.storageKey, JSON.stringify(items))
    this.syncUI()
  }

  remove(event) {
    event.preventDefault()
    const name = event.currentTarget.dataset.gemName
    const items = this.items().filter((item) => item !== name)
    localStorage.setItem(this.storageKey, JSON.stringify(items))
    this.syncUI()
  }

  clear(event) {
    event.preventDefault()
    localStorage.removeItem(this.storageKey)
    this.syncUI()
  }

  items() {
    try {
      const parsed = JSON.parse(localStorage.getItem(this.storageKey) || "[]")
      return Array.isArray(parsed) ? parsed : []
    } catch {
      return []
    }
  }

  syncUI() {
    const items = this.items()

    // Update all + Compare / Comparing buttons inside cards
    document.querySelectorAll("[data-compare-gem]").forEach((btn) => {
      const gemName = btn.dataset.compareGem
      const selected = items.includes(gemName)
      btn.textContent = selected ? "✓ In Compare" : "+ Compare"
      btn.classList.toggle("clay-btn-ruby", selected)
      btn.classList.toggle("clay-pill", !selected)
      btn.classList.toggle("text-slate-600", !selected)
    })

    if (!this.hasDockTarget) return

    if (items.length === 0) {
      this.dockTarget.classList.add("hidden")
      return
    }

    this.dockTarget.classList.remove("hidden")
    if (this.hasCountTarget) {
      this.countTarget.textContent = `${items.length}/3`
    }

    if (this.hasListTarget) {
      this.listTarget.innerHTML = items
        .map(
          (name) => `
          <span class="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-white text-slate-800 font-mono text-xs font-semibold shadow-xs border border-slate-200/80">
            ${this.escapeHtml(name)}
            <button type="button" data-action="compare#remove" data-gem-name="${this.escapeHtml(name)}" class="text-slate-400 hover:text-rose-600 cursor-pointer font-sans" aria-label="Remove ${this.escapeHtml(name)}">&times;</button>
          </span>
        `
        )
        .join("")
    }

    if (this.hasCompareLinkTarget) {
      this.compareLinkTarget.href = `${this.compareUrlValue}?gems=${encodeURIComponent(items.join(","))}`
    }
  }

  escapeHtml(str) {
    return str.replace(/[&<>"']/g, (ch) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[ch]))
  }
}
