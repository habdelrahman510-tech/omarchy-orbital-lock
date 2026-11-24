import QtQuick
import QtTest
import "../Media.js" as Media

TestCase {
  name: "OrbitalMedia"

  function makePlayer(properties) {
    var player = {
      isPlaying: false,
      canPlay: false,
      canPause: false,
      canTogglePlaying: false,
      canGoNext: false,
      canGoPrevious: false,
      trackTitle: "",
      trackArtist: "",
      identity: "",
      dbusName: "",
      desktopEntry: "",
      position: 0,
      length: 0,
      lengthSupported: true,
      calls: [],
      play: function() { this.calls.push("play") },
      pause: function() { this.calls.push("pause") },
      togglePlaying: function() { this.calls.push("toggle") },
      next: function() { this.calls.push("next") },
      previous: function() { this.calls.push("previous") }
    }

    for (var key in properties) player[key] = properties[key]
    return player
  }

  function test_select_prefers_playing() {
    var paused = makePlayer({ trackTitle: "Paused" })
    var playing = makePlayer({ trackTitle: "Playing", isPlaying: true })
    compare(Media.selectPlayer([paused, playing]), playing)
  }

  function test_select_skips_proxy() {
    var proxy = makePlayer({
      trackTitle: "Proxy",
      dbusName: "org.mpris.MediaPlayer2.playerctld"
    })
    var real = makePlayer({ trackTitle: "Real" })

    compare(Media.selectPlayer([proxy, real]), real)
    compare(Media.selectPlayer([proxy]), proxy)
  }

  function test_select_requires_track_metadata() {
    compare(Media.selectPlayer(null), null)
    compare(Media.selectPlayer([]), null)
    compare(Media.selectPlayer([makePlayer({ identity: "Firefox" })]), null)
    compare(Media.selectPlayer([makePlayer({ trackArtist: "Artist" })]).trackArtist, "Artist")
  }

  function test_play_pause_fallbacks() {
    var pauseable = makePlayer({ isPlaying: true, canPause: true })
    verify(Media.playPause(pauseable))
    compare(pauseable.calls.join(","), "pause")

    var toggler = makePlayer({ isPlaying: true, canTogglePlaying: true })
    verify(Media.playPause(toggler))
    compare(toggler.calls.join(","), "toggle")

    var playable = makePlayer({ canPlay: true })
    verify(Media.playPause(playable))
    compare(playable.calls.join(","), "play")

    compare(Media.playPause(makePlayer({})), false)
    compare(Media.playPause(null), false)
  }

  function test_transport_capabilities() {
    var player = makePlayer({ canGoNext: true, canGoPrevious: true })
    verify(Media.next(player))
    verify(Media.previous(player))
    compare(player.calls.join(","), "next,previous")

    compare(Media.next(makePlayer({})), false)
    compare(Media.previous(makePlayer({})), false)
    compare(Media.canControl(makePlayer({ canPlay: true }), "playPause"), true)
    compare(Media.canControl(makePlayer({}), "next"), false)
  }

  function test_progress() {
    compare(Media.progress(makePlayer({ position: 30, length: 120 })), 0.25)
    compare(Media.progress(makePlayer({ position: 130, length: 120 })), 1)
    compare(Media.progress(makePlayer({ position: -4, length: 120 })), 0)
    compare(Media.progress(makePlayer({ position: 5, length: 0 })), 0)
    compare(Media.progress(null), 0)
  }

  function test_progress_for_reads_live_position() {
    var player = makePlayer({ position: 30, length: 120 })
    compare(Media.hasTimeline(player), true)
    compare(Media.progressFor(player), 0.25)
    // The caller's 200 ms getter snapshot wins over the player's stale value.
    compare(Media.progressFor(player, 60), 0.5)
  }

  // Quickshell's length() falls back to position() when mpris:length is not
  // published; position/length would then read as a permanent 100%.
  function test_progress_for_hides_bar_without_timeline() {
    var unsupported = makePlayer({ position: 30, length: 120, lengthSupported: false })
    compare(Media.hasTimeline(unsupported), false)
    compare(Media.progressFor(unsupported), null)
    compare(Media.progress(unsupported), 0)

    compare(Media.hasTimeline(makePlayer({ position: 30, length: 0 })), false)
    compare(Media.hasTimeline(makePlayer({ position: 30, length: -1 })), false)
    compare(Media.hasTimeline(null), false)
    compare(Media.progressFor(null), null)
  }

  function test_progress_for_clamps() {
    var player = makePlayer({ length: 120 })
    compare(Media.progressFor(player, 130), 1)
    compare(Media.progressFor(player, -4), 0)
    compare(Media.progressFor(player, NaN), null)
  }
}
