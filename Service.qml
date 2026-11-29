import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "RainModel.js" as RainModel

Item {
  id: root

  property var shell: null
  property var manifest: null

  readonly property string home: Quickshell.env("HOME")
  readonly property string stateDir: home + "/.local/state/omarchy"
  readonly property string modePath: stateDir + "/omarain.json"
  readonly property string weatherPath: home + "/.local/state/omarchy/settings/weather.json"
  readonly property string helper: String(Qt.resolvedUrl("state-io.py")).replace(/^file:\/\//, "")

  function helperCmd(args) {
    return ["/usr/bin/python3", "-I", "-S", root.helper].concat(args)
  }

  property string mode: "auto"
  property string speed: "calm"
  property string look: "theme"
  property string script: "pixels"
  property string resumeMode: "auto"
  property string intensity: "steady"
  property string precip: "rain"
  readonly property string activePrecip: RainModel.activePrecip(mode, resumeMode, weatherCode, precip)
  readonly property bool useGlyphs: RainModel.usesGlyphs(look, script, activePrecip)
  property var weatherCode: null
  property var precipitation: null
  property real windX: 0
  property real tiltX: 0
  property var location: ({ name: "", latitude: null, longitude: null })
  property bool modeLoaded: false
  property bool pendingWeatherRefresh: false
  readonly property bool raining: {
    if (root.mode === "off") return false
    if (root.mode !== "auto") return true
    return RainModel.resolveIntensity("auto", root.weatherCode, 0, root.precipitation) > 0
  }
  property int tiltMisses: 0
  property int configTick: 0
  property int hyprRevision: 0

  function fullscreenOn(screen) {
    var revision = root.hyprRevision
    if (!screen || revision < 0) return false
    var monitor = Hyprland.monitorFor(screen)
    var workspace = monitor ? monitor.activeWorkspace : null
    var ipc = monitor ? monitor.lastIpcObject : null
    var special = ipc ? ipc.specialWorkspace : null
    return !!workspace && !!ipc && RainModel.fullscreenOn(
      Hyprland.toplevels.values,
      workspace.id,
      workspace.hasFullscreen,
      special ? special.name : null,
      { x: ipc.x, y: ipc.y, width: screen.width, height: screen.height }
    )
  }

  function seedFor(screen) {
    var name = String(screen && screen.name ? screen.name : "screen")
    var n = 0
    for (var i = 0; i < name.length; i++) n = (n * 33 + name.charCodeAt(i)) >>> 0
    return n + (screen ? Math.round(screen.width || 0) : 0)
  }

  function fillFor(role, alpha, tint, look) {
    var useLook = look || root.look
    if (useLook === "candy" && tint)
      return Util.alpha(tint, alpha)
    var hex = RainModel.paletteHex(useLook, role)
    if (hex) return Util.alpha(hex, alpha)
    var base = role === "accent" ? Commons.Color.accent : Commons.Color.foreground
    return Util.alpha(base, alpha)
  }

  function bumpConfig() {
    root.configTick++
  }

  function setMode(next) {
    var mode = RainModel.normalizeMode(next)
    if (mode === "off") {
      if (root.mode !== "off") root.resumeMode = root.mode
    } else {
      root.resumeMode = mode
      if (RainModel.isManualIntensity(mode)) root.intensity = mode
    }
    if (mode === root.mode) {
      persistMode()
      return
    }
    root.mode = mode
    root.bumpConfig()
    persistMode()
  }

  function setFollowWeather(follow) {
    var applied = RainModel.applyFollowWeather({
      mode: root.mode,
      intensity: root.intensity,
      resumeMode: root.resumeMode
    }, follow)
    root.intensity = applied.intensity
    root.resumeMode = applied.resumeMode
    if (applied.mode === root.mode) {
      persistMode()
      return
    }
    root.mode = applied.mode
    root.bumpConfig()
    persistMode()
  }

  function setIntensity(next) {
    var applied = RainModel.applyIntensityChoice({
      mode: root.mode,
      intensity: root.intensity,
      resumeMode: root.resumeMode
    }, next)
    var dirty = applied.mode !== root.mode
    root.mode = applied.mode
    root.intensity = applied.intensity
    root.resumeMode = applied.resumeMode
    if (dirty) root.bumpConfig()
    persistMode()
  }

  function syncFromPanel(merged) {
    if (!merged) return
    var mode = RainModel.normalizeMode(merged.mode)
    var speed = RainModel.normalizeSpeed(merged.speed)
    var look = RainModel.normalizeLook(merged.look)
    var script = RainModel.normalizeScript(merged.script)
    var resume = RainModel.normalizeMode(merged.resumeMode)
    var intensity = RainModel.normalizeIntensity(merged.intensity)
    var precip = RainModel.normalizePrecip(merged.precip)
    if (resume === "off") resume = "auto"
    if (mode !== "off") resume = mode
    if (RainModel.isManualIntensity(mode)) intensity = mode
    var dirty = mode !== root.mode || speed !== root.speed || look !== root.look || script !== root.script || precip !== root.precip
    root.mode = mode
    root.speed = speed
    root.look = look
    root.script = script
    root.resumeMode = resume
    root.intensity = intensity
    root.precip = precip
    if (merged.weatherCode != null) root.weatherCode = merged.weatherCode
    if (dirty) root.bumpConfig()
    persistMode()
  }

  function setPrecip(next) {
    var precip = RainModel.normalizePrecip(next)
    if (precip === root.precip) {
      persistMode()
      return
    }
    root.precip = precip
    root.bumpConfig()
    persistMode()
  }

  function setSpeed(next) {
    var speed = RainModel.normalizeSpeed(next)
    if (speed === root.speed) {
      persistMode()
      return
    }
    root.speed = speed
    root.bumpConfig()
    persistMode()
  }

  function setLook(next) {
    var look = RainModel.normalizeLook(next)
    var script = root.script
    if (look === "matrix" && root.look !== "matrix") script = "glyphs"
    var same = look === root.look && script === root.script
    root.look = look
    root.script = script
    if (same) {
      persistMode()
      return
    }
    root.bumpConfig()
    persistMode()
  }

  function setScript(next) {
    var script = RainModel.normalizeScript(next)
    if (script === root.script) {
      persistMode()
      return
    }
    root.script = script
    root.bumpConfig()
    persistMode()
  }

  function applyTilt(raw) {
    var accel = RainModel.parseAccelLine(raw)
    if (!accel) return
    root.tiltX = RainModel.smoothTilt(root.tiltX, RainModel.tiltXFromAccel(accel.x, accel.y, accel.z))
  }

  function persistMode() {
    if (!root.modeLoaded) return
    stateWrite.pending = RainModel.stateFileBody(root.mode, root.weatherCode, root.speed, root.look, root.script, root.resumeMode, root.intensity, root.precip)
    stateWrite.command = root.helperCmd(["write", "omarain.json"])
    stateWrite.running = false
    stateWrite.running = true
  }

  function applyWeather(raw) {
    var detected = RainModel.locationFromLocatePayload(raw)
    if (detected && (root.location.latitude == null || root.location.longitude == null)) {
      root.location = {
        name: root.location.name || detected.name,
        latitude: detected.latitude,
        longitude: detected.longitude
      }
      root.refreshWeather()
      return
    }
    var picked = RainModel.autoWeatherFromPayload(raw)
    var code = picked.weatherCode
    var precip = picked.precipitation
    var windX = RainModel.windXFromPayload(raw)
    var dirty = false
    if (code !== root.weatherCode) {
      root.weatherCode = code
      dirty = true
    }
    if (precip !== root.precipitation) {
      root.precipitation = precip
      dirty = true
    }
    if (windX !== root.windX) {
      root.windX = windX
      dirty = true
    }
    if (!dirty) return
    root.bumpConfig()
    persistMode()
  }

  function refreshWeather() {
    if (forecastProc.running) {
      root.pendingWeatherRefresh = true
      return
    }
    var url = RainModel.forecastUrl(root.location) || RainModel.locateUrl(root.location)
    if (!url || !RainModel.fetchUrlAllowed(url)) return
    forecastProc.command = root.helperCmd(["fetch", "--", url])
    forecastProc.running = true
  }

  function applyStateText(raw) {
    var next = RainModel.parseStateFile(raw)
    if (next.weatherCode != null) root.weatherCode = next.weatherCode
    root.mode = next.mode
    root.speed = next.speed
    root.look = next.look
    root.script = next.script
    root.resumeMode = next.resumeMode
    root.intensity = next.intensity
    root.precip = next.precip
    root.modeLoaded = true
    root.bumpConfig()
  }

  FileView {
    id: modeFile
    path: root.modePath
    preload: false
    blockAllReads: true
    watchChanges: true
    printErrors: false
    onFileChanged: {
      stateRead.running = false
      stateRead.running = true
    }
  }

  FileView {
    id: weatherFile
    path: root.weatherPath
    preload: false
    blockAllReads: true
    watchChanges: true
    printErrors: false
    onFileChanged: {
      weatherRead.running = false
      weatherRead.running = true
    }
  }

  Process {
    id: stateRead
    command: root.helperCmd(["read", "omarain.json"])
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyStateText(String(text || ""))
    }
    onExited: function(code) {
      if (code !== 0) {
        root.modeLoaded = true
        root.bumpConfig()
      }
    }
  }

  Process {
    id: stateWrite
    property string pending: ""
    stdinEnabled: true
    onStarted: {
      write(pending)
      stdinEnabled = false
    }
  }

  Process {
    id: weatherRead
    command: root.helperCmd(["read-weather"])
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root.location = RainModel.parseLocationFile(String(text || ""))
        root.refreshWeather()
      }
    }
    onExited: function(code) {
      if (code === 0) return
      root.location = RainModel.parseLocationFile("")
      root.refreshWeather()
    }
  }

  Process {
    id: forecastProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyWeather(String(text || "").trim())
    }

    onExited: function() {
      if (!root.pendingWeatherRefresh) return
      root.pendingWeatherRefresh = false
      root.refreshWeather()
    }
  }

  Timer {
    interval: 15 * 60 * 1000
    running: true
    repeat: true
    onTriggered: root.refreshWeather()
  }

  Timer {
    interval: 4000
    running: true
    repeat: false
    onTriggered: if (root.weatherCode == null) root.refreshWeather()
  }

  Process {
    id: tiltProc
    command: root.helperCmd(["tilt"])
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var raw = String(text || "").trim()
        if (!raw) {
          root.tiltMisses += 1
          if (root.tiltMisses >= 5) tiltTimer.running = false
          return
        }
        root.tiltMisses = 0
        root.applyTilt(raw)
      }
    }
    onExited: function(code) {
      if (code === 0) return
      root.tiltMisses += 1
      if (root.tiltMisses >= 5) tiltTimer.running = false
    }
  }

  Timer {
    id: tiltTimer
    interval: 120
    running: true
    repeat: true
    onTriggered: if (!tiltProc.running) tiltProc.running = true
  }

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      var name = event ? String(event.name) : ""
      switch (name) {
      case "fullscreen": case "openwindow": case "closewindow": case "movewindowv2":
      case "activewindowv2": case "workspacev2": case "moveworkspacev2":
      case "focusedmonv2": case "activespecial": case "changefloatingmode":
        hyprRefresh.restart()
      }
    }
  }

  Timer {
    id: hyprRefresh
    interval: 100
    onTriggered: {
      Hyprland.refreshToplevels()
      Hyprland.refreshWorkspaces()
      Hyprland.refreshMonitors()
      hyprSettle.restart()
    }
  }

  Timer {
    id: hyprSettle
    interval: 180
    onTriggered: root.hyprRevision++
  }

  Component.onCompleted: {
    stateRead.running = true
    weatherRead.running = true
    hyprRefresh.restart()
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: panel
      required property var modelData

      property var sim: null
      property var live: []
      property int liveN: 0
      property int frame: 0
      property real flashAlpha: 0
      property bool draining: false
      readonly property int liveCap: 512
      readonly property bool underFullscreen: root.fullscreenOn(modelData)

      screen: modelData
      visible: !remapGuard.remapping && !panel.underFullscreen
      color: "transparent"
      updatesEnabled: true
      anchors { top: true; bottom: true; left: true; right: true }

      WlrLayershell.namespace: "vincentritter-omarain"
      WlrLayershell.layer: WlrLayer.Bottom
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      exclusionMode: ExclusionMode.Ignore
      mask: Region {}

      ScreenMoveRemap {
        id: remapGuard
        window: panel
      }

      Connections {
        target: panel.screen
        function onGeometryChanged() { hyprRefresh.restart() }
      }

      function applyConfig() {
        if (!sim) return
        RainModel.configure(sim, {
          mode: root.mode,
          weatherCode: root.weatherCode,
          precipitation: root.precipitation,
          windX: root.windX,
          speed: root.speed,
          look: root.look,
          script: root.script,
          precip: root.precip
        })
      }

      function syncSim() {
        if (!root.modeLoaded) return
        if (width < 8 || height < 8) return
        if (!sim) {
          sim = RainModel.createState(width, height, {
            pixel: 4,
            seed: root.seedFor(modelData),
            mode: root.mode,
            weatherCode: root.weatherCode,
            precipitation: root.precipitation,
            windX: root.windX,
            speed: root.speed,
            look: root.look,
            script: root.script,
            precip: root.precip
          })
          return
        }
        if (sim.width !== width || sim.height !== height)
          RainModel.resize(sim, width, height)
        applyConfig()
      }

      onWidthChanged: syncSim()
      onHeightChanged: syncSim()
      Component.onCompleted: syncSim()

      Connections {
        target: root
        function onModeLoadedChanged() { panel.syncSim() }
        function onConfigTickChanged() { panel.syncSim() }
        function onModeChanged() { panel.syncSim() }
        function onSpeedChanged() { panel.syncSim() }
        function onLookChanged() { panel.syncSim() }
        function onScriptChanged() { panel.syncSim() }
        function onPrecipChanged() { panel.syncSim() }
      }

      FrameAnimation {
        running: panel.sim !== null && panel.visible && !panel.underFullscreen && (root.raining || panel.draining)
        onTriggered: {
          var dt = frameTime
          if (!(dt > 0) || dt > 0.05) dt = 1 / 60
          panel.sim.tiltX = root.tiltX
          RainModel.step(panel.sim, dt)
          if (panel.live !== panel.sim.live) panel.live = panel.sim.live
          panel.liveN = panel.sim.live.length
          panel.flashAlpha = panel.sim.flashAlpha || 0
          panel.draining = RainModel.hasLive(panel.sim)
          panel.frame++
        }
      }

      Rectangle {
        anchors.fill: parent
        z: -1
        visible: panel.flashAlpha > 0.005
        color: root.fillFor("accent", panel.flashAlpha, "", root.look === "candy" ? "theme" : root.look)
      }

      Repeater {
        model: Math.min(panel.liveN, panel.liveCap)

        Item {
          required property int index
          readonly property var cell: {
            panel.frame
            return index < panel.liveN ? panel.live[index] : null
          }
          readonly property bool glyphDrop: !!(cell && RainModel.usesGlyphs(cell.look, cell.script, cell.precip) && cell.kind === "drop")
          readonly property int glyphSize: 11
          readonly property int glyphLen: cell && cell.trailGlyphs ? cell.trailGlyphs.length : (cell && cell.glyph ? 1 : 0)
          visible: panel.frame >= 0 && !!(cell && cell.alive && cell.alpha > 0.02)
          x: panel.frame >= 0 && cell ? cell.x : 0
          y: panel.frame >= 0 && cell ? (glyphDrop ? cell.y + cell.h - Math.max(1, glyphLen) * glyphSize : cell.y) : 0
          z: cell && cell.kind === "drop" ? (cell.layer || 0) : 3
          width: panel.frame >= 0 && cell ? (glyphDrop ? glyphSize : cell.w) : 0
          height: panel.frame >= 0 && cell ? (glyphDrop ? Math.max(1, glyphLen) * glyphSize : cell.h) : 0

          Rectangle {
            anchors.fill: parent
            visible: !glyphDrop
            color: panel.frame >= 0 && cell ? root.fillFor(cell.role, cell.alpha, cell.tint, cell.look) : "transparent"
            antialiasing: false
          }

          Text {
            visible: glyphDrop
            width: glyphSize
            height: parent.height
            text: panel.frame >= 0 && cell && cell.trailGlyphs ? cell.trailGlyphs : (cell && cell.glyph ? cell.glyph : "")
            color: panel.frame >= 0 && cell ? root.fillFor("accent", cell.alpha, cell.tint, cell.look) : "transparent"
            font.family: Style.font.family
            font.pixelSize: glyphSize
            wrapMode: Text.WrapAnywhere
            textFormat: Text.PlainText
          }
        }
      }
    }
  }
}
