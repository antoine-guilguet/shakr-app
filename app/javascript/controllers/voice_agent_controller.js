import { Controller } from "@hotwired/stimulus"
import { conversation } from "lib/conversation"

const SWIPE_PX = 60
// "45 ml Gin" → "45 ml", "Gin". Lines without a leading quantity are shown whole.
const INGREDIENT = /^([\d.,/½¼¾⅓⅔–-]+(?:\s*(?:ml|cl|oz|dash(?:es)?|pieces?|tsp)(?=\s))?)\s+(.+)$/i

// Shows the current conversation, one immersive screen at a time.
export default class extends Controller {
  static targets = ["screen", "actions", "mic", "status", "stage", "ingredients", "steps", "sheet", "sheetHint"]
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
    if (!this.sheetHintTarget.hidden && !this.sheetTarget.open) this.sheetTarget.showModal()
  }

  closeSheet() {
    this.sheetTarget.close()
  }

  closeSheetOnBackdrop(event) {
    if (event.target === this.sheetTarget) this.closeSheet()
  }

  touchStart(event) {
    this.touchY = event.touches[0].clientY
    // Swiping up through a long list scrolls it.
    const stage = this.stageTarget
    this.scrollingStage = stage.contains(event.target) && stage.scrollHeight > stage.clientHeight
  }

  touchEnd(event) {
    const distance = event.changedTouches[0].clientY - this.touchY
    if (this.sheetTarget.open) {
      if (distance > SWIPE_PX && this.sheetTarget.scrollTop <= 0) this.closeSheet()
    } else if (!this.scrollingStage && distance < -SWIPE_PX && window.innerHeight + window.scrollY >= document.body.scrollHeight - 2) {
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
      noteTitle: note?.saved ? "Note saved" : "Save this note?",
      noteBody: note?.body,
      noteRating: note?.rating && `${note.rating}/5`
    })

    this.ingredientsTargets.forEach((list) => {
      list.replaceChildren(...(recipe?.ingredients || []).map((line) => this.buildIngredient(line)))
    })
    this.stepsTarget.replaceChildren(...steps.map((text, index) => {
      const item = this.build("li", { className: "agent-step", textContent: text })
      if (index === step - 1) item.setAttribute("aria-current", "step")
      return item
    }))
    this.sheetHintTarget.hidden = !recipe || ["recipe", "ingredients"].includes(screen)

    this.actionsTarget.replaceChildren(...this.currentActions.map(({ label }, index) => {
      const button = this.build("button", { type: "button", className: "agent-action", textContent: label })
      button.dataset.action = "voice-agent#runAction"
      button.dataset.voiceAgentIndexParam = index
      return button
    }))

    this.scrollToCurrent()
  }

  // Only when the screen, the recipe or the step changes, so the user can look around in between.
  scrollToCurrent() {
    const { screen, recipe, step } = conversation.state
    const position = [screen, recipe?.id ?? recipe?.name, screen === "step" && step].join("/")
    if (position === this.position) return

    const sameList = this.position?.startsWith("step/") && screen === "step"
    this.position = position
    const smooth = sameList && !matchMedia("(prefers-reduced-motion: reduce)").matches
    const current = screen === "step" && this.stepsTarget.querySelector("[aria-current]")
    if (current) current.scrollIntoView({ block: "center", behavior: smooth ? "smooth" : "instant" })
    else this.stageTarget.scrollTop = 0
  }

  buildIngredient(line) {
    const [, quantity = "", name = line] = line.match(INGREDIENT) || []
    const item = this.build("li", { className: "agent-ingredient" })
    item.append(
      this.build("span", { className: "agent-ingredient-quantity", textContent: quantity }), " ",
      this.build("span", { textContent: name })
    )
    return item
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
