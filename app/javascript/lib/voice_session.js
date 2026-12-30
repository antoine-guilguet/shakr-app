class VoiceError extends Error {}

// Longer than the slowest tool, which writes a recipe with AI (25 s).
const TOOL_TIMEOUT_MS = 35000

// Owns the WebRTC connection to OpenAI Realtime and the tool-call loop. Knows nothing about the UI.
//
// Handlers: onPhase("connecting" | "listening" | "thinking" | "speaking"), onHeard(text),
// onToolResult(name, result), onEnd(errorMessage | null).
//
// OpenAI stops the agent on any sound that resembles a voice, so the microphone is only open while the
// agent listens: interrupt() is the way to cut it off. We only answer once the transcript shows that
// someone spoke. If noise slipped in just before the microphone closed, the agent picks up where it was.
//
// Each new request or interruption starts a turn. Whatever still arrives for an earlier turn is stale: it
// neither speaks nor holds the microphone closed.
export class VoiceSession {
  constructor({ sessionUrl, csrfToken, onPhase, onHeard, onToolResult, onEnd }) {
    Object.assign(this, { sessionUrl, csrfToken, onPhase, onHeard, onToolResult, onEnd })
    this.closed = false
    this.queue = []
    this.ready = false
    this.turn = 0
    this.requested = false // an answer was asked for, and has not started
    this.refused = false // OpenAI was still busy with another answer: ask again when it ends
    this.responseTurn = null // turn of the answer being generated
    this.speakingTurn = null // turn of the answer being played
    this.lastTurn = null // turn of the latest answer started
    this.usingTools = false
    this.talking = false // the user, or a noise that resembles a voice
    this.heardWords = false
    this.cutOffTurn = null
  }

  async start() {
    this.refresh()
    try {
      await this.connect()
    } catch (error) {
      if (!(error instanceof VoiceError)) console.error("[voice]", error)
      this.end(error instanceof VoiceError ? error.message : "Couldn't connect. Try again.")
    }
  }

  // Sends a message as the user, interrupting the agent if it is talking.
  say(text) {
    this.addMessage(text)
    this.answer()
  }

  answer() {
    this.startTurn()
    this.requestAnswer()
  }

  // Stops the agent and listens again.
  interrupt() {
    this.startTurn()
    this.refresh()
  }

  startTurn() {
    this.silence()
    this.turn += 1
    this.requested = false
    this.refused = false
    this.usingTools = false
    this.heardWords = false
  }

  requestAnswer() {
    this.requested = true
    this.send({ type: "response.create", event_id: this.requestId, response: { metadata: { turn: String(this.turn) } } })
    this.refresh()
  }

  get requestId() {
    return `answer_${this.turn}`
  }

  silence() {
    if (this.responseTurn !== null) this.send({ type: "response.cancel" })
    if (this.speakingTurn !== null) this.send({ type: "output_audio_buffer.clear" })
  }

  get currentPhase() {
    if (!this.ready) return "connecting"
    if (this.speakingTurn === this.turn) return "speaking"
    if (this.talking) return "listening"
    return this.requested || this.usingTools || this.responseTurn === this.turn ? "thinking" : "listening"
  }

  refresh() {
    if (this.closed || this.phase === this.currentPhase) return
    this.phase = this.currentPhase
    this.updateMicrophone()
    this.onPhase(this.phase)
  }

  updateMicrophone() {
    this.stream?.getAudioTracks().forEach((track) => { track.enabled = this.phase === "listening" })
  }

  // Adds context to the conversation without asking for an answer.
  addMessage(text) {
    this.send({
      type: "conversation.item.create",
      item: { type: "message", role: "user", content: [{ type: "input_text", text }] }
    })
  }

  end(errorMessage = null) {
    if (this.closed) return
    this.closed = true
    this.channel?.close()
    this.stream?.getTracks().forEach((track) => track.stop())
    this.peer?.close()
    if (this.audio) this.audio.srcObject = null
    this.onEnd(errorMessage)
  }

  async connect() {
    const stream = await this.openMicrophone()
    if (this.closed) return stream.getTracks().forEach((track) => track.stop())
    this.stream = stream
    this.updateMicrophone()

    const { ephemeral_key: key, realtime_calls_url: url } = await this.createSession()
    if (this.closed) return

    this.audio = new Audio()
    this.audio.autoplay = true
    this.peer = new RTCPeerConnection()
    this.peer.ontrack = (event) => { this.audio.srcObject = event.streams[0] }
    this.peer.onconnectionstatechange = () => {
      if (this.peer.connectionState === "failed") this.end("Connection lost. Tap to start again.")
    }
    stream.getTracks().forEach((track) => this.peer.addTrack(track, stream))

    this.channel = this.peer.createDataChannel("oai-events")
    this.channel.addEventListener("open", () => this.flush())
    this.channel.addEventListener("close", () => this.end("The conversation ended. Tap to start again."))
    this.channel.addEventListener("message", (event) => this.handleEvent(JSON.parse(event.data)))

    const offer = await this.peer.createOffer()
    await this.peer.setLocalDescription(offer)
    const response = await fetch(url, {
      method: "POST",
      body: offer.sdp,
      headers: { Authorization: `Bearer ${key}`, "Content-Type": "application/sdp" }
    })
    if (this.closed) return
    if (!response.ok) throw new VoiceError(await this.refusalMessage(response))

    const sdp = await response.text()
    if (!this.closed) await this.peer.setRemoteDescription({ type: "answer", sdp })
  }

  async refusalMessage(response) {
    const { error } = await response.json().catch(() => ({}))
    console.error("[voice] connection refused", response.status, error)

    if (error?.type === "insufficient_quota") return "Shakr is out of OpenAI credit, so voice is unavailable for now."
    if (response.status === 429) return "Too many conversations at once. Wait a minute, then try again."
    return "The voice service refused the connection. Try again."
  }

  async openMicrophone() {
    if (!navigator.mediaDevices) throw new VoiceError("This browser can't use the microphone.")
    try {
      return await navigator.mediaDevices.getUserMedia({ audio: true })
    } catch (error) {
      throw new VoiceError(
        error.name === "NotFoundError"
          ? "No microphone found. Plug one in and try again."
          : "Shakr can't hear you. Allow the microphone in your browser settings, then try again."
      )
    }
  }

  async createSession() {
    const response = await this.post(this.sessionUrl)
    const data = await response.json().catch(() => ({}))
    if (!response.ok || !data.ephemeral_key) throw new VoiceError(data.error || "Couldn't start the voice session. Try again.")
    return data
  }

  post(url, body, options = {}) {
    return fetch(url, {
      ...options,
      method: "POST",
      credentials: "same-origin",
      headers: { Accept: "application/json", "Content-Type": "application/json", "X-CSRF-Token": this.csrfToken },
      body: JSON.stringify(body || {})
    })
  }

  // Messages sent before the channel opens are kept and delivered in order.
  send(payload) {
    if (this.closed) return
    if (this.channel?.readyState === "open") this.channel.send(JSON.stringify(payload))
    else this.queue.push(payload)
  }

  flush() {
    this.ready = true
    this.refresh()
    this.queue.splice(0).forEach((payload) => this.send(payload))
  }

  handleEvent(event) {
    if (this.closed) return

    switch (event.type) {
      case "input_audio_buffer.speech_started":
        this.talking = true
        if ([this.responseTurn, this.speakingTurn].includes(this.turn)) this.cutOffTurn = this.turn
        break
      case "input_audio_buffer.speech_stopped":
        this.talking = false
        break
      case "response.created":
        this.responseTurn = this.lastTurn = this.turnOf(event.response)
        if (this.responseTurn === this.turn) this.requested = false
        else this.silence()
        break
      case "output_audio_buffer.started":
        this.speakingTurn = this.lastTurn
        if (this.speakingTurn !== this.turn) this.silence()
        break
      case "output_audio_buffer.stopped":
      case "output_audio_buffer.cleared":
        this.speakingTurn = null
        break
      case "conversation.item.input_audio_transcription.completed":
        this.hear(event)
        break
      case "conversation.item.input_audio_transcription.failed":
        // The agent hears the audio itself, so it can answer without the transcript.
        console.warn("[voice] transcription failed", event.error)
        this.heardWords = true
        this.onHeard("")
        this.answerOnceQuiet()
        break
      case "response.done":
        this.responseTurn = null
        this.finishResponse(event.response)
        if (this.refused) {
          this.refused = false
          this.requestAnswer()
        }
        break
      case "error":
        console.warn("[voice]", event.error)
        if (event.error?.event_id === this.requestId) this.requestRefused(event.error)
    }
    this.refresh()
  }

  turnOf(response) {
    return Number(response?.metadata?.turn)
  }

  requestRefused({ code }) {
    if (code === "conversation_already_has_active_response") this.refused = true
    else this.requested = false
  }

  hear({ item_id, transcript }) {
    const text = transcript?.trim() || ""

    if (/[\p{L}\p{N}]/u.test(text)) {
      this.heardWords = true
      this.onHeard(text)
    } else {
      this.send({ type: "conversation.item.delete", item_id })
    }
    this.answerOnceQuiet()
  }

  // The user may have paused mid-sentence: the transcript of what they are saying now will come back here.
  answerOnceQuiet() {
    if (this.talking) return

    if (this.heardWords) this.answer()
    else if (this.cutOffTurn === this.turn) {
      this.say("(From the app) Background noise cut you off. Continue exactly where you stopped, without mentioning it.")
    }
  }

  async finishResponse(response) {
    const turn = this.turnOf(response)
    const output = response?.output || []
    const calls = output.filter((item) => item.type === "function_call" && item.status !== "incomplete")
    if (response?.status === "failed") console.warn("[voice] response failed", response.status_details)

    // A screen update that came with speech needs no follow-up, or the agent would talk twice.
    const spoke = output.some((item) => item.type === "message")
    const needsAnswer = calls.some((call) => call.name !== "ui_state_update" || !spoke)

    if (needsAnswer && turn === this.turn) this.usingTools = true
    await Promise.all(calls.map((call) => this.runTool(call)))
    if (!needsAnswer || turn !== this.turn) return

    this.usingTools = false
    this.requestAnswer()
  }

  async runTool({ name, call_id, arguments: json }) {
    let result
    try {
      const response = await this.post(`/agent/tools/${encodeURIComponent(name)}`, JSON.parse(json || "{}"), {
        signal: AbortSignal.timeout(TOOL_TIMEOUT_MS)
      })
      result = await response.json()
    } catch {
      result = { error: "Tool request failed." }
    }
    if (this.closed) return

    this.onToolResult(name, result)
    this.send({
      type: "conversation.item.create",
      item: { type: "function_call_output", call_id, output: JSON.stringify(result) }
    })
  }
}
