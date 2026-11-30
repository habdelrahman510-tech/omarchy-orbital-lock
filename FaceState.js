.pragma library

// Pure mapping from Omafaze's status states to Orbital Lock's face affordance.
// Keep the live value untrusted: only the fixed strings below ever reach Text.
function normalize(value) {
  var state = String(value || "idle")
  if (state === "fail" || state === "failure") return "failure"
  if (state === "locked-out" || state.indexOf("unavailable") === 0) return "unavailable"
  if (state === "idle" || state === "scanning" || state === "success" || state === "attention") return state
  return "idle"
}

function hint(state, live) {
  var turn = String(live || "")
  if (turn === "turn-left") return "← TURN YOUR HEAD LEFT"
  if (turn === "turn-right") return "TURN YOUR HEAD RIGHT →"
  if (turn === "turn-back") return "FACE THE CAMERA AGAIN"

  var normalized = normalize(state)
  if (normalized === "attention") return "OPEN YOUR EYES AND LOOK AT THE SCREEN"
  if (normalized === "scanning") return "LOOK AT THE SCREEN"
  return ""
}

function hintVisible(state, live) {
  return hint(state, live).length > 0
}

function indicatorVisible(available, state) {
  var normalized = normalize(state)
  return normalized === "success" || (!!available && normalized !== "unavailable")
}
