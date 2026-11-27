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
  property bool reducedMotion: false

  // Input feedback. Tokens are bumped by the lock view; the clock never reads
  // or stores credentials, it only reacts to the fact that input happened.
  property int inputPulseToken: 0
  property int submitPulseToken: 0
  property int failurePulseToken: 0
  property real inputKick: 0
  property real tickEnergy: 0
  property real submitRing: 0
  property real authRamp: 0
  property real authPhase: 0

  readonly property real u: width / 960
  readonly property real minuteRadius: 305 * u
  readonly property real secondRadius: 445 * u
  readonly property real minuteRotation: ClockMath.visibleEdgeRotation(ClockMath.minuteAngle(currentTime)) - authPhase * 0.45 - inputKick * 0.35
  readonly property real secondRotation: ClockMath.visibleEdgeRotation(ClockMath.secondAngle(currentTime)) - authPhase - inputKick

  function alphaColor(colorValue, opacity) {
    return Qt.rgba(colorValue.r, colorValue.g, colorValue.b, opacity)
  }

  // Authentication is a ramp, not an endless spin. The timer keeps advancing
  // while the ramp decays so the rings coast to a stop instead of snapping.
  onAuthenticatingChanged: {
    if (root.reducedMotion) {
      root.authRamp = 0
      return
    }
    if (root.authenticating) {
      authRampDown.stop()
      authRampUp.restart()
    } else {
      authRampUp.stop()
      authRampDown.restart()
    }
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
    running: root.authenticating || root.authRamp > 0.001
    onTriggered: {
      if (root.reducedMotion) return
      var speed = 0.28 + root.authRamp
      root.authPhase = (root.authPhase + speed) % 360
    }
  }

  onInputPulseTokenChanged: {
    if (root.reducedMotion || root.inputPulseToken === 0) return
    inputKickAnimation.stop()
    energyDown.stop()
    root.inputKick = 1.8
    root.tickEnergy = 1
    inputKickAnimation.restart()
    energyDown.restart()
  }

  // Same 120 / 260 / 320 cadence as the pill rebound. Every step stays
  // positive: the comet always surges forward and glides home, never reverses.
  SequentialAnimation {
    id: inputKickAnimation

    NumberAnimation {
      target: root
      property: "inputKick"
      to: 0.7
      duration: 120
      easing.type: Easing.OutCubic
    }
    NumberAnimation {
      target: root
      property: "inputKick"
      to: 0.22
      duration: 260
      easing.type: Easing.OutSine
    }
    NumberAnimation {
      target: root
      property: "inputKick"
      to: 0
      duration: 320
      easing.type: Easing.OutSine
    }
  }

  SequentialAnimation {
    id: energyDown

    NumberAnimation {
      target: root
      property: "tickEnergy"
      to: 0.7
      duration: 120
      easing.type: Easing.OutCubic
    }
    NumberAnimation {
      target: root
      property: "tickEnergy"
      to: 0.3
      duration: 260
      easing.type: Easing.OutSine
    }
    NumberAnimation {
      target: root
      property: "tickEnergy"
      to: 0
      duration: 320
      easing.type: Easing.OutSine
    }
  }

  onSubmitPulseTokenChanged: {
    if (root.reducedMotion || root.submitPulseToken === 0) return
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
    if (root.reducedMotion || root.failurePulseToken === 0) return
    inputKickAnimation.stop()
    failKickAnimation.stop()
    root.inputKick = 2.4
    root.tickEnergy = 1
    failKickAnimation.restart()
    energyDown.restart()
  }

  // A failed key gets the same forward surge, just with more weight to it.
  SequentialAnimation {
    id: failKickAnimation

    NumberAnimation {
      target: root
      property: "inputKick"
      to: 1
      duration: 120
      easing.type: Easing.OutCubic
    }
    NumberAnimation {
      target: root
      property: "inputKick"
      to: 0.35
      duration: 260
      easing.type: Easing.OutSine
    }
    NumberAnimation {
      target: root
      property: "inputKick"
      to: 0
      duration: 320
      easing.type: Easing.OutSine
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

    readonly property real cometAngle: ClockMath.minuteCometAngle(root.currentTime) + root.inputKick
    readonly property real satelliteAngle: ClockMath.minuteSatelliteAngle(root.currentTime) + root.inputKick * 0.6
    readonly property real direction: ClockMath.minuteCometDirection(root.currentTime)
    readonly property real dim: root.authenticating ? 0.55 : 1

    Repeater {
      model: 7

      delegate: Rectangle {
        required property int index
        readonly property real angle: minuteMotion.cometAngle - minuteMotion.direction * (index + 1) * 6
        readonly property real extra: index === 5
          ? Math.min(1, root.tickEnergy * 2)
          : (index === 6 ? Math.max(0, root.tickEnergy * 2 - 1) : 0)
        x: minuteMotion.width / 2 + Math.sin(angle * Math.PI / 180) * root.minuteRadius - width / 2
        y: minuteMotion.height / 2 - Math.cos(angle * Math.PI / 180) * root.minuteRadius - height / 2
        width: 3 * root.u * (1 + root.tickEnergy * 0.25)
        height: width
        radius: width / 2
        color: root.foreground
        opacity: index < 5
          ? Math.max(0, 0.4 - index * 0.075) * minuteMotion.dim * (1 + root.tickEnergy * 0.35)
          : 0.22 * extra * minuteMotion.dim
      }
    }

    Rectangle {
      readonly property real angle: minuteMotion.cometAngle
      x: minuteMotion.width / 2 + Math.sin(angle * Math.PI / 180) * root.minuteRadius - width / 2
      y: minuteMotion.height / 2 - Math.cos(angle * Math.PI / 180) * root.minuteRadius - height / 2
      width: 9 * root.u
      height: width
      radius: width / 2
      color: root.foreground
      opacity: 0.92 * minuteMotion.dim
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
      opacity: 0.5 * minuteMotion.dim
    }

    // A detent tick that appears on input and fades as the orbit settles.
    Rectangle {
      readonly property real angle: minuteMotion.cometAngle + minuteMotion.direction * 8
      x: minuteMotion.width / 2 + Math.sin(angle * Math.PI / 180) * root.minuteRadius * 0.94 - width / 2
      y: minuteMotion.height / 2 - Math.cos(angle * Math.PI / 180) * root.minuteRadius * 0.94 - height / 2
      width: 5 * root.u
      height: width
      radius: width / 2
      color: "transparent"
      border.width: Math.max(1, 1.5 * root.u)
      border.color: root.foreground
      opacity: 0.7 * root.tickEnergy * minuteMotion.dim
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
