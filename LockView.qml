import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Services.Mpris
import qs.Commons
import "ClockMath.js" as ClockMath
import "Media.js" as Media
import "FaceState.js" as FaceState

Item {
  id: root

  property string wallpaperUrl: ""
  property bool passwordPamConfigured: true
  property bool fingerprintConfigured: false
  property bool fido2Configured: false
  property bool faceConfigured: false
  property string faceState: "idle"
  property string faceLive: ""
  property bool faceAvailable: false
  property bool fingerprintAuthenticating: false
  property bool authenticatingPassword: false
  property string failureMessage: ""
  property string lockoutMessage: ""
  property int failedAttempts: 0
  property bool inputEnabled: true
  property bool loadBackground: true
  property string passwordText: ""
  property bool syncingPasswordText: false
  property var settings: ({})
  property bool previewMode: false
  property bool sessionSecure: false
  property bool active: false
  // Set by the service to request the fade-out. The surface answers with
  // exitFinished once the reveal animation settles.
  property bool exiting: false
  onExitingChanged: if (exiting) playExit()
  property bool powerActionRunning: false
  property string powerFailureMessage: ""
  property var currentTime: new Date()
  property string pendingPowerAction: ""

  // Surface crossfade. Service drives reveal so the session lock stays up until
  // the fade-out has actually finished.
  property real reveal: 0
  opacity: reveal
  scale: 0.985 + 0.015 * reveal

  // Input feedback tokens. The orbit reads these; the pill owns the timing.
  // These animations are intentionally always on: reducedMotion is legacy.
  property int inputPulseToken: 0
  property int submitPulseToken: 0
  property int failurePulseToken: 0
  // A wrong key suppresses the success coast so the rings hold perfectly still.
  property bool authCoastEnabled: true

  // MPRIS Position is a live getter, not a pushed clock: it must be read on a
  // tick. Snapshot it here so the bar follows the real playback time instead
  // of the sparse positionChanged signals.
  property real mediaPosition: 0
  property bool awaitingTrackReset: false
  property double trackResetDeadline: 0

  readonly property bool compact: width / Math.max(1, height) < 1.35
  readonly property real uiScale: Math.max(0.62, Math.min(1.5, Math.min(width / 1920, height / 1080)))
  readonly property color foreground: Color.lock.text
  readonly property color muted: Color.lock.placeholder
  readonly property color surface: Color.lock.background
  readonly property bool wallpaperEnabled: settings.backgroundMode !== "solid"
  readonly property string identityText: settings.identityLabel && settings.identityLabel.length > 0
    ? settings.identityLabel.toUpperCase()
    : String(Quickshell.env("USER") || Quickshell.env("LOGNAME") || "USER").toUpperCase()
  property bool passwordRevealed: false

  readonly property bool showPasswordCursor: inputEnabled && !authenticatingPassword && failureMessage.length === 0
  readonly property bool errorState: failureMessage.length > 0 || lockoutMessage.length > 0
  readonly property bool faceIndicatorVisible: FaceState.indicatorVisible(faceAvailable, faceState)
  readonly property bool fingerprintIndicatorVisible: fingerprintConfigured && !faceIndicatorVisible
  readonly property bool fingerprintReading: fingerprintConfigured && fingerprintAuthenticating && !authenticatingPassword
  readonly property bool faceHintVisible: FaceState.hintVisible(faceState, faceLive)

  // Glass pill. A restrained sheen lives inside the pill's own radius; it does
  // not sample the wallpaper or shift its colour.
  readonly property bool glassEnabled: !!settings.glassPill && wallpaperEnabled
  readonly property bool focusGlowEnabled: !!settings.focusGlow
  readonly property real pillHeight: 62 * uiScale
  readonly property real passwordRightInset: (settings.showPeekPassword ? 58 : 28) * uiScale
  readonly property real pillRadius: settings.pillStyle === "square"
    ? 4 * uiScale
    : (settings.pillStyle === "rounded" ? 14 * uiScale : pillHeight / 2)
  readonly property var mprisPlayers: Mpris.players ? Mpris.players.values : []
  readonly property var mediaPlayer: Media.selectPlayer(mprisPlayers)
  readonly property bool mediaActive: mediaPlayer !== null
  readonly property bool mediaVisible: settings.showMediaControls && (mediaActive || previewMode)
  readonly property bool mediaInteractive: !previewMode && sessionSecure && mediaActive
  readonly property bool mediaPlaying: mediaActive && !!mediaPlayer.isPlaying
  readonly property string mediaTitle: mediaActive
    ? (Media.title(mediaPlayer) || Media.artist(mediaPlayer) || "UNKNOWN TRACK")
    : "SAMPLE TRACK"
  readonly property string mediaArtist: mediaActive
    ? (Media.artist(mediaPlayer) || (mediaPlayer.identity || ""))
    : "ORBITAL LOCK PREVIEW"
  readonly property bool mediaHasTimeline: mediaActive && Media.hasTimeline(mediaPlayer)
  readonly property bool mediaBarVisible: !mediaActive ? previewMode : mediaHasTimeline
  readonly property real mediaProgress: {
    if (!mediaActive) return previewMode ? 0.35 : 0
    var value = Media.progressFor(mediaPlayer, root.mediaPosition)
    return value === null ? 0 : value
  }

  signal submitPassword(string password)
  signal passwordTextEdited(string password)
  signal clearFailureRequested()
  signal wakeRequested()
  signal faceRequested()
  signal powerActionRequested(string action)
  signal exitFinished()

  function playEnter() {
    exitAnimation.stop()
    enterAnimation.restart()
  }

  function playExit() {
    if (exitAnimation.running) return
    enterAnimation.stop()
    exitAnimation.restart()
  }

  function alphaColor(colorValue, opacity) {
    return Qt.rgba(colorValue.r, colorValue.g, colorValue.b, opacity)
  }

  function playInputAnimation(inserted) {
    if (inserted) {
      backspaceAnimation.stop()
      pressAnimation.restart()
      caretBloomAnimation.restart()
      sheenLiftAnimation.restart()
    } else {
      pressAnimation.stop()
      caretBloomAnimation.stop()
      backspaceAnimation.restart()
    }
  }

  function forcePasswordFocus() {
    passwordInput.forceActiveFocus()
  }

  function syncPasswordText() {
    if (passwordInput.text === passwordText) return
    syncingPasswordText = true
    passwordInput.text = passwordText
    syncingPasswordText = false
  }

  function requestPower(action) {
    if (previewMode || !sessionSecure || powerActionRunning) return
    if (pendingPowerAction === action) {
      pendingPowerAction = ""
      powerConfirmationTimer.stop()
      powerActionRequested(action)
      return
    }

    pendingPowerAction = action
    powerConfirmationTimer.restart()
    wakeRequested()
  }

  function runMediaAction(action) {
    if (!mediaInteractive || !mediaActive) return
    wakeRequested()
    var handled = false
    if (action === "playPause") handled = Media.playPause(mediaPlayer)
    else if (action === "next") handled = Media.next(mediaPlayer)
    else if (action === "previous") handled = Media.previous(mediaPlayer)
    if (handled) Qt.callLater(forcePasswordFocus)
  }

  function syncMediaPosition() {
    var player = root.mediaPlayer
    if (!player || !root.mediaHasTimeline) {
      root.mediaPosition = 0
      return
    }
    var reported = Math.max(0, Number(player.position) || 0)
    // Players may publish the next track's metadata before its zero position
    // lands; hold at zero briefly so a new song cannot inherit the old one's
    // progress.
    if (root.awaitingTrackReset) {
      if (reported > 1.5 && Date.now() < root.trackResetDeadline) {
        root.mediaPosition = 0
        return
      }
      root.awaitingTrackReset = false
    }
    root.mediaPosition = Math.min(reported, Number(player.length))
  }

  onMediaPlayerChanged: {
    mediaPosition = 0
    awaitingTrackReset = false
    syncMediaPosition()
  }
  onMediaPlayingChanged: syncMediaPosition()
  onMediaVisibleChanged: if (mediaVisible) syncMediaPosition()

  Connections {
    target: root.mediaPlayer
    enabled: root.mediaActive

    // These are nonlinear jumps, not a periodic clock. They repaint a paused
    // bar on seek and reset it the moment the track changes.
    function onPositionChanged() { root.syncMediaPosition() }
    function onTrackChanged() {
      root.mediaPosition = 0
      root.awaitingTrackReset = true
      root.trackResetDeadline = Date.now() + 1500
    }
    function onPlaybackStateChanged() { root.syncMediaPosition() }
    function onMetadataChanged() { root.syncMediaPosition() }
  }

  onPasswordTextChanged: syncPasswordText()
  onInputEnabledChanged: {
    if (!inputEnabled) passwordRevealed = false
    else Qt.callLater(forcePasswordFocus)
  }
  onFailureMessageChanged: {
    if (failureMessage.length > 0) {
      passwordRevealed = false
      failureShake.restart()
      failurePulseToken += 1
      authCoastEnabled = false
    } else {
      authCoastEnabled = true
    }
  }
  onLockoutMessageChanged: {
    if (lockoutMessage.length > 0) passwordRevealed = false
  }
  // A rejected face uses the same inward comet inhale as a wrong key, without
  // touching the password failure counter or its lockout.
  onFaceStateChanged: {
    if (faceState === "failure") {
      failureShake.restart()
      failurePulseToken += 1
      authCoastEnabled = false
    } else if (faceState === "success" || (faceState === "idle" && failureMessage.length === 0)) {
      authCoastEnabled = true
    }
  }
  // The surface can become active before this component finishes loading, so
  // bind the fade to it and also check it once we exist.
  onActiveChanged: {
    if (active) {
      if (enterAnimation) playEnter()
    } else {
      if (enterAnimation) enterAnimation.stop()
      if (exitAnimation) exitAnimation.stop()
      reveal = 0
    }
  }
  Component.onCompleted: {
    syncPasswordText()
    if (active) playEnter()
    if (inputEnabled) Qt.callLater(forcePasswordFocus)
  }

  Timer {
    interval: 33
    repeat: true
    running: root.visible
    onTriggered: root.currentTime = new Date()
  }

  Timer {
    interval: 200
    repeat: true
    // Only the live clock needs a ticker; a paused bar is updated by seek and
    // track-change signals instead, so a silent desktop does no extra work.
    running: root.mediaVisible && root.mediaPlaying
    onTriggered: root.syncMediaPosition()
  }

  Timer {
    id: powerConfirmationTimer
    interval: 5000
    repeat: false
    onTriggered: root.pendingPowerAction = ""
  }

  ParallelAnimation {
    id: enterAnimation
    NumberAnimation { target: root; property: "reveal"; to: 1; duration: 320; easing.type: Easing.OutCubic }
  }

  ParallelAnimation {
    id: exitAnimation
    NumberAnimation { target: root; property: "reveal"; to: 0; duration: 260; easing.type: Easing.InCubic }
    onFinished: root.exitFinished()
  }

  Rectangle {
    anchors.fill: parent
    color: Color.background

    Image {
      id: wallpaper
      anchors.fill: parent
      source: root.loadBackground && root.wallpaperEnabled ? root.wallpaperUrl : ""
      fillMode: Image.PreserveAspectCrop
      asynchronous: true
      cache: true
      sourceSize.width: Math.round(width)
      sourceSize.height: Math.round(height)
    }

    MultiEffect {
      anchors.fill: wallpaper
      source: wallpaper
      autoPaddingEnabled: false
      blurEnabled: root.wallpaperEnabled && root.loadBackground && wallpaper.status === Image.Ready
      blur: 1
      blurMax: 96
      blurMultiplier: 1.2
      saturation: -0.35
      contrast: -0.08
    }

    Rectangle {
      anchors.fill: parent
      color: Qt.rgba(0, 0, 0, root.settings.dimOpacity)
    }

    MouseArea {
      anchors.fill: parent
      hoverEnabled: true
      onClicked: {
        root.wakeRequested()
        root.forcePasswordFocus()
      }
      onPositionChanged: root.wakeRequested()
    }

    OrbitalClock {
      id: orbitalClock
      z: 2
      width: root.compact ? Math.min(parent.width * 1.2, parent.height * 0.84) : Math.min(parent.width * 0.62, parent.height * 1.3)
      height: width
      x: root.compact ? (parent.width - width) / 2 : -width * 0.49
      y: root.compact ? -height * 0.2 : (parent.height - height) / 2
      currentTime: root.currentTime
      foreground: root.foreground
      muted: root.muted
      showSecondsRing: root.settings.showSecondsRing
      showMinuteMotion: root.settings.showMinuteMotion
      authenticating: root.authenticatingPassword
      hourFormat: root.settings.hourFormat
      inputPulseToken: root.inputPulseToken
      submitPulseToken: root.submitPulseToken
      failurePulseToken: root.failurePulseToken
      authCoastEnabled: root.authCoastEnabled
    }

    Column {
      id: datePanel
      z: 3
      width: root.compact ? parent.width * 0.86 : Math.min(560 * root.uiScale, parent.width * 0.46)
      x: (parent.width - width) / 2
      y: root.compact ? parent.height * 0.43 : (parent.height - implicitHeight) / 2
      spacing: 8 * root.uiScale

      Text {
        width: parent.width
        text: Qt.formatDate(root.currentTime, "dd MMM yyyy").toUpperCase()
        color: root.muted
        font.family: Style.font.family
        font.pixelSize: 15 * root.uiScale
        font.letterSpacing: 4 * root.uiScale
        horizontalAlignment: Text.AlignHCenter
      }

      Text {
        width: parent.width
        text: Qt.formatDate(root.currentTime, "dddd").toUpperCase()
        color: root.foreground
        font.family: Style.font.family
        font.pixelSize: 22 * root.uiScale
        font.weight: Font.Bold
        font.letterSpacing: 8 * root.uiScale
        horizontalAlignment: Text.AlignHCenter
      }
    }

    Rectangle {
      id: mediaPanel
      z: 4
      visible: root.mediaVisible
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.top: datePanel.bottom
      anchors.topMargin: root.compact ? 26 * root.uiScale : 44 * root.uiScale
      width: Math.min((root.compact ? 620 : 560) * root.uiScale, parent.width * (root.compact ? 0.86 : 0.52))
      height: 86 * root.uiScale
      radius: 18 * root.uiScale
      color: root.alphaColor(root.surface, 0.26)
      border.width: Math.max(1, root.uiScale)
      border.color: root.alphaColor(root.foreground, 0.14)

      Row {
        id: mediaRow
        anchors.fill: parent
        anchors.leftMargin: 22 * root.uiScale
        anchors.rightMargin: 16 * root.uiScale
        anchors.topMargin: 13 * root.uiScale
        anchors.bottomMargin: 13 * root.uiScale
        spacing: 14 * root.uiScale

        Column {
          width: mediaRow.width - mediaTransport.width - mediaRow.spacing
          anchors.verticalCenter: parent.verticalCenter
          spacing: 5 * root.uiScale

          Text {
            width: parent.width
            text: root.mediaTitle
            textFormat: Text.PlainText
            color: root.foreground
            font.family: Style.font.family
            font.pixelSize: 15 * root.uiScale
            font.weight: Font.Bold
            elide: Text.ElideRight
          }

          Text {
            width: parent.width
            text: root.mediaArtist
            textFormat: Text.PlainText
            visible: text.length > 0
            color: root.muted
            font.family: Style.font.family
            font.pixelSize: 10.5 * root.uiScale
            font.letterSpacing: 1.5 * root.uiScale
            elide: Text.ElideRight
          }

          Rectangle {
            width: parent.width
            height: root.mediaBarVisible ? Math.max(2, 2 * root.uiScale) : 0
            visible: root.mediaBarVisible
            radius: height / 2
            color: root.alphaColor(root.foreground, 0.14)

            Rectangle {
              width: parent.width * root.mediaProgress
              height: parent.height
              radius: height / 2
              color: root.alphaColor(root.foreground, 0.7)
            }
          }
        }

        Row {
          id: mediaTransport
          anchors.verticalCenter: parent.verticalCenter
          spacing: 8 * root.uiScale

          TransportButton {
            glyph: "󰒮"
            interactive: root.mediaInteractive && !!root.mediaPlayer && !!root.mediaPlayer.canGoPrevious
            onTriggered: root.runMediaAction("previous")
          }

          TransportButton {
            glyph: root.mediaPlaying ? "󰏤" : "󰐊"
            primary: true
            interactive: root.mediaInteractive && Media.canControl(root.mediaPlayer, "playPause")
            onTriggered: root.runMediaAction("playPause")
          }

          TransportButton {
            glyph: "󰒭"
            interactive: root.mediaInteractive && !!root.mediaPlayer && !!root.mediaPlayer.canGoNext
            onTriggered: root.runMediaAction("next")
          }
        }
      }
    }

    Row {
      id: powerRow
      z: 5
      visible: root.settings.showPowerActions
      anchors.right: parent.right
      anchors.rightMargin: 64 * root.uiScale
      anchors.top: parent.top
      anchors.topMargin: 46 * root.uiScale
      spacing: 22 * root.uiScale
      opacity: root.previewMode || !root.sessionSecure ? 0.45 : 1

      Text {
        text: "OMARCHY"
        color: root.foreground
        font.family: Style.font.family
        font.pixelSize: 11 * root.uiScale
        font.weight: Font.Bold
        font.letterSpacing: 3 * root.uiScale
      }

      ActionLabel {
        label: root.pendingPowerAction === "reboot" ? "CONFIRM REBOOT" : "REBOOT"
        active: root.pendingPowerAction === "reboot"
        enabled: !root.previewMode && root.sessionSecure && !root.powerActionRunning
        onTriggered: root.requestPower("reboot")
      }

      ActionLabel {
        label: root.pendingPowerAction === "shutdown" ? "CONFIRM SHUTDOWN" : "SHUTDOWN"
        active: root.pendingPowerAction === "shutdown"
        enabled: !root.previewMode && root.sessionSecure && !root.powerActionRunning
        onTriggered: root.requestPower("shutdown")
      }
    }

    Column {
      id: identityPanel
      z: 4
      width: Math.min(430 * root.uiScale, parent.width * 0.86)
      x: root.compact ? (parent.width - width) / 2 : parent.width - width - 72 * root.uiScale
      y: parent.height - implicitHeight - 68 * root.uiScale
      spacing: 9 * root.uiScale
      transform: Translate { id: failureOffset }

      Text {
        width: parent.width
        text: root.identityText
        color: root.foreground
        font.family: Style.font.family
        font.pixelSize: 19 * root.uiScale
        font.weight: Font.Bold
        font.letterSpacing: 7 * root.uiScale
        horizontalAlignment: Text.AlignRight
      }

      Text {
        width: parent.width
        visible: root.faceHintVisible
        text: FaceState.hint(root.faceState, root.faceLive)
        textFormat: Text.PlainText
        color: root.foreground
        opacity: root.faceLive.length > 0 ? 1 : 0.7
        font.family: Style.font.family
        font.pixelSize: (root.faceLive.length > 0 ? 11 : 10) * root.uiScale
        font.letterSpacing: 2 * root.uiScale
        horizontalAlignment: Text.AlignRight
      }

      Text {
        width: parent.width
        visible: root.fingerprintConfigured && !root.faceHintVisible
        text: root.authenticatingPassword
          ? "PASSWORD CHECK IN PROGRESS"
          : (root.fingerprintReading ? "SCANNING FINGERPRINT — OR TYPE YOUR KEY" : "TOUCH SENSOR OR TYPE YOUR KEY")
        color: root.authenticatingPassword || root.fingerprintReading ? root.foreground : root.muted
        opacity: root.authenticatingPassword ? authPulse.value : 1
        font.family: Style.font.family
        font.pixelSize: 10 * root.uiScale
        font.letterSpacing: 2 * root.uiScale
        horizontalAlignment: Text.AlignRight
      }

      Rectangle {
        id: passwordField
        width: parent.width
        height: root.pillHeight
        radius: root.pillRadius
        clip: true
        transformOrigin: Item.Center
        color: root.alphaColor(root.surface, root.settings.pillOpacity)
        border.width: Math.max(1, 1.5 * root.uiScale)
        border.color: root.errorState ? Color.lock.borderError : root.alphaColor(root.foreground, root.authenticatingPassword ? 0.55 : 0.2)

        // A restrained sheen inside the pill's own bounds. No texture sampling,
        // no saturation shifts: it follows the radius exactly and stays quiet.
        Rectangle {
          id: glassLayer
          property real sheenLift: 0
          anchors.fill: parent
          radius: root.pillRadius
          visible: root.glassEnabled
          border.width: Math.max(1, root.uiScale)
          border.color: root.alphaColor(root.foreground, 0.07)
          gradient: Gradient {
            GradientStop { position: 0; color: root.alphaColor(root.foreground, 0.055 + glassLayer.sheenLift) }
            GradientStop { position: 1; color: root.alphaColor(root.foreground, 0.012 + glassLayer.sheenLift * 0.4) }
          }

          NumberAnimation {
            id: sheenLiftAnimation
            target: glassLayer
            property: "sheenLift"
            from: 0.045
            to: 0
            duration: 260
            easing.type: Easing.OutCubic
          }
        }

        Rectangle {
          id: focusGlow
          anchors.fill: parent
          radius: root.pillRadius
          color: "transparent"
          border.width: Math.max(1, 2 * root.uiScale)
          border.color: root.alphaColor(root.foreground, 0.8)
          opacity: root.focusGlowEnabled && (passwordInput.activeFocus || root.previewMode) && !root.errorState ? 0.62 : 0
          Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.InOutSine } }
        }

        Rectangle {
          id: caretBloom
          width: 46 * root.uiScale
          height: 26 * root.uiScale
          radius: width / 2
          x: passwordInput.x + passwordInput.cursorRectangle.x - width / 2
          y: passwordInput.y + passwordInput.cursorRectangle.y - (height - passwordInput.cursorRectangle.height) / 2
          color: "transparent"
          border.width: Math.max(1, root.uiScale)
          border.color: root.alphaColor(root.foreground, 0.55)
          opacity: 0
          scale: 0.55
          transformOrigin: Item.Center

          ParallelAnimation {
            id: caretBloomAnimation
            NumberAnimation {
              target: caretBloom
              property: "opacity"
              from: 0.62
              to: 0
              duration: 220
              easing.type: Easing.OutCubic
            }
            NumberAnimation {
              target: caretBloom
              property: "scale"
              from: 0.55
              to: 1.25
              duration: 220
              easing.type: Easing.OutCubic
            }
          }
        }

        // Slow, deliberate spring. The press is quick, the rebound is the
        // point: overshoot, then settle with a small elastic decay.
        SequentialAnimation {
          id: pressAnimation
          NumberAnimation {
            target: passwordField
            property: "scale"
            to: 0.965
            duration: 120
            easing.type: Easing.OutCubic
          }
          NumberAnimation {
            target: passwordField
            property: "scale"
            to: 1.014
            duration: 260
            easing.type: Easing.OutBack
            easing.overshoot: 1.6
          }
          NumberAnimation {
            target: passwordField
            property: "scale"
            to: 1
            duration: 320
            easing.type: Easing.OutElastic
            easing.amplitude: 1
            easing.period: 0.42
          }
        }

        SequentialAnimation {
          id: backspaceAnimation
          NumberAnimation {
            target: passwordField
            property: "scale"
            to: 0.985
            duration: 90
            easing.type: Easing.OutCubic
          }
          NumberAnimation {
            target: passwordField
            property: "scale"
            to: 1
            duration: 220
            easing.type: Easing.OutBack
            easing.overshoot: 1.3
          }
        }

        Rectangle {
          id: sheenSweep
          width: parent.width * 0.42
          height: parent.height
          radius: root.pillRadius
          x: -width
          y: 0
          opacity: 0
          gradient: Gradient {
            GradientStop { position: 0; color: "transparent" }
            GradientStop { position: 0.5; color: root.alphaColor(root.foreground, 0.14) }
            GradientStop { position: 1; color: "transparent" }
          }

          ParallelAnimation {
            id: sheenSweepAnimation
            NumberAnimation {
              target: sheenSweep
              property: "x"
              from: -sheenSweep.width
              to: passwordField.width
              duration: 300
              easing.type: Easing.InOutSine
            }
            NumberAnimation {
              target: sheenSweep
              property: "opacity"
              from: 0.9
              to: 0
              duration: 300
              easing.type: Easing.InOutSine
            }
          }
        }

        TextInput {
          id: passwordInput
          property int lastTextLength: 0
          anchors.fill: parent
          anchors.leftMargin: (root.faceIndicatorVisible || root.fingerprintIndicatorVisible ? 82 : 28) * root.uiScale
          anchors.rightMargin: root.passwordRightInset
          horizontalAlignment: TextInput.AlignRight
          verticalAlignment: TextInput.AlignVCenter
          activeFocusOnPress: true
          enabled: root.inputEnabled && !root.authenticatingPassword
          readOnly: root.authenticatingPassword
          echoMode: root.passwordRevealed ? TextInput.Normal : TextInput.Password
          passwordCharacter: "✦"
          passwordMaskDelay: 0
          color: root.foreground
          selectionColor: Color.lock.selection
          selectedTextColor: root.foreground
          font.family: Style.font.family
          font.pixelSize: 16 * root.uiScale
          font.letterSpacing: 8 * root.uiScale
          cursorVisible: activeFocus && root.showPasswordCursor && text.length > 0
          cursorDelegate: Rectangle {
            width: 2 * root.uiScale
            color: root.foreground
            visible: passwordInput.cursorVisible
          }

          onTextChanged: {
            if (!root.syncingPasswordText) root.passwordTextEdited(text)
            var inserted = text.length > passwordInput.lastTextLength
            if (text.length !== passwordInput.lastTextLength && root.inputEnabled && !root.authenticatingPassword) {
              root.playInputAnimation(inserted)
              root.inputPulseToken += 1
            }
            passwordInput.lastTextLength = text.length
            if (text.length > 0) root.wakeRequested()
            if (text.length > 0 && root.failureMessage.length > 0) root.clearFailureRequested()
          }

          onAccepted: {
            var submitted = root.passwordText
            root.passwordTextEdited("")
            root.passwordRevealed = false
            if (submitted.length > 0) {
              sheenSweepAnimation.restart()
              root.submitPulseToken += 1
              root.submitPassword(submitted)
            }
          }

          Keys.onPressed: function(event) {
            root.wakeRequested()
            if (event.modifiers & Qt.ControlModifier && event.key === Qt.Key_E) {
              if (root.settings.showPeekPassword) {
                root.passwordRevealed = !root.passwordRevealed
                event.accepted = true
              }
              return
            }
            if (event.key === Qt.Key_Escape || (event.modifiers & Qt.ControlModifier && event.key === Qt.Key_U)) {
              root.passwordTextEdited("")
              root.passwordRevealed = false
              event.accepted = true
            }
          }
        }

        // Omafaze's face mark takes the fingerprint slot when configured.
        // Clicking it asks for another scan; it never routes a password.
        Item {
          id: faceIndicator
          objectName: "faceIndicator"
          anchors.left: parent.left
          anchors.leftMargin: 18 * root.uiScale
          anchors.verticalCenter: parent.verticalCenter
          width: 44 * root.uiScale
          height: width
          visible: root.faceIndicatorVisible

          FaceGlyph {
            anchors.fill: parent
            mode: root.faceState
            opacity: root.faceState === "idle" ? 0.6 : 1
            color: root.foreground
            successColor: Color.lock.borderActive
            errorColor: Color.lock.textError
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              root.wakeRequested()
              root.faceRequested()
            }
          }
        }

        Item {
          id: fingerprintIndicator
          objectName: "fingerprintIndicator"
          anchors.left: parent.left
          anchors.leftMargin: 20 * root.uiScale
          anchors.verticalCenter: parent.verticalCenter
          width: 42 * root.uiScale
          height: width
          visible: root.fingerprintIndicatorVisible
          property real scanPhase: 0

          Rectangle {
            anchors.centerIn: parent
            width: parent.width * (0.68 + fingerprintIndicator.scanPhase * 0.58)
            height: width
            radius: width / 2
            color: "transparent"
            border.width: Math.max(1, 1.2 * root.uiScale)
            border.color: root.foreground
            opacity: root.fingerprintReading
              ? Math.sin(fingerprintIndicator.scanPhase * Math.PI) * 0.48
              : 0
          }

          Rectangle {
            anchors.centerIn: parent
            width: parent.width * 0.78
            height: width
            radius: width / 2
            color: root.alphaColor(root.foreground, root.fingerprintReading ? 0.09 : 0.035)
            border.width: Math.max(1, root.uiScale)
            border.color: root.alphaColor(root.foreground, root.fingerprintReading ? 0.42 : 0.13)
          }

          Text {
            anchors.centerIn: parent
            text: "󰈷"
            color: root.fingerprintReading ? root.foreground : root.muted
            opacity: root.fingerprintReading
              ? 0.72 + Math.sin(fingerprintIndicator.scanPhase * Math.PI) * 0.28
              : 0.72
            font.family: Style.font.family
            font.pixelSize: 23 * root.uiScale
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            Behavior on color { ColorAnimation { duration: 180 } }
          }

          NumberAnimation {
            target: fingerprintIndicator
            property: "scanPhase"
            from: 0
            to: 1
            duration: 1100
            loops: Animation.Infinite
            running: root.fingerprintReading
            easing.type: Easing.InOutSine
            onStopped: fingerprintIndicator.scanPhase = 0
          }
        }

        Text {
          id: peekButton
          objectName: "peekPasswordButton"
          anchors.right: parent.right
          anchors.rightMargin: 13 * root.uiScale
          anchors.verticalCenter: parent.verticalCenter
          visible: !!root.settings.showPeekPassword
          text: root.passwordRevealed ? "◉" : "◎"
          color: root.alphaColor(root.foreground, peekMouse.containsMouse ? 0.95 : 0.5)
          font.family: Style.font.family
          font.pixelSize: 19 * root.uiScale
          horizontalAlignment: Text.AlignHCenter
          verticalAlignment: Text.AlignVCenter
          Behavior on color { ColorAnimation { duration: 140 } }

          MouseArea {
            id: peekMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: root.inputEnabled && !root.authenticatingPassword
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: {
              root.passwordRevealed = !root.passwordRevealed
              root.forcePasswordFocus()
            }
          }
        }

        Text {
          anchors.fill: passwordInput
          text: root.previewMode ? "LOCK PREVIEW"
            : (root.authenticatingPassword ? "CHECKING KEY"
            : (root.lockoutMessage.length > 0 ? root.lockoutMessage.toUpperCase()
            : (root.failureMessage.length > 0 ? root.failureMessage.toUpperCase() : "Waiting For you, Master")))
          visible: passwordInput.text.length === 0
          color: root.errorState ? Color.lock.textError : root.muted
          font.family: Style.font.family
          font.pixelSize: 11 * root.uiScale
          font.letterSpacing: 3 * root.uiScale
          horizontalAlignment: Text.AlignRight
          verticalAlignment: Text.AlignVCenter
          elide: Text.ElideRight
        }
      }

      Text {
        width: parent.width
        text: root.powerFailureMessage.length > 0 ? root.powerFailureMessage.toUpperCase() : "SESSION LOCKED"
        color: root.powerFailureMessage.length > 0 ? Color.lock.textError : root.muted
        font.family: Style.font.family
        font.pixelSize: 9 * root.uiScale
        font.letterSpacing: 3 * root.uiScale
        horizontalAlignment: Text.AlignRight
      }
    }

    Item { id: authPulse; property real value: 1 }

    SequentialAnimation {
      loops: Animation.Infinite
      running: root.authenticatingPassword
      NumberAnimation { target: authPulse; property: "value"; from: 1; to: 0.42; duration: 450; easing.type: Easing.InOutSine }
      NumberAnimation { target: authPulse; property: "value"; from: 0.42; to: 1; duration: 450; easing.type: Easing.InOutSine }
    }

    SequentialAnimation {
      id: failureShake
      NumberAnimation { target: failureOffset; property: "x"; from: 0; to: -10 * root.uiScale; duration: 45 }
      NumberAnimation { target: failureOffset; property: "x"; to: 10 * root.uiScale; duration: 70 }
      NumberAnimation { target: failureOffset; property: "x"; to: -6 * root.uiScale; duration: 60 }
      NumberAnimation { target: failureOffset; property: "x"; to: 0; duration: 45 }
    }
  }

  component ActionLabel: Item {
    id: actionRoot
    property string label: ""
    property bool active: false
    property bool enabled: true
    signal triggered()
    width: actionText.implicitWidth
    height: actionText.implicitHeight

    Text {
      id: actionText
      text: actionRoot.label
      color: actionRoot.active || actionMouse.containsMouse ? root.foreground : root.muted
      font.family: Style.font.family
      font.pixelSize: 11 * root.uiScale
      font.weight: actionRoot.active ? Font.Bold : Font.Normal
      font.letterSpacing: 3 * root.uiScale
      Behavior on color { ColorAnimation { duration: 140 } }
    }

    MouseArea {
      id: actionMouse
      anchors.fill: parent
      hoverEnabled: true
      enabled: actionRoot.enabled
      cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
      onClicked: actionRoot.triggered()
    }
  }

  component TransportButton: Item {
    id: button
    property string glyph: ""
    property bool primary: false
    property bool interactive: true
    readonly property bool lit: button.interactive || root.previewMode
    signal triggered()
    width: (button.primary ? 44 : 40) * root.uiScale
    height: width

    Rectangle {
      anchors.fill: parent
      radius: width / 2
      color: root.alphaColor(root.foreground, button.lit
        ? (buttonMouse.containsMouse ? 0.18 : (button.primary ? 0.12 : 0.06))
        : 0.03)
      border.width: Math.max(1, root.uiScale)
      border.color: root.alphaColor(root.foreground, button.lit
        ? (buttonMouse.containsMouse ? 0.6 : (button.primary ? 0.42 : 0.24))
        : 0.1)
      Behavior on color { ColorAnimation { duration: 140 } }
      Behavior on border.color { ColorAnimation { duration: 140 } }
    }

    Text {
      anchors.centerIn: parent
      text: button.glyph
      color: button.lit
        ? (button.primary
            ? root.foreground
            : (buttonMouse.containsMouse ? root.foreground : root.alphaColor(root.foreground, 0.8)))
        : root.alphaColor(root.foreground, 0.25)
      font.family: Style.font.family
      font.pixelSize: (button.primary ? 24 : 19) * root.uiScale
      horizontalAlignment: Text.AlignHCenter
      verticalAlignment: Text.AlignVCenter
      Behavior on color { ColorAnimation { duration: 140 } }
    }

    MouseArea {
      id: buttonMouse
      anchors.fill: parent
      hoverEnabled: true
      enabled: button.interactive
      cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
      onClicked: button.triggered()
    }
  }
}
