.pragma library

function stringValue(value) {
  return value === undefined || value === null ? "" : String(value)
}

// playerctld is a proxy that mirrors whichever real player is active; showing
// it next to a real player would duplicate the same track.
function isProxyPlayer(player) {
  if (!player) return false
  var dbusName = stringValue(player.dbusName).toLowerCase()
  var desktopEntry = stringValue(player.desktopEntry).toLowerCase()
  return dbusName.indexOf("playerctld") !== -1 || desktopEntry === "playerctld"
}

function title(player) {
  return player ? stringValue(player.trackTitle).trim() : ""
}

function artist(player) {
  return player ? stringValue(player.trackArtist).trim() : ""
}

function hasTrack(player) {
  return title(player) !== "" || artist(player) !== ""
}

// A paused player that still reports metadata belongs on the lock screen; an
// idle browser with nothing but an identity does not.
function selectPlayer(players) {
  if (!players || !players.length) return null

  var playing = null
  var paused = null
  var proxy = null

  for (var i = 0; i < players.length; i++) {
    var player = players[i]
    if (!player || !hasTrack(player)) continue

    if (isProxyPlayer(player)) {
      if (!proxy) proxy = player
      continue
    }

    if (player.isPlaying) {
      if (!playing) playing = player
    } else if (!paused) {
      paused = player
    }
  }

  return playing || paused || proxy
}

function canControl(player, action) {
  if (!player) return false
  if (action === "next") return !!player.canGoNext
  if (action === "previous") return !!player.canGoPrevious
  if (action === "playPause") return !!(player.canTogglePlaying || player.canPlay || player.canPause)
  return false
}

function playPause(player) {
  if (!player) return false
  if (player.isPlaying && player.canPause) {
    player.pause()
    return true
  }
  if (!player.isPlaying && player.canPlay) {
    player.play()
    return true
  }
  if (player.canTogglePlaying) {
    player.togglePlaying()
    return true
  }
  return false
}

function next(player) {
  if (!player || !player.canGoNext) return false
  player.next()
  return true
}

function previous(player) {
  if (!player || !player.canGoPrevious) return false
  player.previous()
  return true
}

// Quickshell's MprisPlayer::length() falls back to position() when the player
// does not publish mpris:length. Dividing those two pins the bar at 100%
// forever, so a timeline only exists when the player explicitly supports one.
function hasTimeline(player) {
  if (!player) return false
  if (player.lengthSupported === false) return false
  var length = Number(player.length)
  return isFinite(length) && length > 0
}

// A null result means "there is no honest timeline to draw"; callers hide the
// bar rather than inventing a fraction. `position` may be supplied by the
// caller's live getter snapshot instead of the player's stale signal value.
function progressFor(player, position) {
  if (!hasTimeline(player)) return null
  var reported = position === undefined ? player.position : position
  var value = Number(reported)
  if (!isFinite(value)) return null
  return Math.max(0, Math.min(1, value / Number(player.length)))
}

function progress(player) {
  var value = progressFor(player)
  return value === null ? 0 : value
}
