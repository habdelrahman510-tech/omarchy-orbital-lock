.pragma library

// Wire contract for the Omafaze broker (Omafaze is a feature of Orbital Lock,
// not a separate plugin). One request per connection, then newline-delimited
// ASCII STATUS/RESULT lines. Keep parsing pure: the lock only ever acts on the
// fixed tokens below, never on a raw line from the socket.

function verifyRequest(user, lane) {
  return "VERIFY " + String(user) + " " + String(lane) + "\n"
}

function metaRequest(user) {
  return "META " + String(user) + "\n"
}

function resetRequest() {
  return "RESET\n"
}

// Returns null for anything that is not part of the contract, so a stray or
// hostile line can never be mistaken for a verdict.
function parse(line) {
  var text = String(line || "").trim()
  if (text.length === 0) return null

  if (text.indexOf("RESULT ") === 0) {
    var word = text.slice(7).trim().split(/\s+/)[0]
    return word.length > 0 ? { kind: "result", word: word } : null
  }

  if (text.indexOf("STATUS ") === 0) {
    var token = text.slice(7).trim().split(/\s+/)[0]
    return token.length > 0 ? { kind: "status", token: token } : null
  }

  if (text.indexOf("META ") === 0) {
    var appearances = 0
    var lockedOut = false
    try {
      var meta = JSON.parse(text.slice(5))
      if (meta && meta.appearances && meta.appearances.length) appearances = meta.appearances.length
      lockedOut = !!(meta && meta.lockedOut)
    } catch (e) {
      appearances = 0
    }
    return { kind: "meta", appearances: appearances, lockedOut: lockedOut }
  }

  if (text.indexOf("error ") === 0) return { kind: "error", word: text.slice(6).trim() }
  return null
}
