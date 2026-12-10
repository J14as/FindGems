import { Controller } from "@hotwired/stimulus"

// Slide-over quick-guide drawer powered by <turbo-frame id="gem_drawer">
export default class extends Controller {
  static targets = ["backdrop", "panel"]

  connect() {
    this.onKeydown = (e) => {
      if (e.key === "Escape") this.close()
    }
    window.addEventListener("keydown", this.onKeydown)
  }

  disconnect() {
    window.removeEventListener("keydown", this.onKeydown)
    document.body.classList.remove("overflow-hidden")
  }

  open() {
    this.element.classList.remove("hidden")
    document.body.classList.add("overflow-hidden")
    requestAnimationFrame(() => {
      if (this.hasBackdropTarget) this.backdropTarget.classList.remove("opacity-0")
      if (this.hasPanelTarget) this.panelTarget.classList.remove("translate-x-full")
    })
  }

  close() {
    if (this.hasBackdropTarget) this.backdropTarget.classList.add("opacity-0")
    if (this.hasPanelTarget) this.panelTarget.classList.add("translate-x-full")
    document.body.classList.remove("overflow-hidden")

    setTimeout(() => {
      this.element.classList.add("hidden")
      const frame = document.getElementById("gem_drawer")
      if (frame) {
        frame.removeAttribute("src")
        frame.innerHTML = ""
      }
    }, 200)
  }

  frameLoaded() {
    const frame = document.getElementById("gem_drawer")
    if (frame && frame.innerHTML.trim().length > 0) {
      this.open()
    }
  }
}
