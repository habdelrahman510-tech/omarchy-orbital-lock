.pragma library

// Escalating wrong-password lockout: every fifth failure adds five minutes.
function minutesForAttempts(attempts) {
  var value = Number(attempts) || 0
  if (value <= 0 || value % 5 !== 0) return 0
  return (value / 5) * 5
}

function formatTime(seconds) {
  var value = Math.max(0, Math.floor(Number(seconds) || 0))
  var minutes = Math.floor(value / 60)
  var secs = value % 60
  return String(minutes) + ":" + (secs < 10 ? "0" : "") + String(secs)
}
