.pragma library

function clamp(value, minimum, maximum) {
  return Math.max(minimum, Math.min(maximum, value))
}

function booleanValue(value, fallback) {
  if (value === true || value === "true") return true
  if (value === false || value === "false") return false
  return fallback
}

function enumValue(value, allowed, fallback) {
  var text = String(value || "")
  for (var i = 0; i < allowed.length; i++) {
    if (allowed[i] === text) return text
  }
  return fallback
}

function normalize(raw) {
  var source = raw && typeof raw === "object" ? raw : {}
  var opacity = Number(source.dimOpacity)
  if (!isFinite(opacity)) opacity = 0.48
  var pillOpacity = Number(source.pillOpacity)
  if (!isFinite(pillOpacity)) pillOpacity = 0.28
  var blankSeconds = Number(source.screenBlankSeconds)
  if (!isFinite(blankSeconds)) blankSeconds = 300
  blankSeconds = Math.round(blankSeconds)

  return {
    backgroundMode: enumValue(source.backgroundMode, ["wallpaper", "solid"], "wallpaper"),
    dimOpacity: clamp(opacity, 0, 0.85),
    screenBlankSeconds: clamp(blankSeconds, 5, 3600),
    hourFormat: String(source.hourFormat || "24") === "12" ? "12" : "24",
    showSecondsRing: booleanValue(source.showSecondsRing, true),
    showMinuteMotion: booleanValue(source.showMinuteMotion, true),
    showPowerActions: booleanValue(source.showPowerActions, true),
    showMediaControls: booleanValue(source.showMediaControls, true),
    identityLabel: String(source.identityLabel || "").trim(),

    // Glass pill and auth affordances.
    glassPill: booleanValue(source.glassPill, true),
    pillStyle: enumValue(source.pillStyle, ["pill", "rounded", "square"], "pill"),
    pillOpacity: clamp(pillOpacity, 0.05, 0.85),
    focusGlow: booleanValue(source.focusGlow, true),
    showAuthMethods: booleanValue(source.showAuthMethods, true),
    showPeekPassword: booleanValue(source.showPeekPassword, true),

    // Failure feedback. Sound is opt-in so a locked machine stays quiet.
    failureSound: booleanValue(source.failureSound, false),
    failureSoundPath: String(source.failureSoundPath || "").trim(),
    failurePulse: booleanValue(source.failurePulse, true),

    // Motion and transition polish. Crossfade is gated until verified.
    crossfade: booleanValue(source.crossfade, false),
    liveRim: booleanValue(source.liveRim, true),
    parallax: booleanValue(source.parallax, true),
    reducedMotion: booleanValue(source.reducedMotion, false)
  }
}

// Return a copy of a normalized settings object with one key changed. Used by
// the settings window for live previews without touching the persisted file.
function withValue(settings, key, value) {
  var next = normalize(settings)
  next[key] = value
  return normalize(next)
}
