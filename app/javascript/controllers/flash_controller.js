import { Controller } from "@hotwired/stimulus"

const VISIBLE_MS = 3000
const FADE_MS = 350 // matches the .flash transition

// Slides a flash message in, then removes it after a few seconds.
export default class extends Controller {
  connect() {
    this.frame = requestAnimationFrame(() => this.element.classList.add("flash--visible"))
    this.hideTimer = setTimeout(() => this.hide(), VISIBLE_MS)
  }

  disconnect() {
    cancelAnimationFrame(this.frame)
    clearTimeout(this.hideTimer)
    clearTimeout(this.removeTimer)
  }

  hide() {
    this.element.classList.remove("flash--visible")
    this.removeTimer = setTimeout(() => this.element.remove(), FADE_MS)
  }
}
