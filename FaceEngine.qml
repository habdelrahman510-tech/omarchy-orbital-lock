import QtQuick
import Quickshell
import Quickshell.Io
import "FaceWire.js" as FaceWire

// The face engine lives inside Orbital Lock. It speaks to Omafaze's local
// broker directly over /run/omafaze.sock, so there is no Omafaze plugin, no
// PAM shim, no CLI and nothing for `omafaze doctor` to re-configure. The broker
// still owns the gallery, audit and lockout; this client only asks it for a
// verdict on the "omafaze-lock" lane.
Item {
  id: engine

  property string userName: ""
  property string socketPath: "/run/omafaze.sock"
  property string lane: "omafaze-lock"

  // True while one request is in flight. The broker serves one request per
  // connection, so the lock never stacks scans.
  property bool busy: false
  property bool available: false

  property string request: ""
  property string requestKind: ""

  signal statusLine(string token)
  signal verdict(string word)
  signal probed(bool available)

  function probe() {
    if (busy || userName.length === 0) return
    begin("meta", FaceWire.metaRequest(userName))
  }

  function scan() {
    if (!available) {
      verdict("no-template")
      return
    }
    if (busy) return
    begin("scan", FaceWire.verifyRequest(userName, lane))
  }

  // Clear Omafaze's own face lockout after a password unlock. The broker only
  // accepts RESET from the uid that owns the active session.
  function reset() {
    if (busy || userName.length === 0) return
    begin("reset", FaceWire.resetRequest())
  }

  function abort() {
    if (!busy) return
    complete(requestKind, "cancelled")
  }

  // Stop a running scan without killing a lockout reset that is still in
  // flight, so a password unlock still clears the face lockout.
  function abortScan() {
    if (!busy || requestKind !== "scan") return
    complete(requestKind, "cancelled")
  }

  function begin(kind, line) {
    closeGrace.stop()
    requestKind = kind
    request = line
    busy = true
    watchdog.restart()
    socket.connected = true
  }

  function complete(kind, word) {
    requestKind = ""
    request = ""
    busy = false
    watchdog.stop()
    if (socket.connected) socket.connected = false

    if (kind === "meta") {
      if (word !== "meta-ok") {
        available = false
        probed(false)
      }
    } else if (kind === "scan") {
      verdict(word)
    }
  }

  function handleLine(raw) {
    var reply = FaceWire.parse(raw)
    if (!reply) return

    if (reply.kind === "status") {
      statusLine(reply.token)
    } else if (reply.kind === "result") {
      complete(requestKind, reply.word)
    } else if (reply.kind === "meta") {
      available = reply.appearances > 0
      complete("meta", "meta-ok")
      probed(available)
    } else if (reply.kind === "error") {
      complete(requestKind, "unavailable")
    }
  }

  Socket {
    id: socket
    path: engine.socketPath

    onConnectionStateChanged: {
      if (socket.connected) {
        socket.write(engine.request)
        socket.flush()
      } else if (engine.busy) {
        // The broker closes after a verdict. Give buffered lines a moment to
        // parse before treating the close as a dead scanner; a real verdict
        // clears `busy` first and makes this a no-op.
        closeGrace.restart()
      }
    }

    onError: function(error) {
      engine.complete(engine.requestKind, "unavailable")
    }

    parser: SplitParser {
      onRead: function(line) { engine.handleLine(line) }
    }
  }

  // The broker enforces its own lane timeout; this only catches a wedged
  // connection so the lock can never look like it is scanning forever.
  Timer {
    id: watchdog
    interval: 15000
    repeat: false
    onTriggered: if (engine.busy) engine.complete(engine.requestKind, "timeout")
  }

  // Lets the parser drain the final lines of a connection that closes right
  // after writing its verdict.
  Timer {
    id: closeGrace
    interval: 250
    repeat: false
    onTriggered: if (engine.busy) engine.complete(engine.requestKind, "unavailable")
  }
}
