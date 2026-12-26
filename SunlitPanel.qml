import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// What the popup shows.
Column {
  id: root

  property var bar: null
  property var service: null
  readonly property var monitors: service ? service.monitors : []
  readonly property string mode: service ? service.mode : ""

  spacing: Style.space(12)

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function number(value) { return Commons.I18n.formatNumber(value) }

  function clock(minutes) {
    if (minutes < 0) return "–"
    return Qt.locale(Commons.I18n.formatLocale).toString(new Date(2000, 0, 1, Math.floor(minutes / 60), minutes % 60), "HH:mm")
  }

  component Label: Text {
    textFormat: Text.PlainText
    color: Commons.Color.popups.text
    font.family: Style.font.family
    font.pixelSize: Style.font.body
  }

  Row {
    id: modes
    width: parent.width
    spacing: Style.space(8)
    Repeater {
      model: [
        { id: "auto", icon: "󰖜" },
        { id: "night", icon: "󰖔" },
        { id: "day", icon: "󰖨" }
      ]
      Button {
        required property var modelData
        width: (modes.width - modes.spacing * 2) / 3
        text: strings.t("button." + modelData.id)
        iconText: modelData.icon
        bordered: true
        selected: root.mode === modelData.id
        foreground: Commons.Color.popups.text
        onClicked: if (root.service) root.service.setMode(modelData.id)
      }
    }
  }

  Label {
    visible: root.mode === "custom"
    anchors.horizontalCenter: parent.horizontalCenter
    text: "● " + strings.t("mode.custom")
    color: Commons.Color.accent
    font.pixelSize: Style.font.caption
  }

  Column {
    width: parent.width
    spacing: Style.space(3)
    Label {
      text: !root.service ? "" : !root.service.located ? strings.t("location.unknown")
        : strings.t("sun.status").arg(root.number(Math.round(root.service.altitude))).arg(root.number(root.service.autoTarget))
      width: parent.width
      wrapMode: Text.WordWrap
    }
    Label {
      opacity: 0.7
      font.pixelSize: Style.font.caption
      visible: root.service !== null && root.service.located
      text: visible ? "↑ " + strings.t("sun.rise").arg(root.clock(root.service.sun.rise)) + "     ↓ " + strings.t("sun.set").arg(root.clock(root.service.sun.set)) : ""
    }
  }

  PanelSeparator { width: parent.width }

  Label {
    visible: root.monitors.length === 0
    opacity: 0.7
    width: parent.width
    wrapMode: Text.WordWrap
    text: !root.service || !root.service.scanned ? strings.t("monitors.searching")
      : strings.t(root.service.ddcutilMissing ? "monitors.ddcutil" : "monitors.none")
  }

  // Bound to the count: rebuilding the rows on every change would cut a drag short.
  Repeater {
    model: root.monitors.length
    Column {
      id: monitorRow
      required property int index
      readonly property var monitor: root.monitors[index] || ({ key: "", percent: 0 })
      width: root.width
      spacing: Style.space(2)

      Item {
        width: parent.width
        height: percentLabel.implicitHeight
        Label {
          width: parent.width - percentLabel.width - Style.space(8)
          elide: Text.ElideRight
          text: monitorRow.monitor.key
          opacity: 0.85
        }
        Label {
          id: percentLabel
          anchors.right: parent.right
          text: strings.t("percent").arg(root.number(monitorRow.monitor.percent))
          color: Commons.Color.accent
          font.bold: true
        }
      }
      PanelSlider {
        width: parent.width
        bar: root.bar
        minimum: 0
        maximum: 100
        integer: true
        value: monitorRow.monitor.percent
        fillColor: Commons.Color.accent
        knobColor: Commons.Color.accent
        trackColor: Qt.alpha(Commons.Color.popups.text, 0.2)
        onMoved: function(value) { root.service.setPercent(monitorRow.index, value) }
        WheelHandler {
          onWheel: function(event) {
            root.service.setPercent(monitorRow.index, monitorRow.monitor.percent + (event.angleDelta.y > 0 ? 3 : -3))
          }
        }
      }
    }
  }

  PanelSeparator { width: parent.width }

  Column {
    width: parent.width
    spacing: Style.space(6)
    Label { text: strings.t("minimum"); opacity: 0.7; font.pixelSize: Style.font.caption }
    ButtonGroup {
      options: ["0", "5", "10", "15", "20", "30"]
      value: root.service ? String(root.service.minBrightness) : ""
      foreground: Commons.Color.popups.text
      fontSize: Style.font.caption
      focusable: false
      spacing: Style.space(4)
      onChanged: function(value) { root.service.setFloor(Number(value)) }
    }
  }
}
