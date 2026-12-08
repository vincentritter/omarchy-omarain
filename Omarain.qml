import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "RainModel.js" as RainModel

Panel {
  id: root
  moduleName: "vincentritter.omarain"
  ipcTarget: "vincentritter.omarain"
  manageIpc: false

  readonly property string home: Quickshell.env("HOME")
  readonly property string modePath: home + "/.local/state/omarchy/omarain.json"
  readonly property string helper: String(Qt.resolvedUrl("state-io.py")).replace(/^file:\/\//, "")

  function helperCmd(args) {
    return ["/usr/bin/python3", "-I", "-S", root.helper].concat(args)
  }
  readonly property var precips: RainModel.precipOptions()
  readonly property var speeds: RainModel.speedOptions()
  readonly property var looks: RainModel.lookOptions()
  readonly property color foreground: bar && bar.foreground !== undefined ? bar.foreground : Commons.Color.foreground
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property bool followWeather: RainModel.followWeatherActive(mode, resumeMode, weatherConsent)
  readonly property string displayedPrecip: sharedService
    ? RainModel.normalizePrecip(sharedService.precip)
    : RainModel.normalizePrecip(precip)
  readonly property string activePrecip: RainModel.activePrecip(mode, resumeMode, weatherCode, displayedPrecip)
  readonly property bool activeSnow: activePrecip === "snow"
  readonly property var sections: RainModel.panelSections(displayedLook, followWeather, activePrecip)
  readonly property bool headerHasCursor: cursorActive && focusSection === "power"
  readonly property string toggleHint: mode === "off"
    ? ("Turn " + activePrecip + " on")
    : ("Turn " + activePrecip + " off")
  readonly property color dim: Qt.darker(foreground, 1.4)
  readonly property string repoUrl: "https://github.com/vincentritter/omarchy-omarain"
  readonly property string siteUrl: "https://vincentritter.com?ts=omarain"
  property bool helpOpen: false
  property bool pendingHelpOpen: false
  property string mode: "steady"
  property string speed: "calm"
  property string look: "theme"
  property string script: "pixels"
  property string resumeMode: "steady"
  property string intensity: "steady"
  property string precip: "rain"
  property bool weatherConsent: false
  property var weatherCode: null
  property int precipIndex: 0
  property int speedIndex: 0
  property int lookIndex: 0
  property string focusSection: "power"
  property bool cursorActive: false
  property string hoverPrecip: ""
  property string hoverSpeed: ""
  property string hoverLook: ""
  property int openPulse: 0
  property int statePulse: 0

  readonly property var sharedService: bar && bar.shell && typeof bar.shell.serviceFor === "function"
    ? bar.shell.serviceFor(moduleName) : null
  readonly property string displayedSpeed: sharedService
    ? RainModel.normalizeSpeed(sharedService.speed)
    : RainModel.normalizeSpeed(speed)
  readonly property string displayedLook: sharedService
    ? RainModel.normalizeLook(sharedService.look)
    : RainModel.normalizeLook(look)
  readonly property var stagePreview: RainModel.resolveStagePreview({
    mode: root.mode,
    intensity: root.intensity,
    resumeMode: root.resumeMode,
    precip: root.displayedPrecip,
    speed: root.displayedSpeed,
    look: root.displayedLook,
    script: root.script,
    weatherCode: root.weatherCode,
    precipitation: root.sharedService ? root.sharedService.precipitation : null
  }, {
    precip: root.hoverPrecip,
    speed: root.hoverSpeed,
    look: root.hoverLook
  })
  readonly property bool baseSkyDry: RainModel.stageDropCount(
    root.mode,
    root.weatherCode,
    root.sharedService ? root.sharedService.precipitation : null
  ) <= 0
  readonly property string stagePreviewLabel: {
    if (root.hoverLook !== "" && (root.hoverLook !== root.displayedLook || root.baseSkyDry))
      return RainModel.lookLabel(root.hoverLook).toUpperCase()
    if (root.hoverSpeed !== "" && (root.hoverSpeed !== root.displayedSpeed || root.baseSkyDry))
      return RainModel.speedLabel(root.hoverSpeed).toUpperCase()
    if (root.hoverPrecip !== "" && (root.hoverPrecip !== root.displayedPrecip || root.baseSkyDry))
      return RainModel.precipLabel(root.hoverPrecip).toUpperCase()
    return ""
  }
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property string heroStatusText: RainModel.heroStatus(mode, weatherCode, displayedPrecip)

  function clearHoverPreview() {
    hoverPrecip = ""
    hoverSpeed = ""
    hoverLook = ""
  }

  function showHelp(open) {
    var next = open === true
    if (helpOpen === next || pageFlip.running) return
    clearHoverPreview()
    if (Style.reduceMotion) {
      helpOpen = next
      pendingHelpOpen = next
      if (panelFlick) panelFlick.contentY = 0
      Qt.callLater(function() { keyCatcher.forceActiveFocus() })
      return
    }
    pendingHelpOpen = next
    pageFlip.restart()
  }

  function liveSnapshot() {
    if (sharedService) {
      return {
        mode: RainModel.normalizeMode(sharedService.mode),
        weatherCode: sharedService.weatherCode,
        speed: RainModel.normalizeSpeed(sharedService.speed),
        look: RainModel.normalizeLook(sharedService.look),
        script: RainModel.normalizeScript(sharedService.script),
        resumeMode: RainModel.normalizeMode(sharedService.resumeMode),
        intensity: RainModel.normalizeIntensity(sharedService.intensity),
        precip: RainModel.normalizePrecip(sharedService.precip),
        weatherConsent: sharedService.weatherConsent === true
      }
    }
    return {
      mode: root.mode,
      weatherCode: root.weatherCode,
      speed: root.speed,
      look: root.look,
      script: root.script,
      resumeMode: root.resumeMode,
      intensity: root.intensity,
      precip: root.precip,
      weatherConsent: root.weatherConsent === true
    }
  }

  function persistMerged(merged) {
    var prevOn = root.mode !== "off"
    var prevPrecip = root.activePrecip
    var nextPrecip = RainModel.activePrecip(merged.mode, merged.resumeMode, merged.weatherCode, merged.precip)
    root.weatherConsent = merged.weatherConsent === true
    root.mode = merged.mode
    root.speed = merged.speed
    root.look = merged.look
    root.script = merged.script
    root.resumeMode = merged.resumeMode
    root.intensity = merged.intensity
    root.precip = merged.precip
    root.weatherCode = merged.weatherCode
    if (prevOn !== (merged.mode !== "off") || prevPrecip !== nextPrecip)
      root.statePulse++
    precipIndex = RainModel.precipChipIndex(merged.precip)
    speedIndex = RainModel.speedChipIndex(merged.speed)
    lookIndex = RainModel.lookChipIndex(merged.look)
    if ((!RainModel.usesGlyphs(root.look, "glyphs", RainModel.activePrecip(merged.mode, merged.resumeMode, merged.weatherCode, merged.precip))) && root.focusSection === "glyphs")
      root.focusSection = "look"
    if (RainModel.followWeatherActive(merged.mode, merged.resumeMode, root.weatherConsent) && (root.focusSection === "intensity" || root.focusSection === "precip"))
      root.focusSection = "weather"
    if (sharedService && typeof sharedService.syncFromPanel === "function")
      sharedService.syncFromPanel(merged)
    else {
      stateWrite.pending = RainModel.stateFileBody(merged.mode, merged.weatherCode, merged.speed, merged.look, merged.script, merged.resumeMode, merged.intensity, merged.precip, root.weatherConsent)
      stateWrite.running = false
      stateWrite.stdinEnabled = true
      stateWrite.running = true
    }
  }

  function selectedPrecipIndex() {
    return RainModel.precipChipIndex(displayedPrecip)
  }

  function selectedSpeedIndex() {
    return RainModel.speedChipIndex(displayedSpeed)
  }

  function selectedLookIndex() {
    return RainModel.lookChipIndex(displayedLook)
  }

  function currentStateText() {
    var s = liveSnapshot()
    return RainModel.stateFileBody(s.mode, s.weatherCode, s.speed, s.look, s.script, s.resumeMode, s.intensity, s.precip, s.weatherConsent)
  }

  function setMode(next) {
    var s = liveSnapshot()
    var merged = RainModel.mergeState(currentStateText(), next, s.weatherCode, s.speed, s.look, s.script, s.resumeMode, s.intensity, s.precip, s.weatherConsent)
    persistMerged(merged)
  }

  function setFollowWeather(follow) {
    var s = liveSnapshot()
    var applied = RainModel.applyFollowWeather({
      mode: s.mode,
      intensity: s.intensity,
      resumeMode: s.resumeMode
    }, follow)
    var merged = RainModel.mergeState(currentStateText(), applied.mode, s.weatherCode, s.speed, s.look, s.script, applied.resumeMode, applied.intensity, s.precip, applied.weatherConsent)
    persistMerged(merged)
  }

  function setIntensity(next) {
    var s = liveSnapshot()
    var applied = RainModel.applyIntensityChoice({
      mode: s.mode,
      intensity: s.intensity,
      resumeMode: s.resumeMode
    }, next)
    var merged = RainModel.mergeState(currentStateText(), applied.mode, s.weatherCode, s.speed, s.look, s.script, applied.resumeMode, applied.intensity, s.precip, applied.weatherConsent)
    persistMerged(merged)
  }

  function setPrecip(next) {
    var s = liveSnapshot()
    var merged = RainModel.mergeState(currentStateText(), s.mode, s.weatherCode, s.speed, s.look, s.script, s.resumeMode, s.intensity, next, s.weatherConsent)
    persistMerged(merged)
  }

  function setSpeed(next) {
    var s = liveSnapshot()
    var merged = RainModel.mergeState(currentStateText(), s.mode, s.weatherCode, next, s.look, s.script, s.resumeMode, s.intensity, s.precip, s.weatherConsent)
    persistMerged(merged)
  }

  function setLook(next) {
    var s = liveSnapshot()
    var look = RainModel.normalizeLook(next)
    var script = s.script
    if (look === "matrix" && s.look !== "matrix") script = "glyphs"
    var merged = RainModel.mergeState(currentStateText(), s.mode, s.weatherCode, s.speed, look, script, s.resumeMode, s.intensity, s.precip, s.weatherConsent)
    persistMerged(merged)
  }

  function setGlyphs(on) {
    var s = liveSnapshot()
    if (s.look !== "matrix") return
    var merged = RainModel.mergeState(currentStateText(), s.mode, s.weatherCode, s.speed, "matrix", on ? "glyphs" : "pixels", s.resumeMode, s.intensity, s.precip, s.weatherConsent)
    persistMerged(merged)
  }

  function cycleMode() {
    setMode(RainModel.cycleMode(liveSnapshot().mode))
  }

  function toggleRain() {
    var s = liveSnapshot()
    var next = RainModel.toggleOnOff(s.mode, s.resumeMode, s.weatherConsent)
    var merged = RainModel.mergeState(currentStateText(), next.mode, s.weatherCode, s.speed, s.look, s.script, next.resumeMode, s.intensity, s.precip, s.weatherConsent)
    persistMerged(merged)
  }

  function clampSection() {
    if (sections.indexOf(focusSection) >= 0) return
    if (focusSection === "precip" || focusSection === "intensity") {
      focusSection = "speed"
      return
    }
    if (focusSection === "glyphs") {
      focusSection = "look"
      return
    }
    focusSection = sections[0]
  }

  function syncKeyboardPreview() {
    if (!cursorActive) {
      clearHoverPreview()
      return
    }
    if (focusSection === "precip" && precipIndex >= 0 && precipIndex < precips.length) {
      hoverPrecip = precips[precipIndex].value
      hoverSpeed = ""
      hoverLook = ""
      return
    }
    if (focusSection === "speed" && speedIndex >= 0 && speedIndex < speeds.length) {
      hoverPrecip = ""
      hoverSpeed = speeds[speedIndex].value
      hoverLook = ""
      return
    }
    if (focusSection === "look" && lookIndex >= 0 && lookIndex < looks.length) {
      hoverPrecip = ""
      hoverSpeed = ""
      hoverLook = looks[lookIndex].value
      return
    }
    clearHoverPreview()
  }

  function moveCursor(dx, dy) {
    if (!cursorActive) {
      cursorActive = true
      precipIndex = selectedPrecipIndex()
      speedIndex = selectedSpeedIndex()
      lookIndex = selectedLookIndex()
      syncKeyboardPreview()
      return
    }
    clampSection()
    if (dy !== 0) {
      var section = sections.indexOf(focusSection)
      if (section < 0) section = 0
      section += dy > 0 ? 1 : -1
      if (section < 0) section = 0
      if (section > sections.length - 1) section = sections.length - 1
      focusSection = sections[section]
      syncKeyboardPreview()
      return
    }
    if (focusSection === "precip") {
      var p = precipIndex + dx
      if (p < 0) p = 0
      if (p > precips.length - 1) p = precips.length - 1
      precipIndex = p
      syncKeyboardPreview()
      return
    }
    if (focusSection === "speed") {
      var s = speedIndex + dx
      if (s < 0) s = 0
      if (s > speeds.length - 1) s = speeds.length - 1
      speedIndex = s
      syncKeyboardPreview()
      return
    }
    if (focusSection === "look") {
      var l = lookIndex + dx
      if (l < 0) l = 0
      if (l > looks.length - 1) l = looks.length - 1
      lookIndex = l
      syncKeyboardPreview()
      return
    }
    if (focusSection === "intensity" && !root.followWeather) {
      var prevIntensity = root.intensity
      var nextIntensity = RainModel.intensityFromIndex(RainModel.intensityIndex(root.intensity) + dx)
      setIntensity(nextIntensity)
      if (root.mode !== "off" && nextIntensity === "torrential" && prevIntensity !== "torrential" && !root.activeSnow && !Style.reduceMotion)
        weatherStage.triggerLightning(true)
    }
  }

  function toggleFollowWeatherFromUi() {
    setFollowWeather(!root.followWeather)
    weatherStage.nudgeBreeze(root.followWeather ? 36 : -36)
  }

  function selectSpeedFromUi(value) {
    setSpeed(value)
    clearHoverPreview()
    weatherStage.nudgeBreeze(value === "hyper" ? 58 : (value === "natural" ? 30 : -20))
  }

  function activateCursor() {
    if (!cursorActive) return
    clampSection()
    if (focusSection === "power") {
      var waking = root.mode === "off"
      toggleRain()
      if (waking && !Style.reduceMotion) weatherStage.triggerBurst(weatherStage.width * 0.5)
      return
    }
    if (focusSection === "weather") {
      toggleFollowWeatherFromUi()
      return
    }
    if (focusSection === "precip") {
      if (precipIndex < 0 || precipIndex >= precips.length) return
      setPrecip(precips[precipIndex].value)
      clearHoverPreview()
      return
    }
    if (focusSection === "glyphs") {
      setGlyphs(RainModel.normalizeScript(root.script) !== "glyphs")
      return
    }
    if (focusSection === "speed") {
      if (speedIndex < 0 || speedIndex >= speeds.length) return
      selectSpeedFromUi(speeds[speedIndex].value)
      return
    }
    if (focusSection === "look") {
      if (lookIndex < 0 || lookIndex >= looks.length) return
      setLook(looks[lookIndex].value)
      clearHoverPreview()
    }
  }

  IpcHandler {
    target: "vincentritter.omarain"
    function open(): void { root.open() }
    function close(): void { root.close() }
    function toggle(): void { root.toggle() }
    function toggleRain(): void { root.toggleRain() }
  }

  Process {
    id: stateWrite
    property string pending: ""
    stdinEnabled: true
    command: root.helperCmd(["write", "omarain.json"])
    onStarted: {
      write(pending)
      stdinEnabled = false
    }
  }

  function startStateRead() {
    if (stateRead.running) {
      stateRead.stale = true
      return
    }
    stateRead.stale = false
    stateRead.running = true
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

  FileView {
    id: modeFile
    path: root.modePath
    preload: false
    blockAllReads: true
    watchChanges: true
    printErrors: false
    onFileChanged: root.startStateRead()
  }

  function applyStateText(raw) {
    var next = RainModel.parseStateFile(raw)
    root.weatherConsent = next.weatherConsent
    root.mode = next.mode
    root.speed = next.speed
    root.look = next.look
    root.script = next.script
    root.resumeMode = next.resumeMode
    root.intensity = next.intensity
    root.precip = next.precip
    if (next.weatherCode != null) root.weatherCode = next.weatherCode
    if (!(root.cursorActive && root.focusSection === "precip"))
      root.precipIndex = RainModel.precipChipIndex(next.precip)
    if (!(root.cursorActive && root.focusSection === "speed"))
      root.speedIndex = RainModel.speedChipIndex(next.speed)
    if (!(root.cursorActive && root.focusSection === "look"))
      root.lookIndex = RainModel.lookChipIndex(next.look)
  }

  function applyServiceState() {
    if (!sharedService) return
    root.weatherConsent = sharedService.weatherConsent === true
    root.mode = RainModel.normalizeMode(sharedService.mode)
    root.weatherCode = sharedService.weatherCode
    root.speed = RainModel.normalizeSpeed(sharedService.speed)
    root.look = RainModel.normalizeLook(sharedService.look)
    root.script = RainModel.normalizeScript(sharedService.script)
    root.resumeMode = RainModel.normalizeMode(sharedService.resumeMode)
    root.intensity = RainModel.normalizeIntensity(sharedService.intensity)
    root.precip = RainModel.normalizePrecip(sharedService.precip)
    if (!root.opened) {
      root.precipIndex = root.selectedPrecipIndex()
      root.speedIndex = root.selectedSpeedIndex()
      root.lookIndex = root.selectedLookIndex()
    }
  }

  Connections {
    target: sharedService
    function onModeChanged() { root.applyServiceState() }
    function onWeatherCodeChanged() { root.applyServiceState() }
    function onSpeedChanged() { root.applyServiceState() }
    function onLookChanged() { root.applyServiceState() }
    function onScriptChanged() { root.applyServiceState() }
    function onResumeModeChanged() { root.applyServiceState() }
    function onIntensityChanged() { root.applyServiceState() }
    function onPrecipChanged() { root.applyServiceState() }
    function onWeatherConsentChanged() { root.applyServiceState() }
  }

  Timer {
    interval: 2000
    running: sharedService !== null
    repeat: true
    onTriggered: root.applyServiceState()
  }

  onOpenedChanged: {
    if (opened) {
      applyServiceState()
      root.startStateRead()
      clearHoverPreview()
      precipIndex = selectedPrecipIndex()
      speedIndex = selectedSpeedIndex()
      lookIndex = selectedLookIndex()
      openPulse++
      return
    }
    clearHoverPreview()
    cursorActive = false
    pageFlip.stop()
    helpOpen = false
    pendingHelpOpen = false
    if (cardRotation) cardRotation.angle = 0
  }

  SequentialAnimation {
    id: pageFlip
    NumberAnimation {
      target: cardRotation
      property: "angle"
      from: 0
      to: 90
      duration: Style.duration(130)
      easing.type: Easing.InQuad
    }
    ScriptAction {
      script: {
        root.helpOpen = root.pendingHelpOpen
        cardRotation.angle = -90
        if (panelFlick) panelFlick.contentY = 0
      }
    }
    NumberAnimation {
      target: cardRotation
      property: "angle"
      from: -90
      to: 0
      duration: Style.duration(170)
      easing.type: Easing.OutQuad
    }
    ScriptAction {
      script: Qt.callLater(function() { keyCatcher.forceActiveFocus() })
    }
  }

  onSharedServiceChanged: applyServiceState()

  Component.onCompleted: {
    applyServiceState()
    root.startStateRead()
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    slotSize: Style.bar.iconSlot
    tooltipText: "Omarain"
    dimmed: root.mode === "off"
    iconComponent: Component {
      Item {
        OmarainIcon {
          id: barIcon
          anchors.centerIn: parent
          iconSize: Style.bar.iconCanvas
          color: root.foreground
          snow: root.activeSnow

          SequentialAnimation {
            id: barBlink
            NumberAnimation {
              target: barIcon
              property: "opacity"
              from: 0.35
              to: 1.0
              duration: Style.duration(240)
              easing.type: Easing.OutCubic
            }
          }

          Connections {
            target: root
            function onStatePulseChanged() {
              if (!Style.reduceMotion) barBlink.restart()
            }
          }
        }
      }
    }
    onPressed: function(b) {
      if (b === Qt.RightButton) root.toggleRain()
      else root.toggle()
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(380))
    contentHeight: panel.fittedContentHeight(
      root.helpOpen
        ? helpPage.implicitHeight
        : (column.implicitHeight
            - manualSection.implicitHeight + manualSection.targetHeight
            - glyphsSection.implicitHeight + glyphsSection.targetHeight),
      Style.space(620)
    )

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      onMoveRequested: function(dx, dy) {
        if (!root.helpOpen) root.moveCursor(dx, dy)
      }
      onActivateRequested: if (!root.helpOpen) root.activateCursor()
      onCloseRequested: {
        if (root.helpOpen) root.showHelp(false)
        else root.close()
      }
      onTabRequested: function(direction) { root.switchPanel(direction) }

      Item {
        id: pageCard
        anchors.fill: parent
        transform: Rotation {
          id: cardRotation
          origin.x: pageCard.width / 2
          origin.y: pageCard.height / 2
          axis.x: 0
          axis.y: 1
          axis.z: 0
        }

      Flickable {
        id: panelFlick
        visible: !root.helpOpen
        anchors.fill: parent
        contentWidth: width
        contentHeight: column.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        interactive: contentHeight > height
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        Column {
          id: column
          width: panelFlick.width
          spacing: Style.space(12)

          WeatherStage {
            id: weatherStage
            width: parent.width
            active: root.opened && panel.visible && !root.helpOpen
            mode: root.stagePreview.mode
            precip: root.stagePreview.precip
            speed: root.stagePreview.speed
            look: root.stagePreview.look
            script: root.stagePreview.script
            weatherCode: root.weatherCode
            precipitation: root.sharedService ? root.sharedService.precipitation : null
            ambientWind: root.sharedService ? ((root.sharedService.windX || 0) + (root.sharedService.tiltX || 0)) : 0
            previewing: root.stagePreview.previewing
            previewLabel: root.stagePreviewLabel
            hasCursor: root.headerHasCursor
            foreground: root.foreground
            accent: Commons.Color.accent
            fontFamily: root.fontFamily
            onPointerEntered: root.clearHoverPreview()

            readonly property bool ringVisible: root.headerHasCursor
            function focusHero() {
              root.cursorActive = true
              root.focusSection = "power"
              root.clearHoverPreview()
            }

            PanelHero {
              id: hero
              width: parent.width
              title: "Omarain"
              meta: root.heroStatusText
              foreground: root.foreground
              fontFamily: root.fontFamily
              iconOpacity: weatherStage.pausedSky ? 0.5 : 1

              Behavior on iconOpacity {
                NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic }
              }

              onMetaChanged: {
                if (root.opened && !Style.reduceMotion) metaPulse.restart()
              }

              SequentialAnimation {
                id: metaPulse
                NumberAnimation {
                  target: hero
                  property: "metaOpacity"
                  from: 0.25
                  to: 1.0
                  duration: Style.duration(220)
                  easing.type: Easing.OutCubic
                }
              }

              iconComponent: Component {
                OmarainIcon {
                  id: heroIcon
                  iconSize: Style.font.display
                  color: root.foreground
                  snow: weatherStage.snow
                  animated: root.opened && panel.visible && !root.helpOpen
                  paused: weatherStage.pausedSky
                  fallRate: weatherStage.smoothFallScale
                  windLean: weatherStage.currentWind

                  Connections {
                    target: root
                    function onOpenPulseChanged() { heroIcon.playArrival() }
                    function onStatePulseChanged() { heroIcon.playPulse() }
                  }
                }
              }
              trailingControl: Component {
                Row {
                  spacing: Style.space(6)
                  height: Math.max(helpButton.implicitHeight, powerSwitch.implicitHeight)

                  PanelActionButton {
                    id: helpButton
                    anchors.verticalCenter: parent.verticalCenter
                    iconText: "󰋗"
                    tooltipText: "About Omarain"
                    foreground: hero.foreground
                    fontFamily: hero.fontFamily
                    onClicked: root.showHelp(true)
                  }

                  ToggleSwitch {
                    id: powerSwitch
                    anchors.verticalCenter: parent.verticalCenter
                    checked: root.mode !== "off"
                    hasCursor: weatherStage.ringVisible
                    foreground: hero.foreground
                    onHovered: function(on) { if (on) weatherStage.focusHero() }
                    onToggled: {
                      var waking = root.mode === "off"
                      root.toggleRain()
                      if (waking && !Style.reduceMotion) weatherStage.triggerBurst(weatherStage.width * 0.5)
                    }

                    PanelToolTip {
                      visible: powerSwitch.containsMouse
                      text: root.toggleHint
                      fontFamily: hero.fontFamily
                    }
                  }
                }
              }
            }
          }

          Column {
            width: parent.width
            spacing: 0

            Toggle {
              width: parent.width
              label: "Follow weather"
              description: "Fetch Open-Meteo at the weather widget's location, or by IP if unset."
              checked: root.followWeather
              hasCursor: root.cursorActive && root.focusSection === "weather"
              foreground: root.foreground
              fontFamily: root.fontFamily
              onClicked: root.toggleFollowWeatherFromUi()
              onHovered: function(h) {
                if (h) {
                  root.cursorActive = true
                  root.focusSection = "weather"
                  root.clearHoverPreview()
                }
              }
            }

            CollapsibleSection {
              id: manualSection
              width: parent.width
              expanded: !root.followWeather
              topGap: Style.space(12)

              Column {
                width: parent.width
                spacing: Style.space(12)

                Column {
                  width: parent.width
                  spacing: Style.space(10)

                  PanelSectionHeader {
                    text: "TYPE"
                    foreground: root.foreground
                    fontFamily: root.fontFamily
                  }

                  Item {
                    id: precipRowWrap
                    width: parent.width
                    implicitHeight: precipRow.implicitHeight
                    height: implicitHeight

                    Row {
                      id: precipRow
                      width: parent.width
                      spacing: Style.space(6)

                      readonly property real cellWidth: (width - spacing * (root.precips.length - 1)) / root.precips.length

                      Repeater {
                        model: root.precips
                        Item {
                          required property var modelData
                          required property int index
                          width: precipRow.cellWidth
                          implicitHeight: precipChip.implicitHeight
                          height: precipChip.implicitHeight

                          Button {
                            id: precipChip
                            width: parent.width
                            text: modelData.label
                            fontSize: Style.font.bodySmall
                            foreground: root.foreground
                            fontFamily: root.fontFamily
                            horizontalPadding: Style.spacing.controlPaddingX
                            verticalPadding: Style.spacing.controlPaddingY + Style.space(2)
                            bordered: true
                            selected: root.displayedPrecip === modelData.value
                            hasCursor: root.cursorActive && root.focusSection === "precip" && root.precipIndex === index
                            onClicked: {
                              root.setPrecip(modelData.value)
                              root.clearHoverPreview()
                            }
                            onHovered: function(h) {
                              if (h) {
                                root.cursorActive = true
                                root.focusSection = "precip"
                                root.precipIndex = index
                                root.hoverPrecip = modelData.value
                                root.hoverSpeed = ""
                                root.hoverLook = ""
                              } else if (root.hoverPrecip === modelData.value) {
                                root.hoverPrecip = ""
                              }
                            }
                          }

                          LookRain {
                            anchors.fill: precipChip
                            anchors.margins: 2
                            look: root.displayedLook
                            speed: root.displayedSpeed
                            precip: modelData.value
                            running: root.opened && panel.visible && !root.helpOpen && !root.followWeather && precipChip.hasCursor
                            foreground: root.foreground
                            accent: Commons.Color.accent
                            z: 1
                          }
                        }
                      }
                    }

                    Rectangle {
                      id: precipIndicator
                      enabled: false
                      z: 3
                      height: 2
                      radius: 1
                      readonly property int visualIndex: LayoutMirroring.enabled
                        ? (root.precips.length - 1 - root.selectedPrecipIndex())
                        : root.selectedPrecipIndex()
                      width: Math.max(12, precipRow.cellWidth - Style.space(24))
                      x: visualIndex * (precipRow.cellWidth + precipRow.spacing) + Style.space(12)
                      anchors.bottom: parent.bottom
                      anchors.bottomMargin: Style.space(4)
                      color: weatherStage.animatedAccent
                      opacity: 0.9

                      Behavior on x {
                        enabled: root.opened && panel.visible
                        NumberAnimation {
                          duration: Style.duration(200)
                          easing.type: Easing.Bezier
                          easing.bezierCurve: Style.easeOut
                        }
                      }
                    }
                  }
                }

                Column {
                  width: parent.width
                  spacing: Style.space(6)

                  Item {
                    width: parent.width
                    implicitHeight: Math.max(intensityHeader.implicitHeight, intensityValue.implicitHeight)

                    PanelSectionHeader {
                      id: intensityHeader
                      text: "INTENSITY"
                      foreground: root.foreground
                      fontFamily: root.fontFamily
                      anchors.left: parent.left
                      anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                      id: intensityValue
                      property int lastIndex: -1
                      property real slideY: 0
                      textFormat: Text.PlainText
                      text: RainModel.modeLabel(root.intensity)
                      color: Qt.darker(root.foreground, 1.4)
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.caption
                      font.bold: true
                      anchors.right: parent.right
                      anchors.rightMargin: Style.space(6)
                      anchors.verticalCenter: parent.verticalCenter
                      transformOrigin: LayoutMirroring.enabled ? Item.Left : Item.Right
                      transform: Translate { y: intensityValue.slideY }

                      Component.onCompleted: lastIndex = RainModel.intensityIndex(root.intensity)

                      onTextChanged: {
                        var nextIdx = RainModel.intensityIndex(root.intensity)
                        if (lastIndex < 0) {
                          lastIndex = nextIdx
                          return
                        }
                        var dir = nextIdx >= lastIndex ? 1 : -1
                        lastIndex = nextIdx
                        if (!root.opened || Style.reduceMotion) return
                        intensitySlide.from = dir * Style.space(5)
                        intensityPop.restart()
                      }

                      ParallelAnimation {
                        id: intensityPop
                        NumberAnimation {
                          id: intensitySlide
                          target: intensityValue
                          property: "slideY"
                          from: 5
                          to: 0
                          duration: Style.duration(180)
                          easing.type: Easing.OutCubic
                        }
                        NumberAnimation {
                          target: intensityValue
                          property: "opacity"
                          from: 0.25
                          to: 1.0
                          duration: Style.duration(180)
                          easing.type: Easing.OutCubic
                        }
                        NumberAnimation {
                          target: intensityValue
                          property: "scale"
                          from: 1.08
                          to: 1.0
                          duration: Style.duration(180)
                          easing.type: Easing.OutCubic
                        }
                      }
                    }
                  }

                  CursorSurface {
                    id: intensitySliderRow
                    width: parent.width
                    height: intensitySlider.implicitHeight + Style.spacing.controlGap
                    hasCursor: root.cursorActive && root.focusSection === "intensity"
                    foreground: root.foreground
                    outline: true

                    PanelSlider {
                      id: intensitySlider
                      bar: root.bar
                      anchors.fill: parent
                      anchors.leftMargin: Style.space(6)
                      anchors.rightMargin: Style.space(6)
                      minimum: 0
                      maximum: 3
                      step: 1
                      integer: true
                      tickCount: 4
                      value: RainModel.intensityIndex(root.intensity)
                      onMoved: function(v) {
                        var next = RainModel.intensityFromIndex(v)
                        var prev = root.intensity
                        root.setIntensity(next)
                        if (root.mode !== "off" && next === "torrential" && prev !== "torrential" && !root.activeSnow && !Style.reduceMotion)
                          weatherStage.triggerLightning(true)
                      }
                    }

                    HoverHandler {
                      onHoveredChanged: if (hovered) {
                        root.cursorActive = true
                        root.focusSection = "intensity"
                        root.clearHoverPreview()
                      }
                    }
                  }
                }
              }
            }
          }

          Column {
            width: parent.width
            spacing: Style.space(10)

            PanelSectionHeader {
              text: "SPEED"
              foreground: root.foreground
              fontFamily: root.fontFamily
            }

            Item {
              id: speedRowWrap
              width: parent.width
              implicitHeight: speedRow.implicitHeight
              height: implicitHeight

              Row {
                id: speedRow
                width: parent.width
                spacing: Style.space(6)

                readonly property real cellWidth: (width - spacing * (root.speeds.length - 1)) / root.speeds.length

                Repeater {
                  model: root.speeds
                  Item {
                    required property var modelData
                    required property int index
                    width: speedRow.cellWidth
                    implicitHeight: speedChip.implicitHeight
                    height: speedChip.implicitHeight

                    Button {
                      id: speedChip
                      width: parent.width
                      text: modelData.label
                      tooltipText: modelData.tooltip || ""
                      fontSize: Style.font.bodySmall
                      foreground: root.foreground
                      fontFamily: root.fontFamily
                      horizontalPadding: Style.spacing.controlPaddingX
                      verticalPadding: Style.spacing.controlPaddingY + Style.space(2)
                      bordered: true
                      selected: root.displayedSpeed === modelData.value
                      hasCursor: root.cursorActive && root.focusSection === "speed" && root.speedIndex === index
                      onClicked: root.selectSpeedFromUi(modelData.value)
                      onHovered: function(h) {
                        if (h) {
                          root.cursorActive = true
                          root.focusSection = "speed"
                          root.speedIndex = index
                          root.hoverPrecip = ""
                          root.hoverSpeed = modelData.value
                          root.hoverLook = ""
                        } else if (root.hoverSpeed === modelData.value) {
                          root.hoverSpeed = ""
                        }
                      }
                    }

                    LookRain {
                      anchors.fill: speedChip
                      anchors.margins: 2
                      look: root.displayedLook
                      speed: modelData.value
                      precip: root.activePrecip
                      running: root.opened && panel.visible && !root.helpOpen && speedChip.hasCursor
                      foreground: root.foreground
                      accent: Commons.Color.accent
                      z: 1
                    }
                  }
                }
              }

              Rectangle {
                id: speedIndicator
                enabled: false
                z: 3
                height: 2
                radius: 1
                readonly property int visualIndex: LayoutMirroring.enabled
                  ? (root.speeds.length - 1 - root.selectedSpeedIndex())
                  : root.selectedSpeedIndex()
                width: Math.max(12, speedRow.cellWidth - Style.space(20))
                x: visualIndex * (speedRow.cellWidth + speedRow.spacing) + Style.space(10)
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Style.space(4)
                color: weatherStage.animatedAccent
                opacity: 0.9

                Behavior on x {
                  enabled: root.opened && panel.visible
                  NumberAnimation {
                    duration: Style.duration(200)
                    easing.type: Easing.Bezier
                    easing.bezierCurve: Style.easeOut
                  }
                }
              }
            }
          }

          Column {
            width: parent.width
            spacing: 0

            Column {
              width: parent.width
              spacing: Style.space(10)

              PanelSectionHeader {
                text: "LOOK"
                foreground: root.foreground
                fontFamily: root.fontFamily
              }

              Item {
                id: lookRowWrap
                width: parent.width
                implicitHeight: lookRow.implicitHeight
                height: implicitHeight

                Row {
                  id: lookRow
                  width: parent.width
                  spacing: Style.space(5)

                  readonly property real cellWidth: (width - spacing * (root.looks.length - 1)) / root.looks.length

                  Repeater {
                    model: root.looks
                    Item {
                      required property var modelData
                      required property int index
                      width: lookRow.cellWidth
                      implicitHeight: lookChip.implicitHeight
                      height: lookChip.implicitHeight

                      Button {
                        id: lookChip
                        width: parent.width
                        text: modelData.label
                        tooltipText: modelData.tooltip || ""
                        fontSize: Style.font.caption
                        foreground: root.foreground
                        fontFamily: root.fontFamily
                        horizontalPadding: Style.space(4)
                        verticalPadding: Style.spacing.controlPaddingY + Style.space(4)
                        bordered: true
                        selected: root.displayedLook === modelData.value
                        hasCursor: root.cursorActive && root.focusSection === "look" && root.lookIndex === index
                        onClicked: {
                          root.setLook(modelData.value)
                          root.clearHoverPreview()
                        }
                        onHovered: function(h) {
                          if (h) {
                            root.cursorActive = true
                            root.focusSection = "look"
                            root.lookIndex = index
                            root.hoverPrecip = ""
                            root.hoverSpeed = ""
                            root.hoverLook = modelData.value
                          } else if (root.hoverLook === modelData.value) {
                            root.hoverLook = ""
                          }
                        }
                      }

                      LookRain {
                        anchors.fill: lookChip
                        anchors.margins: 2
                        look: modelData.value
                        speed: root.displayedSpeed
                        precip: root.activePrecip
                        running: root.opened && panel.visible && !root.helpOpen && lookChip.hasCursor
                        foreground: root.foreground
                        accent: Commons.Color.accent
                        z: 1
                      }

                      Row {
                        id: lookStripe
                        anchors.left: lookChip.left
                        anchors.right: lookChip.right
                        anchors.bottom: lookChip.bottom
                        anchors.leftMargin: Style.space(8)
                        anchors.rightMargin: Style.space(8)
                        anchors.bottomMargin: Style.space(5)
                        height: 2
                        enabled: false
                        spacing: 0
                        z: 2
                        opacity: root.displayedLook === modelData.value ? 0 : 0.45

                        Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }

                        readonly property var colors: {
                          var stripe = RainModel.lookSwatches(modelData.value)
                          return stripe.length ? stripe : [root.foreground]
                        }

                        Repeater {
                          model: lookStripe.colors.length
                          Rectangle {
                            required property int index
                            width: Math.max(1, Math.floor(lookStripe.width / lookStripe.colors.length))
                            height: lookStripe.height
                            enabled: false
                            color: lookStripe.colors[index]
                          }
                        }
                      }
                    }
                  }
                }

                Item {
                  id: lookIndicator
                  enabled: false
                  z: 3
                  height: 3
                  readonly property int visualIndex: LayoutMirroring.enabled
                    ? (root.looks.length - 1 - root.selectedLookIndex())
                    : root.selectedLookIndex()
                  readonly property var colors: {
                    var stripe = RainModel.lookSwatches(root.displayedLook)
                    return stripe.length ? stripe : [root.foreground]
                  }
                  width: Math.max(12, lookRow.cellWidth - Style.space(16))
                  x: visualIndex * (lookRow.cellWidth + lookRow.spacing) + Style.space(8)
                  anchors.bottom: parent.bottom
                  anchors.bottomMargin: Style.space(4)

                  Behavior on x {
                    enabled: root.opened && panel.visible
                    NumberAnimation {
                      duration: Style.duration(200)
                      easing.type: Easing.Bezier
                      easing.bezierCurve: Style.easeOut
                    }
                  }

                  Row {
                    anchors.fill: parent
                    spacing: 0
                    Repeater {
                      model: lookIndicator.colors.length
                      Rectangle {
                        required property int index
                        readonly property int count: lookIndicator.colors.length
                        readonly property int x0: Math.round(index * lookIndicator.width / count)
                        readonly property int x1: Math.round((index + 1) * lookIndicator.width / count)
                        width: Math.max(1, x1 - x0)
                        height: lookIndicator.height
                        radius: count === 1 ? 1 : 0
                        color: lookIndicator.colors[index]
                        Behavior on color {
                          enabled: root.opened && panel.visible
                          ColorAnimation { duration: Style.duration(180) }
                        }
                      }
                    }
                  }
                }
              }
            }

            CollapsibleSection {
              id: glyphsSection
              width: parent.width
              expanded: root.displayedLook === "matrix" && !root.activeSnow
              topGap: Style.space(12)

              Toggle {
                width: parent.width
                label: "Glyphs"
                description: "Fall as Matrix characters instead of pixels."
                checked: RainModel.usesGlyphs(root.displayedLook, root.script, root.activePrecip)
                hasCursor: root.cursorActive && root.focusSection === "glyphs"
                foreground: root.foreground
                fontFamily: root.fontFamily
                onClicked: root.setGlyphs(!RainModel.usesGlyphs(root.displayedLook, root.script, root.activePrecip))
                onHovered: function(h) {
                  if (h) {
                    root.cursorActive = true
                    root.focusSection = "glyphs"
                    root.clearHoverPreview()
                  }
                }
              }
            }
          }
        }
      }

      Column {
        id: helpPage
        visible: root.helpOpen
        width: parent.width
        spacing: Style.space(12)

        Item {
          width: parent.width
          implicitHeight: Math.max(helpBackButton.implicitHeight, helpLabels.implicitHeight)

          PanelActionButton {
            id: helpBackButton
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            iconText: "󰁍"
            tooltipText: "Back"
            foreground: root.foreground
            fontFamily: root.fontFamily
            onClicked: root.showHelp(false)
          }

          Column {
            id: helpLabels
            anchors.left: helpBackButton.right
            anchors.leftMargin: Style.space(10)
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(3)

            Text {
              textFormat: Text.PlainText
              text: "ABOUT"
              color: root.foreground
              font.family: root.fontFamily
              font.pixelSize: Style.font.title
              font.bold: true
            }
          }
        }

        PanelSeparator {
          foreground: root.foreground
        }

        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: "A quiet rain and snow overlay for Omarchy, by Vincent Ritter."
          color: root.dim
          font.family: root.fontFamily
          font.pixelSize: Style.font.body
          wrapMode: Text.WordWrap
        }

        Column {
          width: parent.width
          spacing: Style.space(8)

          HelpCreditLine {
            prefix: "BUILT BY "
            linkText: "VINCENT RITTER"
            url: root.siteUrl
            tracking: 1.2
          }

          HelpCreditLine {
            prefix: "View this plugin on "
            linkText: "GitHub"
            url: root.repoUrl
          }
        }
      }
      }
    }
  }

  component CollapsibleSection: Item {
    id: section

    property bool expanded: true
    property real topGap: 0
    default property alias contentItem: inner.children

    readonly property real fullHeight: inner.implicitHeight > 0 ? inner.implicitHeight + topGap : 0
    readonly property real targetHeight: expanded ? fullHeight : 0

    implicitHeight: targetHeight
    height: implicitHeight
    opacity: expanded ? 1 : 0
    visible: height > 0.5 || opacity > 0.02
    clip: height < fullHeight - 0.5
    enabled: expanded

    Behavior on implicitHeight {
      NumberAnimation {
        duration: Style.duration(180)
        easing.type: Easing.Bezier
        easing.bezierCurve: Style.easeOut
      }
    }
    Behavior on opacity {
      NumberAnimation {
        duration: Style.duration(160)
        easing.type: Easing.OutCubic
      }
    }

    Item {
      id: inner
      anchors.left: parent.left
      anchors.right: parent.right
      y: section.expanded ? section.topGap : section.topGap - Style.space(6)
      implicitHeight: childrenRect.height

      Behavior on y {
        NumberAnimation {
          duration: Style.duration(180)
          easing.type: Easing.OutCubic
        }
      }
    }
  }

  component HelpCreditLine: Row {
    id: creditLine

    property string prefix: ""
    property string linkText: ""
    property string url: ""
    property real tracking: 0

    spacing: 0

    Text {
      textFormat: Text.PlainText
      text: creditLine.prefix
      color: root.dim
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
      font.bold: true
      font.letterSpacing: creditLine.tracking
    }

    HelpLink {
      text: creditLine.linkText
      url: creditLine.url
      tracking: creditLine.tracking
    }
  }

  component HelpLink: Text {
    id: helpLink

    property string url: ""
    property real tracking: 0

    color: helpLinkMouse.containsMouse ? root.foreground : root.dim
    font.family: root.fontFamily
    font.pixelSize: Style.font.caption
    font.bold: true
    font.underline: true
    font.letterSpacing: tracking
    textFormat: Text.PlainText

    MouseArea {
      id: helpLinkMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: {
        if (!RainModel.openUrlAllowed(helpLink.url)) return
        Quickshell.execDetached(["/usr/bin/xdg-open", "--", helpLink.url])
      }
    }
  }
}
