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

  property string mode: "steady"
  property string speed: "calm"
  property string look: "theme"
  property string script: "pixels"
  property string resumeMode: "steady"
  property string intensity: "steady"
  property string precip: "rain"
  property bool weatherConsent: false
  readonly property string activePrecip: RainModel.activePrecip(mode, resumeMode, weatherCode, precip)
  readonly property bool useGlyphs: RainModel.usesGlyphs(look, script, activePrecip)
  property var weatherCode: null
  property var precipitation: null
  property real windX: 0
  property real tiltX: 0
  property var location: ({ name: "", latitude: null, longitude: null })
  property bool modeLoaded: false
  property bool locationLoaded: false
  property bool pendingWeatherRefresh: false
  readonly property bool weatherNeeded: RainModel.shouldFetchWeather(root.mode, root.modeLoaded, root.weatherConsent)
  onWeatherNeededChanged: {
    if (weatherNeeded) {
      root.startWeatherRead()
    } else {
      root.locationLoaded = false
      root.pendingWeatherRefresh = false
      weatherRead.stale = false
      weatherRead.running = false
      forecastProc.running = false
    }
  }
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

  readonly property string themeFg: String(Commons.Color.foreground)
  readonly property string themeAccent: String(Commons.Color.accent)
  property int themeRev: 0
  onThemeFgChanged: themeRev++
  onThemeAccentChanged: themeRev++

  function baseColorFor(role, tint, look, themeFg, themeAccent) {
    var useLook = look || root.look
    if (useLook === "candy" && tint) return tint
    if (useLook === "theme") return role === "accent" ? themeAccent : themeFg
    var hex = RainModel.paletteHex(useLook, role)
    if (hex) return hex
    return role === "accent" ? themeAccent : themeFg
  }

  function bumpConfig() {
    root.configTick++
  }

  function setMode(next) {
    var mode = RainModel.normalizeMode(next)
    if (!root.weatherConsent && mode === "auto") mode = root.intensity
    if (mode === "off") {
      if (root.mode !== "off") root.resumeMode = root.mode
    } else {
      root.resumeMode = mode
      if (RainModel.isManualIntensity(mode)) {
        root.intensity = mode
        root.weatherConsent = false
      }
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
    var consentChanged = applied.weatherConsent !== root.weatherConsent
    root.intensity = applied.intensity
    root.resumeMode = applied.resumeMode
    root.weatherConsent = applied.weatherConsent
    if (applied.mode === root.mode && !consentChanged) {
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
    var dirty = applied.mode !== root.mode || applied.weatherConsent !== root.weatherConsent
    root.mode = applied.mode
    root.intensity = applied.intensity
    root.resumeMode = applied.resumeMode
    root.weatherConsent = applied.weatherConsent
    if (dirty) root.bumpConfig()
    persistMode()
  }

  function syncFromPanel(merged) {
    if (!merged) return
    var weatherConsent = merged.weatherConsent === true
    var mode = RainModel.normalizeMode(merged.mode)
    var speed = RainModel.normalizeSpeed(merged.speed)
    var look = RainModel.normalizeLook(merged.look)
    var script = RainModel.normalizeScript(merged.script)
    var intensity = RainModel.normalizeIntensity(merged.intensity)
    var precip = RainModel.normalizePrecip(merged.precip)
    if (!weatherConsent && mode === "auto") mode = intensity
    if (RainModel.isManualIntensity(mode)) intensity = mode
    var resume = merged.resumeMode == null || merged.resumeMode === ""
      ? intensity
      : RainModel.normalizeMode(merged.resumeMode)
    if (!weatherConsent && resume === "auto") resume = intensity
    if (resume === "off") resume = intensity
    if (mode !== "off") resume = mode
    var dirty = mode !== root.mode || speed !== root.speed || look !== root.look || script !== root.script || precip !== root.precip || weatherConsent !== root.weatherConsent
    root.weatherConsent = weatherConsent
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
    stateWrite.pending = RainModel.stateFileBody(root.mode, root.weatherCode, root.speed, root.look, root.script, root.resumeMode, root.intensity, root.precip, root.weatherConsent)
    stateWrite.command = root.helperCmd(["write", "omarain.json"])
    stateWrite.running = false
    stateWrite.stdinEnabled = true
    stateWrite.running = true
  }

  function applyWeather(raw) {
    if (!root.weatherNeeded) return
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

  function startStateRead() {
    if (stateRead.running) {
      stateRead.stale = true
      return
    }
    stateRead.stale = false
    stateRead.running = true
  }

  function startWeatherRead() {
    if (!root.weatherNeeded) return
    root.locationLoaded = false
    if (weatherRead.running) {
      weatherRead.stale = true
      return
    }
    weatherRead.stale = false
    weatherRead.output = ""
    weatherRead.streamDone = false
    weatherRead.exited = false
    weatherRead.exitCode = -1
    weatherRead.exitStatus = -1
    weatherRead.applied = false
    weatherRead.running = true
  }

  function refreshWeather() {
    if (!root.weatherNeeded || !root.locationLoaded) return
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
    root.weatherConsent = next.weatherConsent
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
    onFileChanged: root.startStateRead()
  }

  FileView {
    id: weatherFile
    path: root.weatherPath
    preload: false
    blockAllReads: true
    watchChanges: root.weatherNeeded
    printErrors: false
    onFileChanged: root.startWeatherRead()
  }

  Process {
    id: stateRead
    property bool stale: false
    command: root.helperCmd(["read", "omarain.json"])
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        if (!stateRead.stale) root.applyStateText(String(text || ""))
      }
    }
    onExited: function(code, status) {
      if (stateRead.stale) {
        stateRead.stale = false
        Qt.callLater(root.startStateRead)
        return
      }
      if (code !== 0 || status !== 0) {
        root.applyStateText("")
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
    property string output: ""
    property bool streamDone: false
    property bool exited: false
    property int exitCode: -1
    property int exitStatus: -1
    property bool applied: false
    property bool stale: false
    command: root.helperCmd(["read-weather"])
    function maybeApply() {
      if (applied || !streamDone || !exited) return
      applied = true
      if (exitCode !== 0 || exitStatus !== 0 || !root.weatherNeeded) return
      root.location = RainModel.parseLocationFile(output)
      root.locationLoaded = true
      root.refreshWeather()
    }
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        weatherRead.output = String(text || "")
        weatherRead.streamDone = true
        weatherRead.maybeApply()
      }
    }
    onExited: function(code, status) {
      weatherRead.exited = true
      weatherRead.exitCode = code
      weatherRead.exitStatus = status
      if (weatherRead.stale) {
        weatherRead.stale = false
        weatherRead.applied = true
        if (root.weatherNeeded) Qt.callLater(root.startWeatherRead)
        return
      }
      weatherRead.maybeApply()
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
      if (!root.weatherNeeded || !root.locationLoaded) return
      Qt.callLater(root.refreshWeather)
    }
  }

  Timer {
    id: forecastTimeout
    interval: 15000
    running: forecastProc.running
    repeat: false
    onTriggered: forecastProc.running = false
  }

  Timer {
    id: weatherTimer
    interval: 15 * 60 * 1000
    running: root.weatherNeeded && root.locationLoaded
    repeat: true
    onTriggered: root.refreshWeather()
  }

  Timer {
    id: weatherRetryTimer
    interval: 4000
    running: root.weatherNeeded && root.locationLoaded && root.weatherCode == null
    repeat: false
    onTriggered: if (root.weatherCode == null && !weatherRead.running) root.refreshWeather()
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
          return
        }
        root.tiltMisses = 0
        root.applyTilt(raw)
      }
    }
    onExited: function(code) {
      if (code === 0) return
      root.tiltMisses += 1
    }
  }

  Timer {
    id: tiltTimer
    interval: 120
    running: root.raining && root.tiltMisses < 5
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
    root.startStateRead()
    hyprRefresh.restart()
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: panel
      required property var modelData

      property var sim: null
      property var cellRect: []
      property var cellGlyph: []
      property var freeRects: []
      property var freeGlyphs: []
      property int shownCount: 0
      property real lastTickMs: 0
      property real flashAlpha: 0
      property bool draining: false
      readonly property int liveCap: 512
      readonly property int glyphSize: 11
      readonly property bool underFullscreen: root.fullscreenOn(modelData)

      screen: modelData
      visible: !panel.underFullscreen
      color: "transparent"
      updatesEnabled: true
      anchors { top: true; bottom: true; left: true; right: true }

      WlrLayershell.namespace: "vincentritter-omarain"
      WlrLayershell.layer: WlrLayer.Bottom
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      exclusionMode: ExclusionMode.Ignore
      mask: Region {}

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

      function syncField() {
        var cells = panel.sim ? panel.sim.cells : null
        var len = cells ? cells.length : 0
        var themeFg = root.themeFg
        var themeAccent = root.themeAccent
        var themeRev = root.themeRev
        var cellRect = panel.cellRect
        var cellGlyph = panel.cellGlyph
        var freeRects = panel.freeRects
        var freeGlyphs = panel.freeGlyphs
        var shown = panel.shownCount
        var cap = panel.liveCap
        var glyphSize = panel.glyphSize

        for (var i = 0; i < len; i++) {
          var c = cells[i]
          var alive = !!(c && c.alive && c.alpha > 0.02)
          var glyph = alive && c.kind === "drop" && c.look === "matrix" && c.script === "glyphs" && c.precip !== "snow"
          var rs = cellRect[i]
          if (rs && (!alive || glyph)) {
            if (rs.v) { rs.v = false; rs.item.visible = false }
            cellRect[i] = null
            freeRects.push(rs)
            shown--
          }
          var gs = cellGlyph[i]
          if (gs && (!alive || !glyph)) {
            if (gs.v) { gs.v = false; gs.item.visible = false }
            cellGlyph[i] = null
            freeGlyphs.push(gs)
            shown--
          }
        }

        for (var i = 0; i < len; i++) {
          var cell = cells[i]
          if (!cell || !cell.alive || cell.alpha <= 0.02) continue
          var isDrop = cell.kind === "drop"
          var isGlyph = isDrop && cell.look === "matrix" && cell.script === "glyphs" && cell.precip !== "snow"
          var cz = isDrop ? (cell.layer || 0) : 3
          if (!isGlyph) {
            var rslot = cellRect[i]
            if (!rslot) {
              if (shown >= cap) continue
              rslot = freeRects.length > 0 ? freeRects.pop() : null
              if (!rslot) {
                var ritem = rectDelegate.createObject(field)
                if (!ritem) continue
                rslot = { item: ritem, x: -9999, y: -9999, w: -1, h: -1, z: -1, a: -1, c: "", lk: "", rl: "", tn: "", tr: -1, v: false }
              }
              cellRect[i] = rslot
              shown++
            }
            var item = rslot.item
            var rx = Math.round(cell.x)
            var ry = Math.round(cell.y)
            if (rslot.x !== rx) { rslot.x = rx; item.x = rx }
            if (rslot.y !== ry) { rslot.y = ry; item.y = ry }
            if (rslot.w !== cell.w) { rslot.w = cell.w; item.width = cell.w }
            if (rslot.h !== cell.h) { rslot.h = cell.h; item.height = cell.h }
            if (rslot.z !== cz) { rslot.z = cz; item.z = cz }
            var ra = Math.round(cell.alpha * 20) / 20
            if (rslot.a !== ra) { rslot.a = ra; item.opacity = ra }
            if (rslot.lk !== cell.look || rslot.rl !== cell.role || rslot.tn !== cell.tint || (cell.look === "theme" && rslot.tr !== themeRev)) {
              var rc = root.baseColorFor(cell.role, cell.tint, cell.look, themeFg, themeAccent)
              rslot.lk = cell.look
              rslot.rl = cell.role
              rslot.tn = cell.tint
              rslot.tr = themeRev
              if (rslot.c !== rc) { rslot.c = rc; item.color = rc }
            }
            if (!rslot.v) { rslot.v = true; item.visible = true }
          } else {
            var gslot = cellGlyph[i]
            if (!gslot) {
              if (shown >= cap) continue
              gslot = freeGlyphs.length > 0 ? freeGlyphs.pop() : null
              if (!gslot) {
                var gitem = glyphDelegate.createObject(field)
                if (!gitem) continue
                gslot = { item: gitem, x: -9999, y: -9999, h: -1, z: -1, a: -1, c: "", lk: "", tn: "", t: "", v: false }
              }
              cellGlyph[i] = gslot
              shown++
            }
            var g = gslot.item
            var txt = cell.trailGlyphs || cell.glyph || ""
            var glen = Math.max(1, txt.length)
            var gh = glen * glyphSize
            var gx = Math.round(cell.x)
            var gy = Math.round(cell.y + cell.h - gh)
            if (gslot.x !== gx) { gslot.x = gx; g.x = gx }
            if (gslot.y !== gy) { gslot.y = gy; g.y = gy }
            if (gslot.h !== gh) { gslot.h = gh; g.height = gh }
            if (gslot.z !== cz) { gslot.z = cz; g.z = cz }
            var ga = Math.round(cell.alpha * 20) / 20
            if (gslot.a !== ga) { gslot.a = ga; g.opacity = ga }
            if (gslot.t !== txt) { gslot.t = txt; g.text = txt }
            if (gslot.lk !== cell.look || gslot.tn !== cell.tint) {
              var gc = root.baseColorFor("accent", cell.tint, cell.look, themeFg, themeAccent)
              gslot.lk = cell.look
              gslot.tn = cell.tint
              if (gslot.c !== gc) { gslot.c = gc; g.color = gc }
            }
            if (!gslot.v) { gslot.v = true; g.visible = true }
          }
        }
        panel.shownCount = shown
      }

      Timer {
        id: animTimer
        interval: 33
        repeat: true
        running: panel.sim !== null && panel.visible && !panel.underFullscreen && (root.raining || panel.draining)
        onRunningChanged: if (running) panel.lastTickMs = Date.now()
        onTriggered: {
          var now = Date.now()
          var dt = panel.lastTickMs > 0 ? (now - panel.lastTickMs) / 1000 : (1 / 30)
          panel.lastTickMs = now
          if (!(dt > 0) || dt > 0.06) dt = 1 / 30
          panel.sim.tiltX = root.tiltX
          RainModel.step(panel.sim, dt)
          var nextFlash = panel.sim.flashAlpha || 0
          if (nextFlash !== panel.flashAlpha) panel.flashAlpha = nextFlash
          var nextDraining = RainModel.hasLive(panel.sim)
          if (nextDraining !== panel.draining) panel.draining = nextDraining
          panel.syncField()
        }
      }

      Rectangle {
        anchors.fill: parent
        z: -1
        visible: panel.flashAlpha > 0.005
        opacity: panel.flashAlpha
        color: root.baseColorFor("accent", "", root.look === "candy" ? "theme" : root.look, root.themeFg, root.themeAccent)
      }

      Item {
        id: field
        anchors.fill: parent
      }

      Component {
        id: rectDelegate
        Rectangle {
          visible: false
          antialiasing: false
        }
      }

      Component {
        id: glyphDelegate
        Text {
          visible: false
          width: panel.glyphSize
          font.family: Style.font.family
          font.pixelSize: panel.glyphSize
          wrapMode: Text.WrapAnywhere
          textFormat: Text.PlainText
        }
      }
    }
  }
}
