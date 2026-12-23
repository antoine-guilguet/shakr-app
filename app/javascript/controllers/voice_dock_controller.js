import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"
import { conversation } from "lib/conversation"

// Microphone shown in the recipe book: opens the agent, or keeps the current conversation in view.
export default class extends Controller {
  static targets = ["link", "label", "hint", "end", "error"]
  static values = { recipeId: Number }

  connect() {
    this.render = this.render.bind(this)
    this.followAgent = this.followAgent.bind(this)
    conversation.addEventListener("change", this.render)
    conversation.addEventListener("screen", this.followAgent)
    conversation.enterBook(this.recipeIdValue || null)
    this.render()
  }

  disconnect() {
    conversation.removeEventListener("change", this.render)
    conversation.removeEventListener("screen", this.followAgent)
  }

  end() {
    conversation.end()
  }

  // Go back to the agent when it shows something the user asked for since opening this page.
  followAgent({ detail: { name, recipe } }) {
    const alreadyHere = name === "get_recipe" && recipe.id === this.recipeIdValue
    if (conversation.userSpoke && !alreadyHere) Turbo.visit(this.linkTarget.href)
  }

  render() {
    const { live, phase, status, error } = conversation
    this.element.dataset.phase = phase
    this.labelTarget.textContent = live ? status : "Talk to Shakr"
    this.hintTarget.hidden = !live
    this.endTarget.hidden = !live
    this.errorTarget.hidden = !error
    this.errorTarget.textContent = error || ""
  }
}
