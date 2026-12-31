import { VoiceSession } from "lib/voice_session"

const STATUS = {
  idle: "Tap and talk",
  connecting: "Connecting…",
  listening: "Listening…",
  thinking: "Thinking…",
  speaking: "Speaking…"
}
const REMOVE_ACTIONS = [
  { label: "Retirer", utterance: "Yes, remove this recipe permanently" },
  { label: "Garder", utterance: "No, keep this recipe", run: () => conversation.update({ actions: null }) }
]
const NEEDS_RECIPE = ["recipe", "ingredients", "step"]
const SURFACES = '[data-controller~="voice-agent"], [data-controller~="voice-dock"]'

const initialState = () => ({ screen: "home", recipe: null, step: 1, note: null, heard: "", actions: null })

// The current conversation: voice session and what the agent shows. It lives outside the page, so it
// survives Turbo navigation. Controllers only display it.
//
// Events: "change" (state or phase), "screen" (the agent picked a screen, detail: { name, recipe }).
class Conversation extends EventTarget {
  session = null
  state = initialState()
  phase = "idle"
  error = null
  viewing = null
  userSpoke = false

  get live() {
    return Boolean(this.session)
  }

  get status() {
    return this.error || STATUS[this.phase]
  }

  get steps() {
    return this.state.recipe?.steps_preview || []
  }

  // --- Session

  start(utterance) {
    const session = new VoiceSession({
      sessionUrl: "/realtime_sessions",
      csrfToken: document.querySelector('meta[name="csrf-token"]')?.content,
      onPhase: (phase) => this.setPhase(phase),
      onHeard: (heard) => {
        this.userSpoke = true
        this.update({ heard })
      },
      onToolResult: (name, result) => this.applyToolResult(name, result),
      onEnd: (error) => {
        this.session = null
        this.setPhase(error ? "error" : "idle", error)
      }
    })
    this.session = session
    session.start()

    if (this.viewing && this.viewing !== this.state.recipe?.id) {
      this.update(initialState())
      session.say(`Show me the recipe with id ${this.viewing}`)
    } else if (this.state.recipe) {
      session.addMessage(this.screenContext())
    }
    if (utterance) session.say(utterance)
  }

  say(utterance) {
    this.update({ heard: "" })
    if (this.session) this.session.say(utterance)
    else this.start(utterance)
  }

  // The microphone is closed while the agent answers, so talking over it takes a tap.
  get interruptible() {
    return this.live && ["thinking", "speaking"].includes(this.phase)
  }

  interrupt() {
    this.session?.interrupt()
  }

  end() {
    this.session?.end()
  }

  reset() {
    this.end()
    this.state = initialState()
    this.viewing = null
    this.setPhase("idle")
  }

  // --- Pages

  // Called by recipe book pages, with the id of the recipe they show, if any.
  enterBook(recipeId) {
    this.userSpoke = false
    if (recipeId && recipeId !== this.viewing) {
      this.session?.addMessage(
        `(From the app, no need to answer) I opened recipe id ${recipeId} in the recipe book. ` +
        "If I talk about this recipe, call get_recipe with that id first."
      )
    }
    this.viewing = recipeId
  }

  // The user removed this recipe with the button, not by voice.
  forget(recipeId) {
    if (this.state.recipe?.id === recipeId) this.update(initialState())
    this.session?.addMessage(`(From the app, no need to answer) I removed recipe id ${recipeId}. It no longer exists.`)
  }

  enterAgent({ autostart }) {
    if (!this.live && autostart) this.start()
    else if (this.viewing && this.state.recipe) this.session?.addMessage(this.screenContext())
    this.viewing = null
  }

  screenContext() {
    const { recipe, screen, step } = this.state
    return `(From the app, no need to answer) The screen already shows this recipe: ${JSON.stringify(recipe)}. ` +
      `Current screen: ${screen}${screen === "step" ? `, step ${step}` : ""}. Continue from there.`
  }

  // --- State

  setPhase(phase, error = null) {
    this.phase = phase
    this.error = error
    this.changed()
  }

  update(changes) {
    this.state = { ...this.state, ...changes }
    this.changed()
  }

  changed() {
    this.dispatchEvent(new Event("change"))
  }

  applyToolResult(name, result) {
    const changes = this.changesFor(name, result)
    if (!changes) return

    this.update({ actions: null, ...changes })
    this.dispatchEvent(new CustomEvent("screen", { detail: { name, recipe: this.state.recipe } }))
  }

  changesFor(name, result) {
    const recipe = result?.recipe

    if (["recipes_search", "get_recipe"].includes(name) && result.found) {
      return this.showing({ ...recipe, badge: recipe.is_public ? "Public" : "Yours" })
    } else if (name === "update_recipe" && result.ok) {
      return this.showing({ ...recipe, badge: result.forked ? "Your copy" : "Updated" })
    } else if (name === "create_ai_recipe" && result.ok) {
      const ingredients = recipe.ingredients.map((item) => `${item.quantity} ${item.unit} ${item.name}`)
      return this.showing({ ...recipe, ingredients, steps_preview: recipe.steps, badge: "Draft", draft: true })
    } else if (name === "save_recipe" && result.ok) {
      return { recipe: { ...this.state.recipe, ...recipe, badge: "Saved", draft: false } }
    } else if (name === "remove_recipe" && result.needs_confirmation) {
      return { ...this.showing({ ...recipe, badge: recipe.is_public ? "Public" : "Yours" }), actions: REMOVE_ACTIONS }
    } else if (name === "remove_recipe" && result.ok) {
      return { screen: "home", recipe: null, step: 1, note: null }
    } else if (name === "add_recipe_note" && result.ok) {
      return { screen: "note", note: { ...result.note, saved: true } }
    } else if (name === "ui_state_update" && result.ok) {
      return this.changesForScreen(result)
    }
  }

  showing(recipe) {
    return { screen: "recipe", recipe, step: 1, note: null }
  }

  changesForScreen({ screen, step_number, note, ingredients, actions }) {
    if (NEEDS_RECIPE.includes(screen) && !this.state.recipe?.steps_preview) return

    const changes = { screen, actions: actions?.length ? actions : null }
    if (screen === "home") changes.recipe = null
    if (step_number) changes.step = Math.min(step_number, this.steps.length || 1)
    if (note) changes.note = note
    if (ingredients && this.state.recipe) changes.recipe = { ...this.state.recipe, ingredients, adjusted: true }
    return changes
  }
}

export const conversation = new Conversation()

document.addEventListener("turbo:submit-end", ({ target, detail }) => {
  const recipeId = Number(target.dataset.removesRecipe)
  if (recipeId && detail.success) conversation.forget(recipeId)
})

// Never keep listening on a page that doesn't show the microphone (sign-out, forms, account).
document.addEventListener("turbo:load", () => {
  if (!document.querySelector(SURFACES)) conversation.reset()
})
