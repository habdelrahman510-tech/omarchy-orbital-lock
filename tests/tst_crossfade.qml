import QtTest
import "../Config.js" as PluginConfig
import "../Crossfade.js" as Crossfade

TestCase {
  name: "OrbitalLockCrossfade"

  function test_disabled_by_default() {
    var settings = PluginConfig.normalize({})
    verify(!Crossfade.canPrepare(settings, false))
    verify(!Crossfade.canStart(settings, true, true))
  }

  function test_requires_frame_and_secure() {
    var settings = PluginConfig.normalize({ crossfade: true })
    verify(Crossfade.canPrepare(settings, false))
    verify(!Crossfade.canPrepare(settings, true))
    verify(!Crossfade.canStart(settings, false, true))
    verify(!Crossfade.canStart(settings, true, false))
    verify(Crossfade.canStart(settings, true, true))
  }

  function test_reduced_motion_disables() {
    var settings = PluginConfig.normalize({ crossfade: true, reducedMotion: true })
    verify(!Crossfade.canPrepare(settings, false))
    verify(!Crossfade.canStart(settings, true, true))
  }

  function test_overlay_opacity() {
    compare(Crossfade.overlayOpacity(0), 1)
    compare(Crossfade.overlayOpacity(0.5), 0.5)
    compare(Crossfade.overlayOpacity(1), 0)
    compare(Crossfade.overlayOpacity(-1), 1)
    compare(Crossfade.overlayOpacity(2), 0)
    compare(Crossfade.overlayOpacity("nonsense"), 0)
  }
}
