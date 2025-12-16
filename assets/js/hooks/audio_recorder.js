const AudioRecorder = {
  mounted() {
    this.audioSocket = null
    this.mediaRecorder = null
    this.stream = null
    this.sessionId = this.el.dataset.sessionId

    // Check browser compatibility
    if (!this.isCodecSupported()) {
      this.pushEvent("unsupported_browser", {
        browser: this.detectBrowser(),
        message: "Please use Chrome, Firefox, or Edge for audio recording"
      })
      return
    }

    // Connect WebSocket on mount
    this.connectSocket()

    // Handle events from LiveView
    this.handleEvent("start_recording", () => this.startRecording())
    this.handleEvent("stop_recording", () => this.stopRecording())
  },

  destroyed() {
    this.cleanup()
  },

  async connectSocket() {
    const protocol = window.location.protocol === "https:" ? "wss:" : "ws:"
    // This is authenticated via the AshAuthentication session
    const url = `${protocol}//${window.location.host}/ws/recording/${this.sessionId}`

    this.audioSocket = new WebSocket(url)
    this.audioSocket.binaryType = "arraybuffer"

    this.audioSocket.onmessage = (event) => {
      const message = JSON.parse(event.data)
      this.handleSocketMessage(message)
    }

    this.audioSocket.onclose = (event) => {
      this.pushEvent("audio_socket_disconnected", {
        code: event.code,
        reason: event.reason
      })
    }
  },

  handleSocketMessage(message) {
    switch (message.type) {
      case "ready":
        this.pushEvent("audio_socket_connected", { session_id: message.session_id })
        break
      case "started":
        this.pushEvent("audio_recording_started", { session_id: message.session_id })
        break
      case "stopped":
        this.pushEvent("audio_recording_stopped", {
          total_bytes: message.total_bytes,
          session_id: message.session_id
        })
        break
      case "error":
        this.pushEvent("audio_error", { error: message.message })
        break
    }
  },

  async startRecording() {
    this.stream = await navigator.mediaDevices.getUserMedia({
      audio: { channelCount: 1, sampleRate: 24000, echoCancellation: true, noiseSuppression: true }
    })

    const mimeType = "audio/ogg; codecs=opus"
    this.mediaRecorder = new MediaRecorder(this.stream, { mimeType })

    this.mediaRecorder.ondataavailable = (event) => {
      if (event.data.size > 0 && this.audioSocket.readyState === WebSocket.OPEN) {
        event.data.arrayBuffer().then((buffer) => this.audioSocket.send(buffer))
      }
    }

    this.audioSocket.send(JSON.stringify({
      type: "start",
      codec: "opus",
      container: "ogg",
      mime_type: mimeType,
      sample_rate: 24000,
      channels: 1
    }))
    this.mediaRecorder.start(100) // 100ms chunks
  },

  stopRecording() {
    if (this.mediaRecorder?.state !== "inactive") {
      this.mediaRecorder.stop()
    }
    if (this.stream) {
      this.stream.getTracks().forEach(track => track.stop())
      this.stream = null
    }
    if (this.audioSocket?.readyState === WebSocket.OPEN) {
      this.audioSocket.send(JSON.stringify({ type: "stop" }))
    }
  },

  cleanup() {
    this.stopRecording()
    if (this.audioSocket) {
      this.audioSocket.close()
      this.audioSocket = null
    }
  },

  isCodecSupported() {
    return MediaRecorder.isTypeSupported("audio/ogg; codecs=opus")
  },

  detectBrowser() {
    const userAgent = navigator.userAgent
    if (userAgent.includes("Chrome")) return "Chrome"
    if (userAgent.includes("Firefox")) return "Firefox"
    if (userAgent.includes("Safari")) return "Safari"
    if (userAgent.includes("Edge")) return "Edge"
    return "Unknown"
  }
}

export default AudioRecorder
