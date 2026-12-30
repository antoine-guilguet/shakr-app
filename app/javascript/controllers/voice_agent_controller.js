import { Controller } from "@hotwired/stimulus"
import { conversation } from "lib/conversation"

const SWIPE_PX = 60

// Shows the current conversation, one immersive screen at a time.
export default class extends Controller {
  static targets = ["screen", "actions", "mic", "status", "ingredients", "sheet", "sheetHint"]
  static values = { autostart: Boolean }

  connect() {
    this.render = this.render.bind(this)
    conversation.addEventListener("change", this.render)

    if (this.autostartValue) history.replaceState(history.state, "", location.pathname)
    conversation.enterAgent({ autostart: this.autostartValue })
    this.render()
  }

  // Leaving keeps a live conversation going. Otherwise the next visit starts from the home screen.
  disconnect() {
    conversation.removeEventListener("change", this.render)
    if (!conversation.live) conversation.reset()
  }

  toggle() {
    if (conversation.interruptible) conversation.interrupt()
    else if (conversation.live) conversation.end()
    else conversation.start()
  }

  // --- Quick actions: { label, utterance, run, quiet }. A quiet utterance never starts a session.

  get currentActions() {
    const { screen, recipe, step, note, actions } = conversation.state
    if (actions) return actions

    const done = { label: "Done", run: () => conversation.reset() }

    switch (screen) {
      case "recipe":
        return [
          { label: "Make it", utterance: "Let's make it. Read me the ingredients", quiet: true, run: () => conversation.update({ screen: "ingredients" }) },
          recipe.draft && { label: "Save it", utterance: "Save this recipe" },
          recipe.draft ? { label: "Change it", utterance: "I want to change something" } : { label: "Another one", utterance: "Show me another one" }
        ].filter(Boolean)
      case "ingredients":
        return [
          { label: "Start", utterance: "Read step 1", quiet: true, run: () => conversation.update({ screen: "step", step: 1 }) },
          { label: "Change something", utterance: "I want to change something" }
        ]
      case "step":
        return [
          step < conversation.steps.length
            ? { label: "Next", utterance: `Read step ${step + 1}`, quiet: true, run: () => conversation.update({ step: step + 1 }) }
            : { label: "Finish", utterance: "It's ready", quiet: true, run: () => conversation.update({ screen: "finish" }) },
          { label: "Repeat", utterance: `Repeat step ${step}` },
          { label: "Ingredients", run: () => this.openSheet() }
        ]
      case "note":
        return note?.saved ? [done] : [
          { label: "Save", utterance: "Yes, save the note" },
          { label: "Change", utterance: "I want to change the note" }
        ]
      case "finish":
        return [{ label: "Add a note", utterance: "I want to add a note" }, done]
      default:
        return [
          { label: "Find a classic", utterance: "Find me a classic cocktail" },
          { label: "Invent one", utterance: "Invent a new cocktail for me" },
          { label: "Use my bottles", utterance: "Find a cocktail with the bottles I have" }
        ]
    }
  }

  runAction(event) {
    const action = this.currentActions[event.params.index]
    if (!action) return

    action.run?.()
    if (action.utterance && (conversation.live || !action.quiet)) conversation.say(action.utterance)
  }

  // --- Ingredients sheet: swipe up to open, down to close

  openSheet() {
    if (conversation.state.recipe && !this.sheetTarget.open) this.sheetTarget.showModal()
  }

  closeSheet() {
    this.sheetTarget.close()
  }

  closeSheetOnBackdrop(event) {
    if (event.target === this.sheetTarget) this.closeSheet()
  }

  touchStart(event) {
    this.touchY = event.touches[0].clientY
  }

  touchEnd(event) {
    const distance = event.changedTouches[0].clientY - this.touchY
    if (this.sheetTarget.open) {
      if (distance > SWIPE_PX && this.sheetTarget.scrollTop <= 0) this.closeSheet()
    } else if (distance < -SWIPE_PX && window.innerHeight + window.scrollY >= document.body.scrollHeight - 2) {
      this.openSheet()
    }
  }

  // --- Rendering

  render() {
    const { live, interruptible, phase, status, state, steps } = conversation
    const { screen, recipe, step, note, heard } = state
    this.element.dataset.screen = screen
    this.micTarget.dataset.phase = phase
    this.micTarget.setAttribute("aria-label", interruptible ? "Interrupt Shakr" : live ? "End conversation" : "Talk to Shakr")
    this.statusTarget.textContent = phase === "speaking" ? "Tap to interrupt" : status
    this.screenTargets.forEach((section) => { section.hidden = section.dataset.screen !== screen })

    this.fill({
      heard: heard && `“${heard}”`,
      context: screen !== "home" && screen !== "recipe" ? recipe?.name : "",
      progress: screen === "step" ? `${step} / ${steps.length}` : "",
      name: recipe?.name,
      badge: recipe?.badge,
      description: recipe?.description,
      adjusted: recipe?.adjusted && "Adjusted for this time",
      step: steps[step - 1],
      nextStep: steps[step] && `Next: ${steps[step]}`,
      noteTitle: note?.saved ? "Note saved" : "Save this note?",
      noteBody: note?.body,
      noteRating: note?.rating && `${note.rating}/5`
    })

    this.ingredientsTargets.forEach((list) => {
      list.replaceChildren(...(recipe?.ingredients || []).map((line) => this.build("li", { textContent: line })))
    })
    this.sheetHintTarget.hidden = !recipe || screen === "ingredients"

    this.actionsTarget.replaceChildren(...this.currentActions.map(({ label }, index) => {
      const button = this.build("button", { type: "button", className: "agent-action", textContent: label })
      button.dataset.action = "voice-agent#runAction"
      button.dataset.voiceAgentIndexParam = index
      return button
    }))
  }

  // Fills every [data-field] element, hiding the empty ones.
  fill(values) {
    this.element.querySelectorAll("[data-field]").forEach((element) => {
      const value = values[element.dataset.field] || ""
      element.textContent = value
      element.hidden = !value
    })
  }

  build(tag, properties) {
    return Object.assign(document.createElement(tag), properties)
  }
}
