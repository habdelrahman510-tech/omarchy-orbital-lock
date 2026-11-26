.pragma library

// The crossfade is deliberately conservative: it only runs when the option is
// on, reduced motion is off, we are not in preview, and a pre-lock desktop
// frame is actually available. Any other path keeps the stock instant lock.
function canPrepare(settings, previewMode) {
  return !!(settings && settings.crossfade) && !(settings && settings.reducedMotion) && !previewMode
}

function canStart(settings, frameReady, secure) {
  return canPrepare(settings, false) && !!frameReady && !!secure
}

function overlayOpacity(progress) {
  var value = Number(progress)
  if (!isFinite(value)) return 0
  return Math.max(0, Math.min(1, 1 - value))
}
