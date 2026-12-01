import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import Quickshell.Wayland
import qs.Commons
import "Config.js" as PluginConfig
import "Lockout.js" as Lockout

Item {
  id: root

  property var shell: null
  property var manifest: null
  property string omarchyPath: ""

  readonly property string home: Quickshell.env("HOME")
  readonly property string stateHome: home + "/.local/state"
  readonly property string userName: Quickshell.env("USER") || Quickshell.env("LOGNAME")
  readonly property string currentBackgroundLink: stateHome + "/omarchy/current/background"
  readonly property string currentThemeGeneration: stateHome + "/omarchy/current/theme.generation"

  readonly property bool wallpaperEnabled: viewSettings.backgroundMode !== "solid"
  readonly property string wallpaperUrl: wallpaperEnabled && backgroundPath
    ? Util.fileUrl(backgroundPath) + "?v=" + backgroundVersion
    : ""

  property bool lockRequested: false
  property bool pendingSessionLock: false
  property bool authenticatingPassword: false
  property bool fingerprintAuthenticating: false
  property bool passwordPamConfigured: false
  property bool fingerprintConfigured: false
  property bool fido2Configured: false
  property bool faceConfigured: false
  property bool faceAuthenticating: false
  property string faceState: "idle"
  property string faceLive: ""
  property int faceFailures: 0
  property bool unlocking: false
  property bool unlockFadeRequested: false
  property double faceStartedAt: 0
  property double faceEndedAt: 0
  readonly property bool faceAvailable: faceConfigured
  property bool previewVisible: false
  property string enteredPassword: ""
  property string pendingPassword: ""
  property string failureMessage: ""
  property int failedAttempts: 0
  property double lockoutUntil: 0
  property int lockoutRemaining: 0
  property string lockoutMessage: ""
  readonly property bool lockedOut: lockoutRemaining > 0
  property string backgroundPath: ""
  property string backgroundSignature: ""
  property int backgroundVersion: 0
  property int backgroundSettleBudget: 0
  property string lastEvent: "init"
  property string lastEventAt: ""
  property bool strandedLock: false
  property bool strandedLockResolved: false
  property var viewSettings: PluginConfig.normalize({})
  property bool powerActionRunning: false
  property string powerFailureMessage: ""

  readonly property bool locked: lockRequested || sessionLock.locked || sessionLock.secure
  readonly property bool authenticating: authenticatingPassword || fingerprintAuthenticating || faceAuthenticating

  // If Omafaze becomes ready while the lock is already up, scan at once.
  onFaceConfiguredChanged: {
    if (faceConfigured && lockRequested && sessionLock.secure) faceWake(true)
  }

  function refreshViewSettings() {
    var entry = {}
    var pluginId = manifest && manifest.id ? String(manifest.id) : "dumidu.orbital-lock"
    var plugins = []
    var config = shell && shell.shellConfig ? shell.shellConfig : null
    if (config && Array.isArray(config.plugins)) {
      plugins = config.plugins
    } else {
      try {
        var parsed = JSON.parse(pluginConfigFile.text() || "{}")
        if (parsed && Array.isArray(parsed.plugins)) plugins = parsed.plugins
      } catch (e) {}
    }

    for (var i = 0; i < plugins.length; i++) {
      if (plugins[i] && String(plugins[i].id || "") === pluginId) {
        entry = plugins[i]
        break
      }
    }

    viewSettings = PluginConfig.normalize(entry)
  }

  function requestPowerAction(action) {
    var requested = String(action || "")
    if (previewVisible || !sessionLock.secure || powerActionRunning) return
    if (requested !== "reboot" && requested !== "shutdown") return

    powerFailureMessage = ""
    powerActionRunning = true
    powerProcess.command = ["omarchy", "system", requested]
    powerProcess.running = true
  }

  function realScreenCount() {
    var screens = Quickshell.screens || []
    var count = 0

    for (var i = 0; i < screens.length; i++) {
      var screen = screens[i]
      if (screen && screen.name && screen.width > 0 && screen.height > 0) count += 1
    }

    return count
  }

  function hasRealScreen() {
    return realScreenCount() > 0
  }

  function queueSessionLock() {
    pendingSessionLock = true
    if (!sessionLockStabilizeTimer.running) logEvent("lock-pending: screen-stabilizing")
    sessionLockStabilizeTimer.restart()
    if (!pendingSessionLockTimer.running) pendingSessionLockTimer.start()
  }

  function requestSessionLock() {
    if (!lockRequested || sessionLock.locked || sessionLock.secure) return
    if (sessionLockStabilizeTimer.running) return

    if (!hasRealScreen()) {
      if (!pendingSessionLock || lastEvent !== "lock-pending: no-real-screen") logEvent("lock-pending: no-real-screen")
      pendingSessionLock = true
      if (!pendingSessionLockTimer.running) pendingSessionLockTimer.start()
      return
    }

    pendingSessionLock = false
    pendingSessionLockTimer.stop()
    sessionLock.locked = true
  }

  // ext-session-lock outlives its client, and a restart carries no lock over, so
  // a session locked this early is an orphan behind Hyprland's failsafe. Outputs
  // are often still absent here, so ask until the answer means something.
  function checkStrandedLock() {
    if (strandedLockResolved || strandedLockCheckProc.running) return

    // A lock this shell took is nobody's orphan.
    if (locked || lockRequested) {
      strandedLockResolved = true
      return
    }

    strandedLockCheckProc.running = true
  }

  function recoverStrandedLock() {
    if (!strandedLock || locked || !passwordPamConfigured) return

    strandedLock = false
    logEvent("lock-stranded: recovering")
    beginLock()
  }

  function refreshBackground() {
    if (!readlinkProc.running) readlinkProc.running = true
  }

  // A theme swap retargets the background link before it has finished writing
  // the new theme's files. One read can catch an intermediate path that is
  // already gone by the time it is decoded, leaving the preloader cold. Ask
  // again a few times so the final path is the one that sticks.
  function settleBackground() {
    backgroundSettleBudget = 6
    refreshBackground()
    backgroundSettleTimer.restart()
  }

  function refreshFingerprintStatus() {
    if (!fingerprintCheckProc.running) fingerprintCheckProc.running = true
  }

  function logEvent(event) {
    lastEvent = event
    lastEventAt = new Date().toISOString()
    console.log("omarchy lock " + lastEventAt + " " + event)
  }

  function formatLockoutTime(seconds) {
    return Lockout.formatTime(seconds)
  }

  function refreshLockoutRemaining() {
    var remaining = Math.max(0, Math.ceil((lockoutUntil - Date.now()) / 1000))
    if (remaining === lockoutRemaining) return

    lockoutRemaining = remaining
    if (remaining === 0) {
      lockoutUntil = 0
      lockoutMessage = ""
      failureMessage = ""
      logEvent("lockout: cleared")
      return
    }
    lockoutMessage = "LOCKED OUT " + formatLockoutTime(remaining)
  }

  // Every fifth wrong key adds five minutes: 5 -> 5m, 10 -> 10m, 15 -> 15m.
  function startLockout(minutes) {
    lockoutUntil = Date.now() + minutes * 60000
    lockoutRemaining = minutes * 60
    lockoutMessage = "LOCKED OUT " + formatLockoutTime(lockoutRemaining)
    if (fingerprintPam.active) fingerprintPam.abort()
    logEvent("lockout: " + minutes + "m")
    lockoutTicker.restart()
  }

  function resetAuthenticationState() {
    enteredPassword = ""
    pendingPassword = ""
    failureMessage = ""
    failedAttempts = 0
    lockoutUntil = 0
    lockoutRemaining = 0
    lockoutMessage = ""
    lockoutTicker.stop()
    authenticatingPassword = false
    fingerprintAuthenticating = false
    fingerprintRetryTimer.stop()
    faceAuthenticating = false
    faceState = "idle"
    faceLive = ""
    faceFailures = 0
    faceSuccessTimer.stop()
    faceIdleTimer.stop()
    unlockSafetyTimer.stop()
    unlocking = false
    unlockFadeRequested = false
    if (facePam.active) facePam.abort()
    if (passwordPam.active) passwordPam.abort()
    if (fingerprintPam.active) fingerprintPam.abort()
  }

  function beginLock() {
    if (!passwordPamConfigured) {
      logEvent("lock-denied: missing-pam")
      return false
    }

    resetAuthenticationState()
    lockRequested = true
    armBlankTimer()
    logEvent("lock-requested")
    queueSessionLock()

    Qt.callLater(function() {
      root.refreshBackground()
      root.refreshFingerprintStatus()
      root.refreshFaceStatus()
    })

    return true
  }

  function finishUnlock() {
    if (!root.locked && !lockRequested) return
    if (unlocking) return

    // Hold the session lock while the surface fades out. The real unlock only
    // happens once the animation reports done (or the safety timer fires).
    unlocking = true
    // The lock surface lives in its own component scope, so the fade is
    // requested through a property and answered by the view's exitFinished
    // signal. Nothing here may throw: unlocking would stay latched and the
    // session could never be released again.
    unlockSafetyTimer.restart()
    unlockFadeRequested = true
  }

  function finalizeUnlock() {
    if (!root.locked && !lockRequested) {
      unlocking = false
      return
    }

    lockRequested = false
    pendingSessionLock = false
    sessionLockStabilizeTimer.stop()
    pendingSessionLockTimer.stop()
    resetAuthenticationState()
    idleBlankTimer.stop()
    sessionLock.locked = false
    logEvent("unlocked")
    runWake()
  }

  function armBlankTimer() {
    idleBlankTimer.armedAt = Date.now()
    idleBlankTimer.restart()
  }

  function runWake() {
    if (!wakeProcess.running) wakeProcess.running = true
    if (lockRequested) armBlankTimer()
  }

  function runBlank() {
    if (!blankProcess.running) blankProcess.running = true
  }

  function submitPassword(value) {
    var password = String(value || "")
    if (!lockRequested || authenticatingPassword || password.length === 0 || lockedOut) return

    runWake()
    pendingPassword = password
    failureMessage = ""
    authenticatingPassword = true

    if (!passwordPam.start()) {
      handlePasswordFailure()
      return
    }

    Qt.callLater(respondToPasswordPrompt)
  }

  function respondToPasswordPrompt() {
    if (!authenticatingPassword || !passwordPam.active || !passwordPam.responseRequired) return
    passwordPam.respond(pendingPassword)
  }

  function handlePasswordFailure() {
    if (!lockRequested) return

    authenticatingPassword = false
    enteredPassword = ""
    pendingPassword = ""
    failedAttempts += 1
    failureMessage = "Authentication failed (" + failedAttempts + ")"
    var minutes = Lockout.minutesForAttempts(failedAttempts)
    if (minutes > 0) startLockout(minutes)
    runWake()
  }

  function startFingerprint() {
    if (!lockRequested || !sessionLock.secure || !fingerprintConfigured || lockedOut) return
    if (fingerprintPam.active || fingerprintAuthenticating) return

    fingerprintAuthenticating = true
    if (!fingerprintPam.start()) {
      fingerprintAuthenticating = false
    }
  }

  function handleFingerprintFinished(result) {
    fingerprintAuthenticating = false

    if (!lockRequested) return
    if (result === PamResult.Success) {
      finishUnlock()
    } else if (fingerprintConfigured) {
      fingerprintRetryTimer.restart()
    }
  }

  function refreshFaceStatus() {
    if (!faceCheckProc.running) faceCheckProc.running = true
  }

  // The lock screen starts a scan the moment it becomes secure. Pointer
  // movement, typing, and a glyph click can ask again, but a recent scan gets
  // a short cooldown so a burst of input cannot stack PAM attempts.
  function faceWake(force) {
    if (!lockRequested || !sessionLock.secure || !faceAvailable) return
    if (unlocking || facePam.active || faceAuthenticating || faceState === "success") return
    if (!force && Date.now() - faceEndedAt < 1200) return
    startFace()
  }

  function startFace() {
    if (!lockRequested || !sessionLock.secure || !faceAvailable) return
    if (unlocking || facePam.active || faceAuthenticating || faceState === "success") return
    faceIdleTimer.stop()
    faceLive = ""
    faceStartedAt = Date.now()
    faceAuthenticating = true
    faceState = "scanning"
    if (!facePam.start()) {
      faceAuthenticating = false
      faceState = "idle"
      faceEndedAt = Date.now()
    }
  }

  // PAM says yes or no. The engine's status file distinguishes a real face
  // mismatch from attention checks, head turns, and a camera that is absent.
  function readFaceOutcome() {
    faceStatusFile.reload()
    try {
      var status = JSON.parse(String(faceStatusFile.text() || "{}"))
      if (status.service !== "lock") return ""
      var at = Number(status.at) * 1000
      if (!isFinite(at) || at < faceStartedAt - 2000) return ""

      var raw = String(status.state || "")
      if (raw === "failure" || raw === "fail") return "failure"
      if (raw === "locked-out" || raw.indexOf("unavailable") === 0) return "unavailable"
      if (raw === "attention") return "attention"
    } catch (e) {}
    return ""
  }

  function handleFaceFinished(result) {
    faceAuthenticating = false
    faceEndedAt = Date.now()
    faceLive = ""
    if (!lockRequested) return

    if (result === PamResult.Success) {
      faceState = "success"
      faceSuccessTimer.restart()
      return
    }

    var outcome = readFaceOutcome()
    if (outcome === "failure") {
      faceFailures += 1
      faceState = "failure"
      faceIdleTimer.restart()
    } else if (outcome === "unavailable" || outcome === "attention") {
      faceState = outcome
    } else {
      faceState = "idle"
    }
  }

  WlSessionLock {
    id: sessionLock

    locked: false

    onSecureStateChanged: {
      root.logEvent("secure=" + secure)
      if (secure) {
        root.pendingSessionLock = false
        sessionLockStabilizeTimer.stop()
        pendingSessionLockTimer.stop()
        root.startFingerprint()
        root.faceWake(true)
      }
    }

    onLockStateChanged: {
      root.logEvent("session-locked=" + locked)

      if (locked) {
        root.pendingSessionLock = false
        sessionLockStabilizeTimer.stop()
        pendingSessionLockTimer.stop()
      }

      if (!locked && root.lockRequested) {
        root.lockRequested = false
        root.pendingSessionLock = false
        sessionLockStabilizeTimer.stop()
        pendingSessionLockTimer.stop()
        root.resetAuthenticationState()
        root.runWake()
      }
    }

    WlSessionLockSurface {
      id: lockSurface
      // Keep the surface opaque so a stalled fade can never leave a blank
      // screen; the view fades over this background instead.
      color: Color.background

      LockView {
        id: lockView
        anchors.fill: parent
        active: sessionLock.locked
        exiting: root.unlockFadeRequested
        wallpaperUrl: root.wallpaperUrl
        passwordPamConfigured: root.passwordPamConfigured
        fingerprintConfigured: root.fingerprintConfigured
        fido2Configured: root.fido2Configured
        faceConfigured: root.faceConfigured
        fingerprintAuthenticating: root.fingerprintAuthenticating
        authenticatingPassword: root.authenticatingPassword
        failureMessage: root.failureMessage
        lockoutMessage: root.lockoutMessage
        failedAttempts: root.failedAttempts
        faceState: root.faceState
        faceLive: root.faceLive
        faceAvailable: root.faceAvailable
        inputEnabled: root.lockRequested && !root.lockedOut
        loadBackground: root.locked
        passwordText: root.enteredPassword
        settings: root.viewSettings
        previewMode: false
        sessionSecure: sessionLock.secure
        powerActionRunning: root.powerActionRunning
        powerFailureMessage: root.powerFailureMessage
        onPasswordTextEdited: function(password) { root.enteredPassword = password }
        onSubmitPassword: function(password) { root.submitPassword(password) }
        onClearFailureRequested: root.failureMessage = ""
        onWakeRequested: {
          root.runWake()
          root.faceWake(false)
        }
        onFaceRequested: root.startFace()
        onExitFinished: root.finalizeUnlock()
        onPowerActionRequested: function(action) { root.requestPowerAction(action) }
      }

    }
  }

  PanelWindow {
    id: previewWindow
    visible: root.previewVisible
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    WlrLayershell.namespace: "omarchy-lock-preview"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore

    LockView {
      id: previewView
      anchors.fill: parent
      wallpaperUrl: root.wallpaperUrl
      passwordPamConfigured: true
      fingerprintConfigured: root.fingerprintConfigured
      fido2Configured: root.fido2Configured
      faceConfigured: root.faceConfigured
      fingerprintAuthenticating: root.fingerprintConfigured
      authenticatingPassword: false
      failureMessage: ""
      failedAttempts: 0
      faceState: "idle"
      faceLive: ""
      faceAvailable: root.faceConfigured
      inputEnabled: false
      loadBackground: root.previewVisible
      passwordText: ""
      settings: root.viewSettings
      previewMode: true
      sessionSecure: false
      powerActionRunning: false
      powerFailureMessage: ""
      onExitFinished: root.previewVisible = false
    }

    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      onClicked: previewView.playExit()
    }
  }

  PamContext {
    id: passwordPam
    config: "omarchy-lock-password"
    user: root.userName

    onResponseRequiredChanged: root.respondToPasswordPrompt()
    onPamMessage: root.respondToPasswordPrompt()

    onCompleted: function(result) {
      root.authenticatingPassword = false
      root.pendingPassword = ""

      if (!root.lockRequested) return
      if (result === PamResult.Success) {
        if (!faceResetProc.running) faceResetProc.running = true
        root.finishUnlock()
      } else root.handlePasswordFailure()
    }

    onError: function(error) {
      root.handlePasswordFailure()
    }
  }

  PamContext {
    id: fingerprintPam
    config: "omarchy-lock-fingerprint"
    user: root.userName

    onCompleted: function(result) {
      root.handleFingerprintFinished(result)
    }

    onError: function(error) {
      root.fingerprintAuthenticating = false
      if (root.lockRequested && root.fingerprintConfigured) fingerprintRetryTimer.restart()
    }
  }

  PamContext {
    id: facePam
    config: "omafaze-lock"
    user: root.userName

    onCompleted: function(result) {
      root.handleFaceFinished(result)
    }

    onError: function(error) {
      root.handleFaceFinished(PamResult.Error)
    }
  }

  // Let the full success mark and its settle finish before unlocking.
  Timer {
    id: faceSuccessTimer
    interval: 2400
    repeat: false
    onTriggered: if (root.lockRequested) root.finishUnlock()
  }

  // Safety net if the surface is torn down before its exit animation reports.
  Timer {
    id: unlockSafetyTimer
    interval: 700
    repeat: false
    onTriggered: if (root.unlocking) root.finalizeUnlock()
  }

  Timer {
    id: faceIdleTimer
    interval: 1100
    repeat: false
    onTriggered: if (root.faceState === "failure") root.faceState = "idle"
  }

  // Opening the lid wakes the machine while the lock is up. A suspend shows
  // up as a jump in wall-clock time between ticks; scan right away then.
  Timer {
    id: faceResumeWatch
    interval: 2000
    repeat: true
    running: root.lockRequested && root.faceAvailable
    property double lastTick: 0
    onRunningChanged: lastTick = Date.now()
    onTriggered: {
      var now = Date.now()
      var resumed = lastTick > 0 && now - lastTick > interval + 4000
      lastTick = now
      if (resumed) root.startFace()
    }
  }

  FileView {
    id: faceStatusFile
    path: "/run/omafaze/status"
    blockLoading: true
    printErrors: false
  }

  // The camera's head-turn check asks for moves while it scans. Only fixed
  // turn states from this file are forwarded to the view.
  FileView {
    path: "/run/omafaze/status"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      try {
        var status = JSON.parse(String(text() || "{}"))
        var state = String(status.state || "")
        root.faceLive = status.service === "lock" && state.indexOf("turn-") === 0 ? state : ""
      } catch (e) {
        root.faceLive = ""
      }
    }
  }

  // After a password unlock, earlier rejected scans no longer count. Omafaze
  // owns its own face lockout; this only clears its display state.
  Process {
    id: faceResetProc
    command: ["bash", "-c", "[[ -x /usr/bin/omafaze ]] && /usr/bin/omafaze reset"]
  }

  Process {
    id: faceCheckProc
    command: ["bash", "-c", "[[ -f /etc/pam.d/omafaze-lock ]] && [[ -x /usr/bin/omafaze ]] && /usr/bin/omafaze ready lock && echo yes || echo no"]
    stdout: StdioCollector { id: faceCheckStdout; waitForEnd: true }
    onExited: {
      var available = String(faceCheckStdout.text || "").trim() === "yes"
      root.faceConfigured = available
      if (!available) {
        root.faceLive = ""
        if (facePam.active) facePam.abort()
      }
    }
  }

  Timer {
    id: fingerprintRetryTimer
    interval: 250
    repeat: false
    onTriggered: root.startFingerprint()
  }

  // Counts down a wrong-password lockout. The view reads lockoutMessage and
  // submissions stay blocked until this reaches zero.
  Timer {
    id: lockoutTicker
    interval: 1000
    repeat: true
    running: root.lockedOut
    onTriggered: root.refreshLockoutRemaining()
  }

  // Re-ask for the background while a theme swap finishes writing its files.
  Timer {
    id: backgroundSettleTimer
    interval: 800
    repeat: true
    onTriggered: {
      if (root.backgroundSettleBudget <= 0) {
        stop()
        return
      }
      root.backgroundSettleBudget -= 1
      root.refreshBackground()
    }
  }

  Process {
    id: readlinkProc
    command: ["bash", "-c", "path=$(readlink -f -- \"$1\") && printf '%s\\n%s\\n' \"$path\" \"$(stat -Lc %Y:%s -- \"$path\" 2>/dev/null)\"", "_", root.currentBackgroundLink]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var lines = String(text || "").split("\n")
        var next = String(lines[0] || "").trim()
        var signature = String(lines[1] || "").trim()
        // A failed readlink would otherwise blank the wallpaper.
        if (!next) return
        if (next !== root.backgroundPath) {
          root.backgroundPath = next
          root.backgroundSignature = signature
          root.backgroundVersion += 1
        } else if (signature !== root.backgroundSignature) {
          root.backgroundSignature = signature
          root.backgroundVersion += 1
        }
      }
    }
  }

  // Keep each screen's lock wallpaper decoded in the Qt image cache ahead of
  // the lock, at the same URL and logical size the lock view requests, so the
  // first locked frame draws the blurred wallpaper instead of a bare surface.
  Variants {
    model: Quickshell.screens

    Image {
      required property var modelData
      visible: false
      source: root.wallpaperUrl
      sourceSize.width: modelData.width
      sourceSize.height: modelData.height
      fillMode: Image.PreserveAspectCrop
      asynchronous: true
      cache: true
    }
  }

  // Presence checks only. No credential is ever read from these files; the
  // icons merely tell you which PAM routes this machine has enrolled.
  FileView {
    path: "/etc/pam.d/omarchy-lock-fido2"
    watchChanges: true
    printErrors: false
    onLoaded: root.fido2Configured = true
    onLoadFailed: root.fido2Configured = false
    onFileChanged: reload()
  }

  // The signed Omafaze package installs this PAM stack during setup.
  FileView {
    path: "/etc/pam.d/omafaze-lock"
    watchChanges: true
    printErrors: false
    onLoaded: root.refreshFaceStatus()
    onLoadFailed: root.refreshFaceStatus()
    onFileChanged: reload()
  }

  Process {
    id: fingerprintCheckProc
    command: ["bash", "-c", "if [[ -f /etc/pam.d/omarchy-lock-fingerprint ]] && command -v fprintd-list >/dev/null 2>&1 && fprintd-list \"$USER\" 2>/dev/null | grep -qi finger; then echo yes; else echo no; fi"]
    stdout: StdioCollector { id: fingerprintCheckStdout; waitForEnd: true }
    onExited: {
      root.fingerprintConfigured = String(fingerprintCheckStdout.text || "").trim() === "yes"
      if (root.lockRequested && root.fingerprintConfigured) root.startFingerprint()
      else if (!root.fingerprintConfigured && fingerprintPam.active) fingerprintPam.abort()
    }
  }

  Process {
    id: strandedLockCheckProc
    command: ["bash", "-c", "omarchy-hyprland-session-locked"]
    onExited: function(exitCode) {
      // No output to read the lock off yet.
      if (exitCode === 2) return

      root.strandedLockResolved = true

      // A lock taken while this was in flight is this shell's own.
      root.strandedLock = exitCode === 0 && !root.locked && !root.lockRequested
      root.recoverStrandedLock()
    }
  }

  Process {
    id: wakeProcess
    command: ["bash", "-c", "omarchy-system-wake"]
  }

  Process {
    id: blankProcess
    command: ["bash", "-c", "omarchy-brightness-keyboard off; omarchy-brightness-display off"]
  }

  Process {
    id: powerProcess
    command: []
    onExited: function(exitCode) {
      root.powerActionRunning = false
      if (exitCode !== 0) {
        root.powerFailureMessage = "Power action failed"
        powerFailureClearTimer.restart()
      }
    }
  }

  Timer {
    id: powerFailureClearTimer
    interval: 4000
    repeat: false
    onTriggered: root.powerFailureMessage = ""
  }

  Timer {
    id: idleBlankTimer
    interval: root.viewSettings.screenBlankSeconds * 1000
    repeat: false
    property double armedAt: 0
    onTriggered: {
      // A countdown frozen by suspend fires right after resume, which would
      // blank the freshly woken unlock screen under the user. Wall-clock time
      // exposes the gap: take a fresh run-up instead of blanking.
      if (Date.now() - armedAt > interval + 2000) {
        root.armBlankTimer()
        return
      }
      // Only a password check in flight should hold the display up. The
      // fingerprint PAM stays armed for the whole lock, so gating on
      // `authenticating` here would keep the panel lit until unlock.
      if (root.lockRequested && !root.authenticatingPassword) root.runBlank()
    }
  }

  Timer {
    id: sessionLockStabilizeTimer
    interval: 500
    repeat: false
    onTriggered: root.requestSessionLock()
  }

  Timer {
    id: pendingSessionLockTimer
    interval: 100
    repeat: true
    onTriggered: root.requestSessionLock()
  }

  Timer {
    id: strandedLockRetryTimer
    interval: 500
    repeat: true
    // Covers the compositor settling; screens coming back re-arm it.
    readonly property int budget: 20
    property int remaining: 20
    running: !root.strandedLockResolved && remaining > 0

    function rearm() {
      if (!root.strandedLockResolved) remaining = budget
    }

    onTriggered: {
      remaining -= 1
      root.checkStrandedLock()
    }
  }

  Connections {
    target: Quickshell
    function onScreensChanged() {
      root.requestSessionLock()

      // A monitor still coming up has no workspace, so cannot answer yet.
      strandedLockRetryTimer.rearm()
      root.checkStrandedLock()
    }
  }

  Connections {
    target: root.shell
    enabled: root.shell !== null
    function onShellConfigChanged() { root.refreshViewSettings() }
  }

  onShellChanged: refreshViewSettings()
  onManifestChanged: refreshViewSettings()

  onAuthenticatingPasswordChanged: {
    if (!lockRequested) return
    if (authenticatingPassword) idleBlankTimer.stop()
    else armBlankTimer()
  }

  FileView {
    id: pluginConfigFile
    path: root.home + "/.config/omarchy/shell.json"
    watchChanges: true
    atomicWrites: true
    printErrors: false
    onLoaded: root.refreshViewSettings()
    onFileChanged: reload()
  }

  // A theme swap retargets the background link while the session is unlocked;
  // refresh early so the preloader has the new wallpaper decoded before lock.
  FileView {
    path: root.currentThemeGeneration
    watchChanges: true
    printErrors: false
    onLoaded: root.settleBackground()
    onFileChanged: reload()
  }

  FileView {
    path: "/etc/pam.d/omarchy-lock-password"
    watchChanges: true
    printErrors: false
    onLoaded: root.passwordPamConfigured = true
    onLoadFailed: root.passwordPamConfigured = false
    onFileChanged: reload()
  }

  // No lock before PAM is known good. An answer from before then may be stale --
  // the failsafe can be cleared from a TTY -- so re-ask rather than act on it.
  onPasswordPamConfiguredChanged: {
    if (!passwordPamConfigured) return

    strandedLock = false
    strandedLockResolved = false
    strandedLockRetryTimer.rearm()
    checkStrandedLock()
  }

  Component.onCompleted: {
    refreshViewSettings()
    refreshBackground()
    refreshFingerprintStatus()
    refreshFaceStatus()
    checkStrandedLock()
  }

  IpcHandler {
    target: "lock"

    function lock(): string {
      if (!root.passwordPamConfigured) return "missing-pam"
      if (!root.locked && !root.beginLock()) return "failed"
      return "ok"
    }

    function isLocked(): string {
      return root.locked ? "true" : "false"
    }

    function status(): string {
      return JSON.stringify({
        locked: root.locked,
        requested: root.lockRequested,
        pending: root.pendingSessionLock,
        sessionLocked: sessionLock.locked,
        secure: sessionLock.secure,
        realScreens: root.realScreenCount(),
        passwordPam: root.passwordPamConfigured,
        fingerprint: root.fingerprintConfigured,
        face: root.faceConfigured,
        faceAvailable: root.faceAvailable,
        faceState: root.faceState,
        faceFailures: root.faceFailures,
        authenticating: root.authenticating,
        previewVisible: root.previewVisible,
        lastEvent: root.lastEvent,
        lastEventAt: root.lastEventAt
      })
    }

    function preview(): string {
      root.refreshBackground()
      root.refreshFingerprintStatus()
      root.refreshFaceStatus()
      root.previewVisible = true
      previewView.playEnter()
      return "ok"
    }

    function hidePreview(): string {
      if (root.previewVisible) previewView.playExit()
      return "ok"
    }
  }
}
