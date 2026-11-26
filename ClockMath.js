.pragma library

function normalizeAngle(angle) {
  var value = Number(angle) % 360
  return value < 0 ? value + 360 : value
}

function angularDistance(a, b) {
  var distance = Math.abs(normalizeAngle(a) - normalizeAngle(b))
  return Math.min(distance, 360 - distance)
}

function secondAngle(date) {
  var value = date instanceof Date ? date : new Date(date)
  return -((value.getSeconds() + value.getMilliseconds() / 1000) * 6)
}

function minuteAngle(date) {
  var value = date instanceof Date ? date : new Date(date)
  return -((value.getMinutes() + value.getSeconds() / 60 + value.getMilliseconds() / 60000) * 6)
}

// The orbit center sits just beyond the left screen edge. Offset the usual
// 12-o'clock alignment so the current value crosses the visible right edge.
function visibleEdgeRotation(angle) {
  return Number(angle) + 90
}

// The orbit center sits just beyond the left screen edge, so a full-lap rider
// would be invisible for half its journey. Sweep across the visible arc (35 to
// 145 degrees) and back once a minute instead. The clock readout stays exact.
function minuteMotionPhase(date) {
  var value = date instanceof Date ? date : new Date(date)
  return (value.getSeconds() + value.getMilliseconds() / 1000) / 60
}

function minuteCometAngle(date) {
  var phase = minuteMotionPhase(date)
  var sweep = phase <= 0.5 ? phase * 2 : (1 - phase) * 2
  return 35 + sweep * 110
}

function minuteSatelliteAngle(date) {
  var phase = minuteMotionPhase(date)
  var sweep = phase <= 0.5 ? 1 - phase * 2 : (phase - 0.5) * 2
  return 35 + sweep * 110
}

function minuteCometDirection(date) {
  return minuteMotionPhase(date) < 0.5 ? 1 : -1
}

function hourText(date, format) {
  var value = date instanceof Date ? date : new Date(date)
  var hour = value.getHours()
  if (String(format) === "12") {
    hour %= 12
    if (hour === 0) hour = 12
  }
  return String(hour).padStart(2, "0")
}
