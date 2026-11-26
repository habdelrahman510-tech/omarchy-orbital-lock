import QtTest
import "../Config.js" as PluginConfig

TestCase {
  name: "OrbitalLockConfig"

  function test_new_defaults() {
    var settings = PluginConfig.normalize({})
    verify(settings.glassPill)
    compare(settings.pillStyle, "pill")
    compare(settings.pillOpacity, 0.28)
    verify(settings.focusGlow)
    verify(settings.showAuthMethods)
    verify(settings.showPeekPassword)
    verify(!settings.failureSound)
    compare(settings.failureSoundPath, "")
    verify(settings.failurePulse)
    verify(!settings.crossfade)
    verify(settings.liveRim)
    verify(settings.parallax)
    verify(!settings.reducedMotion)
  }

  function test_new_validation() {
    var settings = PluginConfig.normalize({
      glassPill: "false",
      pillStyle: "nuclear",
      pillOpacity: 9,
      focusGlow: "false",
      showAuthMethods: "false",
      showPeekPassword: "false",
      failureSound: "true",
      failureSoundPath: "  /tmp/denied.oga  ",
      failurePulse: "false",
      crossfade: "true",
      liveRim: "false",
      parallax: "false",
      reducedMotion: "true"
    })
    verify(!settings.glassPill)
    compare(settings.pillStyle, "pill")
    compare(settings.pillOpacity, 0.85)
    verify(!settings.focusGlow)
    verify(!settings.showAuthMethods)
    verify(!settings.showPeekPassword)
    verify(settings.failureSound)
    compare(settings.failureSoundPath, "/tmp/denied.oga")
    verify(!settings.failurePulse)
    verify(settings.crossfade)
    verify(!settings.liveRim)
    verify(!settings.parallax)
    verify(settings.reducedMotion)
  }

  function test_valid_pill_style() {
    compare(PluginConfig.normalize({ pillStyle: "rounded" }).pillStyle, "rounded")
    compare(PluginConfig.normalize({ pillStyle: "square" }).pillStyle, "square")
  }

  function test_with_value_does_not_mutate_source() {
    var original = PluginConfig.normalize({})
    var changed = PluginConfig.withValue(original, "pillStyle", "square")
    compare(original.pillStyle, "pill")
    compare(changed.pillStyle, "square")
    compare(changed.pillOpacity, original.pillOpacity)
  }
}
