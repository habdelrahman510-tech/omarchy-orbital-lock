import QtQuick
import "ClockMath.js" as ClockMath

Item {
  id: root

  property var currentTime: new Date()
  property color foreground: "white"
  property color muted: Qt.rgba(1, 1, 1, 0.3)
  property bool showSecondsRing: true
  property bool showMinuteMotion: true
  property bool authenticating: false
  property string hourFormat: "12"

  // Input feedback. Tokens are bumped by the lock view; the clock never reads
  // or stores credentials, it only reacts to the fact that input happened.
  // Glow, emit, submit, and auth motion are always on; reducedMotion is legacy.
  property int inputPulseToken: 0
  property int submitPulseToken: 0
  property int failurePulseToken: 0
  property real inputGlow: 0
  property real emitScale: 0.6
  property real submitRing: 0
  property real authRamp: 0
  property real authPhase: 0
  property bool authCoastEnabled: true

  readonly property real u: width / 960
  readonly property real minuteRadius: 305 * u
  readonly property real secondRadius: 445 * u
  readonly property real minuteRotation: ClockMath.visibleEdgeRotation(ClockMath.minuteAngle(currentTime)) - authPhase * 0.45
  readonly property real secondRotation: ClockMath.visibleEdgeRotation(ClockMath.secondAngle(currentTime)) - authPhase

  function alphaColor(colorValue, opacity) {
    return Qt.rgba(colorValue.r, colorValue.g, colorValue.b, opacity)
  }

  // Authentication is a ramp, not an endless spin. The timer keeps advancing
  // while the ramp decays so the rings coast to a stop instead of snapping.
  // A wrong key clears authCoastEnabled, so the rings hold still instead.
  onAuthenticatingChanged: {
    if (root.authenticating) {
      authRampDown.stop()
      authRampUp.restart()
    } else if (root.authCoastEnabled) {
      authRampUp.stop()
      authRampDown.restart()
    } else {
      authRampUp.stop()
      authRampDown.stop()
      root.authRamp = 0
    }
  }

  onAuthCoastEnabledChanged: {
    if (root.authCoastEnabled) return
    authRampUp.stop()
    authRampDown.stop()
    root.authRamp = 0
  }

  NumberAnimation {
    id: authRampUp
    target: root
    property: "authRamp"
    to: 1
    duration: 350
    easing.type: Easing.OutCubic
  }

  NumberAnimation {
    id: authRampDown
    target: root
    property: "authRamp"
    to: 0
    duration: 520
    easing.type: Easing.InOutSine
  }

  Timer {
    id: authTimer
    interval: 16
    repeat: true
    running: root.authenticating || (root.authCoastEnabled && root.authRamp > 0.001)
    onTriggered: {
      var speed = 0.28 + root.authRamp
      root.authPhase = (root.authPhase + speed) % 360
    }
  }

  onInputPulseTokenChanged: {
    if (root.inputPulseToken === 0) return
    glowPulseAnimation.stop()
    inhaleAnimation.stop()
    root.inputGlow = 1
    root.emitScale = 0.6
    glowPulseAnimation.restart()
  }

  // Glow and emission fire together with the pill rebound. The comet never
  // changes position: only its brightness and the halo around it move.
  ParallelAnimation {
    id: glowPulseAnimation

    NumberAnimation {
      target: root
      property: "inputGlow"
      from: 1
      to: 0
      duration: 700
      easing.type: Easing.OutCubic
    }
    NumberAnimation {
      target: root
      property: "emitScale"
      from: 0.6
      to: 2.2
      duration: 700
      easing.type: Easing.OutCubic
    }
  }

  onSubmitPulseTokenChanged: {
    if (root.submitPulseToken === 0) return
    submitRingAnimation.restart()
  }

  NumberAnimation {
    id: submitRingAnimation
    target: root
    property: "submitRing"
    from: 0
    to: 1
    duration: 300
    easing.type: Easing.OutCubic
    onFinished: root.submitRing = 0
  }

  onFailurePulseTokenChanged: {
    if (root.failurePulseToken === 0) return
    glowPulseAnimation.stop()
    inhaleAnimation.stop()
    root.inputGlow = 1
    root.emitScale = 2.2
    inhaleAnimation.restart()
  }

  // A wrong key draws the halo back into the comet. No authPhase movement:
  // the rings hold still while the comet brightens, then the glow fades.
  ParallelAnimation {
    id: inhaleAnimation

    NumberAnimation {
      target: root
      property: "emitScale"
      from: 2.2
      to: 0.5
      duration: 420
      easing.type: Easing.OutCubic
    }
    NumberAnimation {
      target: root
      property: "inputGlow"
      from: 1
      to: 0
      duration: 700
      easing.type: Easing.OutCubic
    }
  }

  Item {
    id: secondRing
    anchors.centerIn: parent
    width: root.secondRadius * 2
    height: width
    rotation: root.secondRotation
    visible: root.showSecondsRing

    Repeater {
      model: 60

      delegate: Item {
        required property int index
        readonly property real baseAngle: index * 6
        readonly property real radians: (baseAngle - 90) * Math.PI / 180
        readonly property bool major: index % 5 === 0
        readonly property real highlight: Math.max(0, 1 - ClockMath.angularDistance(baseAngle + secondRing.rotation, 0) / 24)
        x: secondRing.width / 2 + Math.cos(radians) * root.secondRadius
        y: secondRing.height / 2 + Math.sin(radians) * root.secondRadius

        Rectangle {
          anchors.centerIn: parent
          width: parent.major ? 2.2 * root.u : 1.2 * root.u
          height: parent.major ? 15 * root.u : 8 * root.u
          radius: width / 2
          rotation: parent.baseAngle
          color: root.foreground
          opacity: parent.major ? 0.28 + parent.highlight * 0.62 : 0.12 + parent.highlight * 0.42
        }

        Text {
          visible: parent.major
          anchors.horizontalCenter: parent.horizontalCenter
          anchors.top: parent.verticalCenter
          anchors.topMargin: 15 * root.u
          text: String(parent.index).padStart(2, "0")
          color: root.foreground
          opacity: 0.24 + parent.highlight * 0.76
          font.pixelSize: 16 * root.u
          font.weight: parent.highlight > 0.55 ? Font.Bold : Font.Normal
          font.letterSpacing: 1.5 * root.u
          rotation: parent.baseAngle
        }
      }
    }
  }

  Item {
    id: minuteRing
    anchors.centerIn: parent
    width: root.minuteRadius * 2
    height: width
    rotation: root.minuteRotation

    Repeater {
      model: 60

      delegate: Item {
        required property int index
        readonly property real baseAngle: index * 6
        readonly property real radians: (baseAngle - 90) * Math.PI / 180
        readonly property bool major: index % 5 === 0
        readonly property real highlight: Math.max(0, 1 - ClockMath.angularDistance(baseAngle + minuteRing.rotation, 0) / 24)
        x: minuteRing.width / 2 + Math.cos(radians) * root.minuteRadius
        y: minuteRing.height / 2 + Math.sin(radians) * root.minuteRadius

        Rectangle {
          anchors.centerIn: parent
          width: parent.major ? 3 * root.u : 1.5 * root.u
          height: parent.major ? 20 * root.u : 11 * root.u
          radius: width / 2
          rotation: parent.baseAngle
          color: root.foreground
          opacity: parent.major ? 0.34 + parent.highlight * 0.66 : 0.15 + parent.highlight * 0.48
        }

        Text {
          visible: parent.major
          anchors.horizontalCenter: parent.horizontalCenter
          anchors.bottom: parent.verticalCenter
          anchors.bottomMargin: 17 * root.u
          text: String(parent.index).padStart(2, "0")
          color: root.foreground
          opacity: 0.3 + parent.highlight * 0.7
          font.pixelSize: 23 * root.u
          font.weight: parent.highlight > 0.55 ? Font.Bold : Font.Normal
          font.letterSpacing: 2 * root.u
          rotation: parent.baseAngle
        }
      }
    }
  }

  // The minute ring rotates only 0.1 degrees per second, so its tick marks
  // read as static. These two riders share its center and sweep across the
  // visible arc and back once a minute, making the minute orbit visibly alive
  // without faking the time.
  Item {
    id: minuteMotion
    anchors.centerIn: parent
    width: root.minuteRadius * 2
    height: width
    visible: root.showMinuteMotion

    readonly property real cometAngle: ClockMath.minuteCometAngle(root.currentTime)
    readonly property real satelliteAngle: ClockMath.minuteSatelliteAngle(root.currentTime)
    readonly property real direction: ClockMath.minuteCometDirection(root.currentTime)
    readonly property real dim: root.authenticating ? 0.55 : 1

    Repeater {
      model: 5

      delegate: Rectangle {
        required property int index
        readonly property real angle: minuteMotion.cometAngle - minuteMotion.direction * (index + 1) * 6
        x: minuteMotion.width / 2 + Math.sin(angle * Math.PI / 180) * root.minuteRadius - width / 2
        y: minuteMotion.height / 2 - Math.cos(angle * Math.PI / 180) * root.minuteRadius - height / 2
        width: 3 * root.u * (1 + root.inputGlow * 0.25)
        height: width
        radius: width / 2
        color: root.foreground
        opacity: Math.max(0, 0.4 - index * 0.075) * minuteMotion.dim * (1 + root.inputGlow * 0.45)
      }
    }

    Rectangle {
      readonly property real angle: minuteMotion.cometAngle
      width: 9 * root.u * root.emitScale
      height: width
      radius: width / 2
      x: minuteMotion.width / 2 + Math.sin(angle * Math.PI / 180) * root.minuteRadius - width / 2
      y: minuteMotion.height / 2 - Math.cos(angle * Math.PI / 180) * root.minuteRadius - height / 2
      color: root.alphaColor(root.foreground, 0.18 * root.inputGlow)
      visible: root.inputGlow > 0.001
    }

    Rectangle {
      id: comet
      readonly property real angle: minuteMotion.cometAngle
      x: minuteMotion.width / 2 + Math.sin(angle * Math.PI / 180) * root.minuteRadius - width / 2
      y: minuteMotion.height / 2 - Math.cos(angle * Math.PI / 180) * root.minuteRadius - height / 2
      width: 9 * root.u * (1 + root.inputGlow * 0.35)
      height: width
      radius: width / 2
      color: root.foreground
      opacity: Math.min(1, 0.92 + root.inputGlow * 0.08) * minuteMotion.dim
    }

    Rectangle {
      readonly property real angle: minuteMotion.satelliteAngle
      x: minuteMotion.width / 2 + Math.sin(angle * Math.PI / 180) * root.minuteRadius * 0.86 - width / 2
      y: minuteMotion.height / 2 - Math.cos(angle * Math.PI / 180) * root.minuteRadius * 0.86 - height / 2
      width: 6 * root.u
      height: width
      radius: width / 2
      color: "transparent"
      border.width: Math.max(1, 1.5 * root.u)
      border.color: root.foreground
      opacity: Math.min(1, 0.5 + root.inputGlow * 0.3) * minuteMotion.dim
    }
  }

  Rectangle {
    anchors.centerIn: parent
    width: root.minuteRadius * (1 + root.submitRing * 0.6)
    height: width
    radius: width / 2
    color: "transparent"
    border.width: Math.max(1, 1.5 * root.u)
    border.color: root.foreground
    opacity: root.submitRing > 0 ? (1 - root.submitRing) * 0.5 : 0
  }

  Text {
    x: parent.width / 2 + 72 * root.u
    anchors.verticalCenter: parent.verticalCenter
    text: ClockMath.hourText(root.currentTime, root.hourFormat)
    color: root.foreground
    font.pixelSize: 118 * root.u
    font.weight: Font.Black
    font.letterSpacing: -7 * root.u
  }

}
