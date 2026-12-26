import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "Solar.js" as Solar

// Modes, fading, settings and DDC/CI writes. The bar is drawn once per monitor;
// this service exists once.
Item {
  id: root

  property var shell: null
  readonly property string settingsPath: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/sunlit/settings.json"

  // Set by the user, or null to use the time zone's main city.
  property var customLocation: null  // {lat, lon}
  property var zoneLocation: null    // {lat, lon, name}
  readonly property var location: customLocation || zoneLocation
  readonly property bool located: location !== null
  property int minBrightness: 10
  property string mode: "auto"  // auto | night | day | custom
  property var customValues: ({})

  // [{key, bus, connector, max, percent}]
  property var monitors: []
  property int target: -1  // of the current or last fade
  property bool settingsReady: false
  property bool scanned: false
  property bool ddcutilMissing: false
  property bool applied: false
  property date now: new Date()

  readonly property var place: ({
    lat: located ? location.lat : 0, lon: located ? location.lon : 0, tz: -now.getTimezoneOffset() / 60
  })
  readonly property real altitude: Solar.altitude({
    year: now.getFullYear(), month: now.getMonth() + 1, day: now.getDate(),
    hour: now.getHours(), minute: now.getMinutes(), second: now.getSeconds()
  }, place)
  readonly property int autoTarget: Solar.brightness(altitude, minBrightness)
  readonly property string dayKey: now.getFullYear() + "-" + (now.getMonth() + 1) + "-" + now.getDate()
  readonly property var sun: {
    var d = dayKey.split("-").map(Number)
    return Solar.sunTimes(d[0], d[1], d[2], place)
  }
  readonly property int average: {
    if (!monitors.length) return 0
    var sum = 0
    for (var i = 0; i < monitors.length; i++) sum += monitors[i].percent
    return Math.round(sum / monitors.length)
  }

  signal popupRequested(string screenName)

  function clamp(v, low, high) { return Math.max(low, Math.min(high, v)) }

  function modeTarget() {
    return mode === "auto" ? autoTarget : mode === "night" ? minBrightness : 100
  }

  // ---- modes ----

  function setMode(value) {
    if (["auto", "night", "day"].indexOf(value) === -1) return
    now = new Date()
    mode = value
    fadeToMode()
    save.restart()
  }

  // Without a location the sun mode leaves the monitors alone.
  function fadeToMode() {
    if (mode === "auto" && !located) { fade.stop(); return }
    target = modeTarget()
    fade.start()
  }

  function setLocation(value) {
    customLocation = value
    if (applied && mode === "auto") fadeToMode()
    save.restart()
  }

  function setFloor(value) {
    minBrightness = clamp(Math.round(value), 0, 50)
    if (mode === "auto" || mode === "night") fadeToMode()
    save.restart()
  }

  // A manual change stops the fade and switches to the custom mode.
  function setPercent(index, value) {
    if (index < 0 || index >= monitors.length) return
    fade.stop()
    target = -1
    var list = monitors.slice()
    list[index] = Object.assign({}, list[index], { percent: clamp(Math.round(value), 0, 100) })
    if (list[index].percent !== monitors[index].percent) write(list[index])
    monitors = list
    mode = "custom"
    var values = Object.assign({}, customValues)
    for (var i = 0; i < list.length; i++) values[list[i].key] = list[i].percent
    customValues = values
    save.restart()
  }

  function applyMode() {
    if (mode !== "custom") {
      fadeToMode()
      return
    }
    target = -1
    monitors = monitors.map(function(m) {
      var saved = customValues[m.key]
      if (typeof saved !== "number" || saved === m.percent) return m
      var next = Object.assign({}, m, { percent: clamp(saved, 0, 100) })
      write(next)
      return next
    })
  }

  Timer {
    id: fade
    interval: 100
    repeat: true
    onTriggered: {
      var moved = false
      var list = root.monitors.map(function(m) {
        if (m.percent === root.target) return m
        moved = true
        var step = m.percent < root.target ? Math.min(m.percent + 3, root.target) : Math.max(m.percent - 3, root.target)
        var next = Object.assign({}, m, { percent: step })
        root.write(next)
        return next
      })
      if (moved) root.monitors = list
      else stop()
    }
  }

  Timer {
    interval: 60000
    running: true
    repeat: true
    onTriggered: {
      root.now = new Date()
      if (root.applied && root.mode === "auto" && root.target !== root.autoTarget) root.fadeToMode()
    }
  }

  // ---- hardware ----

  // One write at a time per monitor; of those that arrive meanwhile, only the last is written.
  property var writers: ({})

  function write(monitor) {
    var writer = writers[monitor.bus]
    if (!writer) {
      writer = writerComponent.createObject(root, { bus: monitor.bus })
      writers[monitor.bus] = writer
    }
    writer.push(Math.round(monitor.percent * monitor.max / 100))
  }

  function writing() {
    for (var bus in writers) if (writers[bus].running || writers[bus].pending >= 0) return true
    return false
  }

  Component {
    id: writerComponent
    Process {
      id: writer
      property string bus: ""
      property int pending: -1
      function push(raw) {
        pending = raw
        if (!running) next()
      }
      function next() {
        if (pending < 0) return
        command = ["timeout", "10", "ddcutil", "--bus", bus, "--skip-ddc-checks", "--noverify", "setvcp", "10", String(pending)]
        pending = -1
        running = true
      }
      onExited: function(code) {
        if (code !== 0) console.warn("sunlit: writing to bus " + bus + " failed with code " + code)
        Qt.callLater(next)
      }
    }
  }

  function scan() {
    if (!scanner.running) scanner.running = true
    if (!locator.running) locator.running = true
  }

  function scriptPath(name) { return decodeURIComponent(Qt.resolvedUrl(name).toString().replace(/^file:\/\//, "")) }

  Process {
    id: locator
    command: ["bash", root.scriptPath("location.sh")]
    stdout: StdioCollector {
      onStreamFinished: {
        var f = text.trim().split("\t")
        var next = f.length === 3 && root.validLocation(Number(f[0]), Number(f[1])) ? { lat: Number(f[0]), lon: Number(f[1]), name: f[2] } : null
        if (JSON.stringify(next) === JSON.stringify(root.zoneLocation)) return
        root.zoneLocation = next
        if (root.applied && root.mode === "auto") root.fadeToMode()
      }
    }
  }

  function validLocation(lat, lon) {
    return typeof lat === "number" && typeof lon === "number" && Math.abs(lat) <= 90 && Math.abs(lon) <= 180
  }

  Process {
    id: scanner
    command: ["timeout", "20", "bash", root.scriptPath("scan.sh")]
    stdout: StdioCollector { onStreamFinished: root.onScanned(text) }
  }

  function onScanned(text) {
    scanned = true
    ddcutilMissing = text.trim() === "missing"
    // Values written while the scan ran are newer than the ones it read.
    var busy = fade.running || writing()
    var seen = {}, list = []
    var lines = text.split("\n")
    for (var i = 0; i < lines.length; i++) {
      var f = lines[i].split("\t")
      if (f.length !== 5) continue
      var name = f[2].trim() || f[1]
      seen[name] = (seen[name] || 0) + 1
      var max = Number(f[4])
      var item = {
        key: seen[name] > 1 ? name + " #" + seen[name] : name,
        bus: f[0], connector: f[1], max: max,
        percent: clamp(Math.round(Number(f[3]) * 100 / max), 0, 100)
      }
      if (busy) for (var j = 0; j < monitors.length; j++)
        if (monitors[j].bus === item.bus) item.percent = monitors[j].percent
      list.push(item)
    }
    var before = monitors.map(function(m) { return m.key }).join("\n")
    var changed = list.map(function(m) { return m.key }).join("\n") !== before
    monitors = list
    if (settingsReady && list.length && (changed || !applied)) {
      applied = true
      applyMode()
    }
  }

  Connections {
    target: Quickshell
    function onScreensChanged() { rescan.restart() }
  }
  Timer { id: rescan; interval: 3000; onTriggered: root.scan() }

  // ---- settings ----

  FileView {
    id: file
    path: root.settingsPath
    atomicWrites: true
    printErrors: false
    onLoaded: {
      if (root.settingsReady) return
      try {
        var s = JSON.parse(text())
        if (s.location && root.validLocation(s.location.lat, s.location.lon)) root.customLocation = { lat: s.location.lat, lon: s.location.lon }
        if (typeof s.min_brightness === "number") root.minBrightness = root.clamp(s.min_brightness, 0, 50)
        if (["auto", "night", "day", "custom"].indexOf(s.mode) !== -1) root.mode = s.mode
        if (s.custom_values && typeof s.custom_values === "object") root.customValues = s.custom_values
      } catch (e) {
        console.warn("sunlit: could not read the settings file, using the defaults")
      }
      root.settingsReady = true
      root.scan()
    }
    onLoadFailed: { root.settingsReady = true; root.scan() }
  }

  Timer {
    id: save
    interval: 600
    onTriggered: if (guard.running) restart(); else guard.running = true
  }

  // The settings can hold a location: they are written only once the directory
  // and the file are closed to other users.
  Process {
    id: guard
    command: ["bash", root.scriptPath("secure.sh"), root.settingsPath, "create"]
    onExited: function(code) {
      if (code !== 0) {
        console.warn("sunlit: could not make the settings private, not saving them")
        return
      }
      file.setText(JSON.stringify({
        location: root.customLocation,
        min_brightness: root.minBrightness, mode: root.mode, custom_values: root.customValues
      }, null, 2) + "\n")
    }
  }

  // Settings saved by an earlier version are tightened at startup.
  Process {
    command: ["bash", root.scriptPath("secure.sh"), root.settingsPath]
    running: true
  }

  IpcHandler {
    target: "sunlit"
    function mode(value: string): void { root.setMode(value) }
    function set(connector: string, percent: int): void {
      for (var i = 0; i < root.monitors.length; i++)
        if (root.monitors[i].connector === connector) root.setPercent(i, percent)
    }
    function location(lat: real, lon: real): string {
      if (!root.validLocation(lat, lon)) return "Latitude must be -90 to 90 and longitude -180 to 180"
      root.setLocation({ lat: lat, lon: lon })
      return "ok"
    }
    function autoLocation(): void { root.setLocation(null) }
    function popup(): void { root.popupRequested(Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "") }
    function status(): string {
      return JSON.stringify({
        mode: root.mode, location: root.location, floor: root.minBrightness, altitude: Number(root.altitude.toFixed(2)),
        auto: root.autoTarget, sun: root.sun, fading: fade.running, monitors: root.monitors
      })
    }
  }
}
