import { Controller } from "@hotwired/stimulus"

// Fetches gem metadata from RubyGems.org via Rails admin endpoint & auto-fills form inputs
export default class extends Controller {
  static targets = [
    "name",
    "latestVersion",
    "downloadsCount",
    "officialDocsUrl",
    "githubUrl",
    "rubygemsUrl",
    "lastReleaseAt",
    "installCommand",
    "tagline",
    "status"
  ]
  static values = { url: String }

  async fetchInfo(event) {
    event.preventDefault()
    const gemName = this.nameTarget.value.trim()
    if (!gemName) {
      this.setStatus("Enter a gem name first (e.g., bullet).", "error")
      this.nameTarget.focus()
      return
    }

    this.setStatus(`Fetching ${gemName} from RubyGems.org...`, "loading")

    try {
      const token = document.querySelector("meta[name='csrf-token']")?.content
      const body = new URLSearchParams({ name: gemName })

      const response = await fetch(this.urlValue, {
        method: "POST",
        headers: {
          "Accept": "text/vnd.turbo-stream.html, application/json",
          "Content-Type": "application/x-www-form-urlencoded",
          "X-CSRF-Token": token
        },
        body
      })

      const contentType = response.headers.get("content-type") || ""
      if (contentType.includes("text/vnd.turbo-stream.html")) {
        const streamHtml = await response.text()
        if (window.Turbo) {
          window.Turbo.renderStreamMessage(streamHtml)
        }
      }

      // Also fetch JSON to populate fields cleanly
      const jsonResponse = await fetch(this.urlValue, {
        method: "POST",
        headers: {
          "Accept": "application/json",
          "Content-Type": "application/x-www-form-urlencoded",
          "X-CSRF-Token": token
        },
        body
      })

      const data = await jsonResponse.json()
      if (!jsonResponse.ok) {
        this.setStatus(data.error || "Could not fetch gem info.", "error")
        return
      }

      if (data.latest_version && this.hasLatestVersionTarget) {
        this.latestVersionTarget.value = data.latest_version
      }
      if (data.downloads_count && this.hasDownloadsCountTarget) {
        this.downloadsCountTarget.value = data.downloads_count
      }
      if (data.official_docs_url && this.hasOfficialDocsUrlTarget) {
        this.officialDocsUrlTarget.value = data.official_docs_url
      }
      if (data.github_url && this.hasGithubUrlTarget) {
        this.githubUrlTarget.value = data.github_url
      }
      if (data.rubygems_url && this.hasRubygemsUrlTarget) {
        this.rubygemsUrlTarget.value = data.rubygems_url
      }
      if (data.last_release_at && this.hasLastReleaseAtTarget) {
        this.lastReleaseAtTarget.value = data.last_release_at.slice(0, 16)
      }
      if (this.hasInstallCommandTarget && !this.installCommandTarget.value.trim()) {
        this.installCommandTarget.value = `bundle add ${gemName}`
      }
      if (data.summary && this.hasTaglineTarget && !this.taglineTarget.value.trim()) {
        this.taglineTarget.value = data.summary.slice(0, 200)
      }

      this.setStatus(`Populated metadata for ${gemName} (v${data.latest_version}).`, "success")
    } catch {
      this.setStatus("Network error contacting server.", "error")
    }
  }

  setStatus(message, kind) {
    if (!this.hasStatusTarget) return
    const colors = {
      loading: "text-slate-600",
      success: "text-emerald-700",
      error: "text-rose-600"
    }
    this.statusTarget.className = `text-xs font-medium mt-1.5 ${colors[kind] || "text-slate-600"}`
    this.statusTarget.textContent = message
  }
}
