import QtTest
import "../SettingsStore.js" as Store

TestCase {
  name: "OrbitalLockSettingsStore"

  function test_preserves_other_keys_and_plugins() {
    var raw = JSON.stringify({
      autostart: true,
      general: { theme: "test" },
      plugins: [{ id: "other.plugin", keep: 7 }, { id: "dumidu.orbital-lock", hourFormat: "12", old: "gone" }]
    })
    var result = Store.mergePluginEntry(raw, "dumidu.orbital-lock", { hourFormat: "24", glassPill: true })
    verify(result.autostart)
    compare(result.general.theme, "test")
    compare(result.plugins.length, 2)
    compare(result.plugins[0].id, "other.plugin")
    compare(result.plugins[0].keep, 7)
    compare(result.plugins[1].keep, undefined)
    compare(result.plugins[1].hourFormat, "24")
    verify(result.plugins[1].glassPill)
    compare(result.plugins[1].old, "gone")
  }

  function test_appends_missing_plugin() {
    var result = Store.mergePluginEntry('{"plugins":[{"id":"other.plugin"}]}', "dumidu.orbital-lock", { crossfade: true })
    compare(result.plugins.length, 2)
    compare(result.plugins[1].id, "dumidu.orbital-lock")
    verify(result.plugins[1].crossfade)
  }

  function test_invalid_json_starts_clean() {
    var result = Store.mergePluginEntry("not json", "dumidu.orbital-lock", { pillStyle: "square" })
    compare(result.plugins.length, 1)
    compare(result.plugins[0].pillStyle, "square")
  }
}
