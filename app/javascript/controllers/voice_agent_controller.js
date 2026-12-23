import { Controller } from "@hotwired/stimulus"
import { VoiceSession } from "lib/voice_session"

const STATUS = {
  idle: "Tap and talk",
  connecting: "Connecting…",
  listening: "Listening…",
  thinking: "Thinking…",
  speaking: "Speaking…"
}
const NEEDS_RECIPE = ["recipe", "ingredients", "step"]
const SWIPE_PX = 60

// Shows one immersive screen at a time and keeps it in sync with the voice session.
export default class extends Controller {
  static targets = ["screen", "actions", "mic", "status", "ingredients", "sheet", "sheetHint"]
  static values = { sessionUrl: String, autostart: Boolean }

  connect() {
    this.reset()
    if (this.autostartValue) {
      history.replaceState(history.state, "", location.pathname)
      this.startSession()
    }
  }

  disconnect() {
    this.session?.end()
  }

  reset() {
    this.state = { screen: "home", recipe: null, step: 1, note: null, heard: "", actions: null }
    this.setPhase("idle")
    this.render()
  }

  // --- Session

  toggle() {
    if (this.session) this.session.end()
    else this.startSession()
  }

  startSession(utterance) {
    const session = new VoiceSession({
      sessionUrl: this.sessionUrlValue,
      csrfToken: document.querySelector('meta[name="csrf-token"]')?.content,
      onPhase: (phase) => this.setPhase(phase),
      onHeard: (heard) => this.update({ heard }),
      onToolResult: (name, result) => this.applyToolResult(name, result),
      onEnd: (error) => {
        this.session = null
        this.setPhase(error ? "error" : "idle", error)
      }
    })
    this.session = session
    session.start()

    if (this.state.recipe) session.addMessage(this.screenContext())
    if (utterance) session.say(utterance)
  }

  // A new session knows nothing about what is already on screen.
  screenContext() {
    const { recipe, screen, step } = this.state
    return `(From the app, no need to answer) The screen already shows this recipe: ${JSON.stringify(recipe)}. ` +
      `Current screen: ${screen}${screen === "step" ? `, step ${step}` : ""}. Continue from there.`
  }

  say(utterance) {
    this.update({ heard: "" })
    if (this.session) this.session.say(utterance)
    else this.startSession(utterance)
  }

  setPhase(phase, message) {
    this.micTarget.dataset.phase = phase
    this.micTarget.setAttribute("aria-label", this.session ? "End conversation" : "Talk to Shakr")
    this.statusTarget.textContent = message || STATUS[phase]
  }

  // --- State

  update(changes) {
    this.state = { ...this.state, ...changes }
    this.render()
  }

  applyToolResult(name, result) {
    const recipe = result?.recipe

    if (["recipes_search", "get_recipe"].includes(name) && result.found) {
      this.showRecipe({ ...recipe, badge: recipe.is_public ? "Public" : "Yours" })
    } else if (name === "update_recipe" && result.ok) {
      this.showRecipe({ ...recipe, badge: result.forked ? "Your copy" : "Updated" })
    } else if (name === "create_ai_recipe" && result.ok) {
      const ingredients = recipe.ingredients.map((item) => `${item.quantity} ${item.unit} ${item.name}`)
      this.showRecipe({ ...recipe, ingredients, steps_preview: recipe.steps, badge: "Draft", draft: true })
    } else if (name === "save_recipe" && result.ok) {
      this.update({ recipe: { ...this.state.recipe, ...recipe, badge: "Saved", draft: false }, actions: null })
    } else if (name === "add_recipe_note" && result.ok) {
      this.update({ screen: "note", note: { ...result.note, saved: true }, actions: null })
    } else if (name === "ui_state_update" && result.ok) {
      this.applyScreen(result)
    }
  }

  showRecipe(recipe) {
    this.update({ screen: "recipe", recipe, step: 1, note: null, actions: null })
  }

  applyScreen({ screen, step_number, note, ingredients, actions }) {
    if (NEEDS_RECIPE.includes(screen) && !this.state.recipe?.steps_preview) return

    const changes = { screen, actions: actions?.length ? actions : null }
    if (screen === "home") changes.recipe = null
    if (step_number) changes.step = Math.min(step_number, this.steps.length || 1)
    if (note) changes.note = note
    if (ingredients && this.state.recipe) changes.recipe = { ...this.state.recipe, ingredients, adjusted: true }
    this.update(changes)
  }

  get steps() {
    return this.state.recipe?.steps_preview || []
  }

  // --- Quick actions: { label, utterance, run, quiet }. A quiet utterance never starts a session.

  get currentActions() {
    const { screen, recipe, step, note, actions } = this.state
    if (actions) return actions

    const done = { label: "Done", run: () => this.finish() }

    switch (screen) {
      case "recipe":
        return [
          { label: "Make it", utterance: "Let's make it. Read me the ingredients", quiet: true, run: () => this.update({ screen: "ingredients" }) },
          recipe.draft && { label: "Save it", utterance: "Save this recipe" },
          recipe.draft ? { label: "Change it", utterance: "I want to change something" } : { label: "Another one", utterance: "Show me another one" }
        ].filter(Boolean)
      case "ingredients":
        return [
          { label: "Start", utterance: "Read step 1", quiet: true, run: () => this.update({ screen: "step", step: 1 }) },
          { label: "Change something", utterance: "I want to change something" }
        ]
      case "step":
        return [
          step < this.steps.length
            ? { label: "Next", utterance: `Read step ${step + 1}`, quiet: true, run: () => this.update({ step: step + 1 }) }
            : { label: "Finish", utterance: "It's ready", quiet: true, run: () => this.update({ screen: "finish" }) },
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
    if (action.utterance && (this.session || !action.quiet)) this.say(action.utterance)
  }

  finish() {
    this.session?.end()
    this.reset()
  }

  // --- Ingredients sheet: swipe up to open, down to close

  openSheet() {
    if (this.state.recipe && !this.sheetTarget.open) this.sheetTarget.showModal()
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
    const { screen, recipe, step, note, heard } = this.state
    this.element.dataset.screen = screen
    this.screenTargets.forEach((section) => { section.hidden = section.dataset.screen !== screen })

    this.fill({
      heard: heard && `“${heard}”`,
      context: screen !== "home" && screen !== "recipe" ? recipe?.name : "",
      progress: screen === "step" ? `${step} / ${this.steps.length}` : "",
      name: recipe?.name,
      badge: recipe?.badge,
      description: recipe?.description,
      adjusted: recipe?.adjusted && "Adjusted for this time",
      step: this.steps[step - 1],
      nextStep: this.steps[step] && `Next: ${this.steps[step]}`,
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
