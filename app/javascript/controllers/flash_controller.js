import { Controller } from "@hotwired/stimulus"

// Runs on every Turbo visit, unlike a DOMContentLoaded listener.
export default class extends Controller {
  static values = { duration: { type: Number, default: 4000 } }

  connect() {
    this.enterFrame = requestAnimationFrame(() => {
      this.element.getBoundingClientRect() // flush styles so the entrance animates
      this.element.classList.add("flash--visible")
    })
    this.hideTimeout = setTimeout(() => this.dismiss(), this.durationValue)
  }

  disconnect() {
    cancelAnimationFrame(this.enterFrame)
    clearTimeout(this.hideTimeout)
    clearTimeout(this.removeTimeout)
  }

  dismiss() {
    clearTimeout(this.hideTimeout)
    this.element.classList.remove("flash--visible")
    this.removeTimeout = setTimeout(() => this.element.remove(), 400)
  }
}
