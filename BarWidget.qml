import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "io.github.hakanyilmazzz.sunlit"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property var service: bar?.shell?.firstPartyServiceFor("io.github.hakanyilmazzz.sunlit") ?? null
  readonly property var monitors: service ? service.monitors : []
  readonly property string mode: service ? service.mode : ""

  property bool popupOpen: false
  function close() { popupOpen = false }
  function open() {
    if (service) { service.now = new Date(); service.scan() }
    popupOpen = true
  }

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // The tooltip may render markup, and monitor names come from the hardware.
  function tooltip() {
    var lines = [mode ? strings.t("mode." + mode) : "Sunlit"]
    for (var i = 0; i < monitors.length; i++)
      lines.push(monitors[i].key.replace(/[<>&]/g, "") + ": " + strings.t("percent").arg(Commons.I18n.formatNumber(monitors[i].percent)))
    return lines.join("\n")
  }

  Connections {
    target: root.service
    ignoreUnknownSignals: true
    function onPopupRequested(screenName) {
      var screen = root.QsWindow.window ? root.QsWindow.window.screen : null
      if (!screen || screen.name !== screenName) return
      if (root.popupOpen) root.close()
      else root.open()
    }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.mode === "night" ? "󰖔" : "󰖨"
    dimmed: root.monitors.length === 0
    tooltipText: root.popupOpen ? "" : root.tooltip()
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.MiddleButton) { if (root.service) root.service.setMode("auto") }
      else if (root.popupOpen) root.close()
      else root.open()
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(350))
    contentHeight: popup.fittedContentHeight(panel.implicitHeight)

    SunlitPanel {
      id: panel
      width: parent.width
      bar: root.bar
      service: root.service
    }
  }
}
