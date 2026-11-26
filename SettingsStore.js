.pragma library

// Merge one plugin entry into a shell.json document without disturbing any
// other key. The caller writes the returned object atomically.
function mergePluginEntry(raw, pluginId, entry) {
  var config = {}
  try {
    config = JSON.parse(raw && typeof raw === "string" ? raw : "{}")
  } catch (e) {
    config = {}
  }
  if (!config || typeof config !== "object" || Array.isArray(config)) config = {}

  var plugins = Array.isArray(config.plugins) ? config.plugins.slice() : []
  var id = String(pluginId || "")
  var found = false

  for (var i = 0; i < plugins.length; i++) {
    if (!plugins[i] || String(plugins[i].id || "") !== id) continue
    var merged = {}
    for (var existing in plugins[i]) merged[existing] = plugins[i][existing]
    for (var key in entry) merged[key] = entry[key]
    plugins[i] = merged
    found = true
    break
  }

  if (!found) {
    var created = { id: id }
    for (var added in entry) created[added] = entry[added]
    plugins.push(created)
  }

  config.plugins = plugins
  return config
}
