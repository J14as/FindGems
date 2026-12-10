import { Controller } from "@hotwired/stimulus"

// Theme switcher (6 themes) + Light/Dark mode toggle persisted in localStorage
export default class extends Controller {
  static targets = ["menu", "themeOption", "modeLabel", "sunIcon", "moonIcon", "activeThemeBadge"]

  connect() {
    this.themeKey = "find_gems_theme"
    this.modeKey = "find_gems_mode"

    const params = new URLSearchParams(window.location.search)
    const theme = params.get("theme") || localStorage.getItem(this.themeKey) || "clay"
    const mode = params.get("mode") || localStorage.getItem(this.modeKey) || "light"
    this.apply(theme, mode)

    this.onOutsideClick = (event) => {
      if (this.hasMenuTarget && !this.element.contains(event.target)) {
        this.menuTarget.classList.add("hidden")
      }
    }
    this.onKeydown = (event) => {
      if (event.key === "Escape" && this.hasMenuTarget) {
        this.menuTarget.classList.add("hidden")
      }
    }

    document.addEventListener("click", this.onOutsideClick)
    window.addEventListener("keydown", this.onKeydown)
  }

  disconnect() {
    document.removeEventListener("click", this.onOutsideClick)
    window.removeEventListener("keydown", this.onKeydown)
  }

  toggleMenu(event) {
    event.stopPropagation()
    if (this.hasMenuTarget) {
      this.menuTarget.classList.toggle("hidden")
    }
  }

  selectTheme(event) {
    const theme = event.currentTarget.dataset.themeValue
    if (!theme) return
    const currentMode = document.documentElement.dataset.mode || "light"
    this.apply(theme, currentMode)
  }

  setMode(event) {
    const mode = event.currentTarget.dataset.modeValue
    if (!mode) return
    const currentTheme = document.documentElement.dataset.theme || "clay"
    this.apply(currentTheme, mode)
  }

  toggleMode() {
    const currentTheme = document.documentElement.dataset.theme || "clay"
    const currentMode = document.documentElement.dataset.mode || "light"
    const nextMode = currentMode === "dark" ? "light" : "dark"
    this.apply(currentTheme, nextMode)
  }

  apply(theme, mode) {
    document.documentElement.dataset.theme = theme
    document.documentElement.dataset.mode = mode
    localStorage.setItem(this.themeKey, theme)
    localStorage.setItem(this.modeKey, mode)

    const labels = {
      clay: "Claymorphism",
      glass: "Glassmorphism",
      paper: "Paperism",
      retro: "Retro",
      neumorph: "Neumorphism",
      minimal: "Minimalist"
    }

    if (this.hasActiveThemeBadgeTarget) {
      this.activeThemeBadgeTarget.textContent = labels[theme] || "Claymorphism"
    }

    if (this.hasModeLabelTarget) {
      this.modeLabelTarget.textContent = mode === "dark" ? "Dark" : "Light"
    }

    if (this.hasSunIconTarget && this.hasMoonIconTarget) {
      this.sunIconTarget.classList.toggle("hidden", mode !== "dark")
      this.moonIconTarget.classList.toggle("hidden", mode === "dark")
    }

    this.themeOptionTargets.forEach((btn) => {
      const isSelected = btn.dataset.themeValue === theme
      btn.setAttribute("aria-pressed", isSelected ? "true" : "false")
      btn.classList.toggle("ring-2", isSelected)
      btn.classList.toggle("ring-indigo-500", isSelected && theme === "glass")
      btn.classList.toggle("ring-[#CC342D]", isSelected && theme !== "glass")
      btn.classList.toggle("scale-[1.02]", isSelected)
    })

    this.updateFavicon(theme)
  }

  updateFavicon(theme) {
    const link = document.getElementById("app-favicon")
    if (!link) return

    const palettes = {
      clay: ["#F43F5E", "#CC342D", "#881337"],
      glass: ["#6366F1", "#4F46E5", "#312E81"],
      paper: ["#9F1239", "#7F1D1D", "#292524"],
      retro: ["#FB923C", "#EA580C", "#0F172A"],
      neumorph: ["#14B8A6", "#0D9488", "#115E59"],
      minimal: ["#3F3F46", "#18181B", "#09090B"]
    }
    const [c1, c2, c3] = palettes[theme] || palettes.clay

    const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64"><defs><linearGradient id="g" x1="0" y1="0" x2="1" y2="1"><stop offset="0%" stop-color="${c1}"/><stop offset="55%" stop-color="${c2}"/><stop offset="100%" stop-color="${c3}"/></linearGradient></defs><rect x="2" y="2" width="60" height="60" rx="16" fill="url(#g)"/><line x1="39" y1="39" x2="51" y2="51" stroke="#fff" stroke-width="5" stroke-linecap="round"/><circle cx="28" cy="28" r="16" fill="rgba(255,255,255,0.16)" stroke="#fff" stroke-width="3.5"/><path d="M21 22h14l3 4.5-10 11-10-11z" fill="#fff" fill-opacity="0.95"/><path d="M18 26.5h20M21 22l2.5 4.5L28 37.5l4.5-11L35 22" stroke="${c2}" stroke-width="1.4" fill="none"/></svg>`
    link.href = `data:image/svg+xml,${encodeURIComponent(svg)}`
  }
}
