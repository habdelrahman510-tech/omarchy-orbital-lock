import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import "Config.js" as PluginConfig

PanelWindow {
  id: settingsWindow

  property var draft: ({})
  property var persisted: ({})
  property string wallpaperUrl: ""
  property string configPath: ""
  property string statusMessage: ""

  signal closeRequested()
  signal saveRequested(var settings)

  visible: false
  anchors {
    left: true
    right: true
    top: true
    bottom: true
  }
  color: Qt.rgba(0, 0, 0, 0.78)
  WlrLayershell.namespace: "omarchy-lock-settings"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
  exclusionMode: ExclusionMode.Ignore

  function load() {
    draft = PluginConfig.normalize(persisted)
    statusMessage = ""
  }

  function setKey(key, value) {
    draft = PluginConfig.withValue(draft, key, value)
  }

  function cyclePillStyle() {
    var styles = ["pill", "rounded", "square"]
    var index = styles.indexOf(String(draft.pillStyle))
    setKey("pillStyle", styles[(index + 1) % styles.length])
  }

  onVisibleChanged: if (visible) load()

  Rectangle {
    id: panel
    width: Math.min(1180, parent.width * 0.94)
    height: Math.min(800, parent.height * 0.92)
    anchors.centerIn: parent
    radius: 20
    color: Color.background
    border.width: 1
    border.color: Qt.rgba(Color.foreground.r, Color.foreground.g, Color.foreground.b, 0.16)
    focus: true

    Keys.onPressed: function(event) {
      if (event.key === Qt.Key_Escape) {
        settingsWindow.closeRequested()
        event.accepted = true
      }
    }

    Column {
      anchors.fill: parent
      anchors.margins: 26
      spacing: 18

      Row {
        width: parent.width
        height: 34
        spacing: 16

        Text {
          width: 260
          anchors.verticalCenter: parent.verticalCenter
          text: "ORBITAL LOCK · SETTINGS"
          color: Color.foreground
          font.family: Style.font.family
          font.pixelSize: 18
          font.weight: Font.Bold
          font.letterSpacing: 3
        }

        Text {
          width: parent.width - 260
          anchors.verticalCenter: parent.verticalCenter
          horizontalAlignment: Text.AlignRight
          text: settingsWindow.statusMessage
          color: Qt.rgba(Color.foreground.r, Color.foreground.g, Color.foreground.b, 0.6)
          font.family: Style.font.family
          font.pixelSize: 11
        }
      }

      Row {
        width: parent.width
        height: panel.height - 100
        spacing: 24

        Item {
          width: (parent.width - 24) * 0.6
          height: parent.height

          Rectangle {
            id: viewport
            width: parent.width
            height: width * 9 / 16
            anchors.centerIn: parent
            radius: 10
            clip: true
            color: "black"
            border.width: 1
            border.color: Qt.rgba(Color.foreground.r, Color.foreground.g, Color.foreground.b, 0.2)

            LockView {
              anchors.fill: parent
              settings: settingsWindow.draft
              previewMode: true
              inputEnabled: false
              loadBackground: settingsWindow.visible
              wallpaperUrl: settingsWindow.wallpaperUrl
              passwordPamConfigured: true
              fingerprintConfigured: false
              fido2Configured: false
              faceConfigured: false
            }
          }
        }

        Flickable {
          width: (parent.width - 24) * 0.4
          height: parent.height
          clip: true
          contentWidth: width
          contentHeight: controlColumn.implicitHeight

          Column {
            id: controlColumn
            width: parent.width
            spacing: 8

            ToggleRow { label: "Glass sheen"; settingKey: "glassPill" }
            ToggleRow { label: "Focus glow"; settingKey: "focusGlow" }
            ToggleRow { label: "Auth method row"; settingKey: "showAuthMethods" }
            ToggleRow { label: "Password peek (Ctrl+E)"; settingKey: "showPeekPassword" }
            ToggleRow { label: "Failure sound"; settingKey: "failureSound" }
            ToggleRow { label: "Failure ripple"; settingKey: "failurePulse" }
            ToggleRow { label: "Desktop crossfade"; settingKey: "crossfade" }
            ToggleRow { label: "Accent rim pulse"; settingKey: "liveRim" }
            ToggleRow { label: "Wallpaper parallax"; settingKey: "parallax" }
            ToggleRow { label: "Reduce motion"; settingKey: "reducedMotion" }

            ControlRow {
              label: "Pill style"
              valueLabel: String(settingsWindow.draft.pillStyle).toUpperCase()
              onClicked: settingsWindow.cyclePillStyle()
            }

            ControlRow {
              label: "Pill opacity"
              valueLabel: Number(settingsWindow.draft.pillOpacity).toFixed(2)
              onClicked: settingsWindow.setKey("pillOpacity", Math.min(0.85, Number(settingsWindow.draft.pillOpacity) + 0.05 > 0.8 ? 0.05 : Number(settingsWindow.draft.pillOpacity) + 0.05))
            }

            ControlRow {
              label: "Sound file"
              valueLabel: String(settingsWindow.draft.failureSoundPath || "").length > 0 ? "CUSTOM" : "SYSTEM DEFAULT"
              onClicked: settingsWindow.setKey("failureSoundPath", String(settingsWindow.draft.failureSoundPath || "").length > 0 ? "" : "/usr/share/sounds/freedesktop/stereo/bell.oga")
            }

            Row {
              width: parent.width
              spacing: 10

              ActionButton {
                label: "SAVE"
                primary: true
                onClicked: settingsWindow.saveRequested(settingsWindow.draft)
              }

              ActionButton {
                label: "CLOSE"
                onClicked: settingsWindow.closeRequested()
              }
            }
          }
        }
      }
    }

  }

  component ToggleRow: Row {
    id: toggleRow
    required property string label
    required property string settingKey
    width: parent.width
    height: 34
    spacing: 10

    Text {
      width: parent.width - 74
      anchors.verticalCenter: parent.verticalCenter
      text: toggleRow.label
      color: Color.foreground
      font.family: Style.font.family
      font.pixelSize: 12
      elide: Text.ElideRight
    }

    Rectangle {
      width: 64
      height: 24
      anchors.verticalCenter: parent.verticalCenter
      radius: 12
      color: settingsWindow.draft[toggleRow.settingKey]
        ? Color.accent
        : Qt.rgba(Color.foreground.r, Color.foreground.g, Color.foreground.b, 0.14)

      Text {
        anchors.centerIn: parent
        text: settingsWindow.draft[toggleRow.settingKey] ? "ON" : "OFF"
        color: Color.background
        font.family: Style.font.family
        font.pixelSize: 10
        font.weight: Font.Bold
      }

      MouseArea {
        anchors.fill: parent
        onClicked: settingsWindow.setKey(toggleRow.settingKey, !settingsWindow.draft[toggleRow.settingKey])
      }
    }
  }

  component ControlRow: Row {
    id: controlRow
    required property string label
    required property string valueLabel
    signal clicked()
    width: parent.width
    height: 34
    spacing: 10

    Text {
      width: parent.width - 74
      anchors.verticalCenter: parent.verticalCenter
      text: controlRow.label
      color: Color.foreground
      font.family: Style.font.family
      font.pixelSize: 12
    }

    Rectangle {
      width: 64
      height: 24
      anchors.verticalCenter: parent.verticalCenter
      radius: 6
      color: Qt.rgba(Color.foreground.r, Color.foreground.g, Color.foreground.b, 0.12)

      Text {
        anchors.centerIn: parent
        text: controlRow.valueLabel
        color: Color.foreground
        font.family: Style.font.family
        font.pixelSize: 9
        elide: Text.ElideRight
      }

      MouseArea {
        anchors.fill: parent
        onClicked: controlRow.clicked()
      }
    }
  }

  component ActionButton: Rectangle {
    id: actionButton
    required property string label
    property bool primary: false
    signal clicked()
    width: 110
    height: 34
    radius: 8
    color: actionButton.primary ? Color.accent : Qt.rgba(Color.foreground.r, Color.foreground.g, Color.foreground.b, 0.12)

    Text {
      anchors.centerIn: parent
      text: actionButton.label
      color: actionButton.primary ? Color.background : Color.foreground
      font.family: Style.font.family
      font.pixelSize: 11
      font.weight: Font.Bold
      font.letterSpacing: 1
    }

    MouseArea {
      anchors.fill: parent
      onClicked: actionButton.clicked()
    }
  }
}
