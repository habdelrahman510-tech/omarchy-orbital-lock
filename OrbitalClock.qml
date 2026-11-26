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
  property real authBoost: 0
  property bool reducedMotion: false
  property bool failurePulse: true
  property int failurePulseToken: 0
  property real shatterPhase: 0
  property bool rimPulse: true
  property color accent: "white"

  readonly property real rimBreath: 0.5 + 0.5 * Math.sin(
    (currentTime.getSeconds() + currentTime.getMilliseconds() / 1000) * Math.PI / 6
  )

  onFailurePulseTokenChanged: {
    if (failurePulse && !reducedMotion) shatterAnimation.restart()
  }

  readonly property real u: width / 960
  readonly property real minuteRadius: 305 * u
  readonly property real secondRadius: 445 * u
  readonly property real minuteRotation: ClockMath.visibleEdgeRotation(ClockMath.minuteAngle(currentTime)) - authBoost * 0.45
  readonly property real secondRotation: ClockMath.visibleEdgeRotation(ClockMath.secondAngle(currentTime)) - authBoost

  function alphaColor(colorValue, opacity) {
    return Qt.rgba(colorValue.r, colorValue.g, colorValue.b, opacity)
  }

  NumberAnimation {
    id: authenticationSpin
    target: root
    property: "authBoost"
    from: 0
    to: 360
    duration: 850
    loops: Animation.Infinite
    running: root.authenticating
    easing.type: Easing.InOutSine
    onStopped: root.authBoost = 0
  }

  // Thin accent rim that breathes with the orbit phase. It sits behind the
  // clock and only uses theme colours; reduced motion makes it static.
  Rectangle {
    anchors.centerIn: parent
    width: root.minuteRadius * 2
    height: width
    radius: width / 2
    color: "transparent"
    border.width: Math.max(1, 1.5 * root.u)
    border.color: root.accent
    opacity: root.rimPulse ? 0.1 + root.rimBreath * 0.22 : 0
  }

  // One-shot ripple along the visible edge of the orbit on a bad key. It is a
  // single expanding ring from the same centre as the rings, not a per-frame
  // particle system, so it costs nothing once it has finished.
  Rectangle {
    anchors.centerIn: parent
    width: root.minuteRadius * 2 * (0.9 + root.shatterPhase * 0.34)
    height: width
    radius: width / 2
    color: "transparent"
    border.width: Math.max(1, 3 * root.u * (1 - root.shatterPhase * 0.7))
    border.color: root.foreground
    opacity: root.shatterPhase > 0 && root.shatterPhase < 1 ? (1 - root.shatterPhase) * 0.55 : 0
  }

  NumberAnimation {
    id: shatterAnimation
    target: root
    property: "shatterPhase"
    from: 0
    to: 1
    duration: 620
    easing.type: Easing.OutCubic
    onStopped: root.shatterPhase = 0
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
    visible: root.showMinuteMotion && !root.reducedMotion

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
        width: 3 * root.u
        height: width
        radius: width / 2
        color: root.foreground
        opacity: Math.max(0, 0.4 - index * 0.075) * minuteMotion.dim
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
