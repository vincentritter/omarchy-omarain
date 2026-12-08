import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "RainModel.js" as RainModel

BorderSurface {
  id: root

  property bool active: false
  property string mode: "steady"
  property string precip: "rain"
  property string speed: "calm"
  property string look: "theme"
  property string script: "pixels"
  property var weatherCode: null
  property var precipitation: null
  property real ambientWind: 0
  property bool previewing: false
  property string previewLabel: ""
  property bool hasCursor: false
  property color foreground: Commons.Color.foreground
  property color accent: Commons.Color.accent
  property string fontFamily: Style.font.family

  default property alias contentItem: heroSlot.children

  property bool slowMotion: false
  property real currentWind: 0
  property real cursorX: 0
  property bool cursorInside: false
  property real gustWind: 0
  property real flashAlpha: 0
  property real flashCooldown: 7
  property real flashEchoDelay: 0
  property real flashEchoPeak: 0
  property real boltX: 0.72
  property real boltAlpha: 0
  property real washAlpha: 0
  property real shimmerPhase: 0
  property real driftLevel: 0
  property real elapsed: 0
  property real simElapsed: 0
  property real starTime: 0
  property real seededWidth: 0
  property int dropCap: 72
  property int splashCap: 36

  signal pointerEntered()

  readonly property bool snow: RainModel.normalizePrecip(precip) === "snow"
  readonly property bool useGlyphs: RainModel.usesGlyphs(look, script, precip)
  readonly property bool stormy: RainModel.isStormy(mode, weatherCode, precip, precipitation)
  readonly property int targetDrops: RainModel.stageDropCount(mode, weatherCode, precipitation)
  readonly property bool pausedSky: targetDrops <= 0
  readonly property real fallScale: RainModel.stageFallScale(speed, precip, slowMotion)
  property real smoothFallScale: fallScale
  Behavior on smoothFallScale {
    enabled: root.active
    NumberAnimation { duration: Style.duration(320); easing.type: Easing.OutCubic }
  }
  readonly property real intensityLevel: RainModel.resolveIntensity(mode, weatherCode, elapsed, precipitation)
  readonly property color skyAccent: {
    var hex = RainModel.lookSwatch(look)
    return hex ? hex : accent
  }
  property color animatedAccent: skyAccent
  Behavior on animatedAccent {
    enabled: root.active
    ColorAnimation { duration: Style.duration(260); easing.type: Easing.OutCubic }
  }
  readonly property var borderColors: Border.controlSpec(
    hasCursor ? "hover-cursor" : "normal",
    foreground,
    animatedAccent
  )

  property var dropPool: []
  property var glyphPool: []
  property var splashPool: []
  property var drops: []
  property var splashes: []
  property bool poolsReady: false

  implicitHeight: Math.max(Style.space(98), heroSlot.implicitHeight + Style.space(42))
  radius: Style.cornerRadius
  color: Util.alpha(foreground, pausedSky ? 0.03 : 0.055)
  borderSpec: borderColors
  clip: true

  Behavior on color {
    enabled: root.active
    ColorAnimation { duration: Style.duration(220) }
  }

  function rand() {
    return Math.random()
  }

  function colorForRole(role, tint) {
    if (look === "candy" && tint) return tint
    if (look === "theme") return role === "accent" ? accent : foreground
    var hex = RainModel.paletteHex(look, role)
    return hex || (role === "accent" ? accent : foreground)
  }

  function initPools() {
    if (poolsReady) return
    poolsReady = true
    var dp = []
    var gp = []
    var sp = []
    for (var i = 0; i < dropCap; i++) {
      var r = dropRectComp.createObject(particleLayer)
      if (r) dp.push(r)
      var g = dropGlyphComp.createObject(particleLayer)
      if (g) gp.push(g)
    }
    for (var j = 0; j < splashCap; j++) {
      var s = splashRectComp.createObject(particleLayer)
      if (s) sp.push(s)
    }
    dropPool = dp
    glyphPool = gp
    splashPool = sp
  }

  function makeDrop(inFlight) {
    var w = Math.max(40, root.width)
    var h = Math.max(40, root.height)
    var layer = rand() < 0.48 ? 0 : 1
    var isSnow = root.snow
    var roleRoll = rand()
    var role = roleRoll < 0.26 ? "accent" : (roleRoll < 0.62 ? "foreground" : "muted")
    var size = isSnow ? (layer === 0 ? 2 : 3) : (layer === 0 ? 1 : 2)
    var length = isSnow ? size : (layer === 0 ? 5 + Math.floor(rand() * 3) : 8 + Math.floor(rand() * 5))
    var vy = isSnow
      ? (layer === 0 ? 16 + rand() * 10 : 28 + rand() * 14)
      : (layer === 0 ? 54 + rand() * 24 : 96 + rand() * 38)
    var g = RainModel.pickGlyph(rand)
    return {
      snow: isSnow,
      layer: layer,
      role: role,
      tint: RainModel.pickCandy(rand),
      x: rand() * w,
      y: inFlight ? rand() * h : (-length - rand() * 24),
      w: size,
      h: length,
      vy: vy,
      swayPhase: rand() * Math.PI * 2,
      swayFreq: 1.4 + rand() * 1.4,
      swayAmp: isSnow ? (layer === 0 ? 9 : 16) : 0,
      alpha: layer === 0 ? 0.52 : 0.92,
      fade: 1.0,
      glyph: g,
      glyphTimer: 0.08 + rand() * 0.14
    }
  }

  function seedDrops() {
    seededWidth = root.width
    var list = []
    var n = Math.min(dropCap, targetDrops)
    for (var i = 0; i < n; i++) list.push(makeDrop(true))
    drops = list
    splashes = []
    paintParticles()
  }

  function spawnSplash(x, role, tint, count) {
    var h = Math.max(20, root.height)
    var n = count || 2
    for (var i = 0; i < n; i++) {
      if (splashes.length >= splashCap) break
      splashes.push({
        x: x + (rand() - 0.5) * 4,
        y: h - 3,
        vx: (rand() - 0.5) * 75 + currentWind * 0.25,
        vy: -24 - rand() * 38,
        size: rand() < 0.35 ? 2 : 1,
        role: role,
        tint: tint,
        life: 0.24 + rand() * 0.2,
        maxLife: 0.44
      })
    }
  }

  function triggerWash() {
    if (Style.reduceMotion || !active) return
    washAnim.restart()
  }

  function nudgeBreeze(strength) {
    if (Style.reduceMotion || !active) return
    gustWind = Math.max(-120, Math.min(120, gustWind + (strength || 48)))
  }

  function triggerLightning(manual) {
    if (Style.reduceMotion) return
    var peak = manual ? 0.24 : (0.14 + rand() * 0.08)
    flashAlpha = peak
    boltX = 0.22 + rand() * 0.62
    boltAlpha = 0.95
    flashEchoDelay = 0.11 + rand() * 0.07
    flashEchoPeak = peak * 0.6
  }

  function triggerBurst(clickX) {
    if (Style.reduceMotion) return
    var kind = RainModel.stageBurstKind(mode, weatherCode, precip, precipitation)
    if (kind === "lightning") {
      triggerLightning(true)
      gustWind = (clickX < width * 0.5 ? 1 : -1) * 95
      return
    }
    if (kind === "shimmer") {
      shimmerPhase = 1.0
      return
    }
    var dir = clickX < width * 0.5 ? 1 : -1
    gustWind = dir * (kind === "flurry" ? 110 : 90)
    var extra = kind === "flurry" ? 10 : 8
    for (var i = 0; i < extra && drops.length < dropCap; i++) {
      var d = makeDrop(false)
      d.x = Math.max(2, Math.min(width - 4, clickX + (rand() - 0.5) * 90))
      d.y = -4 - rand() * 14
      d.vy *= 1.25
      drops.push(d)
    }
    if (!snow) {
      spawnSplash(clickX, "accent", RainModel.pickCandy(rand), 5)
    }
  }

  function clearTransientEffects() {
    slowMotion = false
    gustWind = 0
    flashAlpha = 0
    flashEchoDelay = 0
    flashEchoPeak = 0
    boltAlpha = 0
    washAnim.stop()
    washAlpha = 0
    shimmerPhase = 0
  }

  function evictLowestMismatched(list) {
    var idx = -1
    var bestFade = 2
    for (var i = 0; i < list.length; i++) {
      if (list[i].snow === root.snow) continue
      var f = list[i].fade === undefined ? 1 : list[i].fade
      if (f < bestFade) {
        bestFade = f
        idx = i
      }
    }
    if (idx < 0) return false
    list.splice(idx, 1)
    return true
  }

  function stepStage(dt) {
    elapsed += dt
    var scale = smoothFallScale
    var simDt = dt * (slowMotion ? 0.25 : 1)
    simElapsed += simDt
    if (starLayer.visible) starTime += dt

    if (flashAlpha > 0) flashAlpha = Math.max(0, flashAlpha - dt * 1.25)
    if (boltAlpha > 0) boltAlpha = Math.max(0, boltAlpha - dt * 3.6)
    if (shimmerPhase > 0) shimmerPhase = Math.max(0, shimmerPhase - dt * 1.1)

    if (stormy) {
      if (flashEchoDelay > 0) {
        flashEchoDelay -= dt
        if (flashEchoDelay <= 0) {
          flashAlpha = Math.max(flashAlpha, flashEchoPeak)
          boltAlpha = Math.max(boltAlpha, 0.55)
          flashEchoDelay = 0
          flashEchoPeak = 0
        }
      }
      flashCooldown -= simDt
      if (flashCooldown <= 0) {
        triggerLightning(false)
        flashCooldown = 6 + rand() * 10
      }
    } else {
      flashEchoDelay = 0
      flashEchoPeak = 0
    }

    var cursorWind = RainModel.stageWindFromCursor(cursorX, width, cursorInside)
    var targetWind = cursorInside ? cursorWind : (ambientWind * 0.5 + RainModel.breezeAt(elapsed, precip))
    gustWind *= Math.exp(-dt * 2.6)
    if (Math.abs(gustWind) < 0.5) gustWind = 0
    var desiredWind = targetWind + gustWind
    currentWind += (desiredWind - currentWind) * (1 - Math.exp(-dt * 6))

    var snowing = snow && targetDrops > 0
    driftLevel = RainModel.stepStageDrift(driftLevel, snowing, intensityLevel, simDt)

    var w = Math.max(40, width)
    var h = Math.max(40, height)
    var goal = Math.min(dropCap, targetDrops)

    var nextDrops = []
    var matchingDrops = 0
    for (var i = 0; i < drops.length; i++) {
      var d = drops[i]
      if (d.snow !== root.snow) {
        d.fade = Math.max(0, (d.fade === undefined ? 1 : d.fade) - dt * 2.4)
        if (d.fade <= 0.02) continue
      } else if (d.fade !== undefined && d.fade < 1) {
        d.fade = Math.min(1, d.fade + dt * 4)
      }
      var sway = d.swayAmp ? Math.sin(simElapsed * d.swayFreq + d.swayPhase) * d.swayAmp : 0
      var windFactor = d.layer === 0 ? 0.55 : 1.0
      d.x += (currentWind * windFactor + sway) * simDt
      d.y += d.vy * scale * dt
      if (d.x > w + 4) d.x -= w + 8
      if (d.x < -4) d.x += w + 8

      if (RainModel.usesGlyphs(look, script, "rain") && !d.snow) {
        d.glyphTimer -= simDt
        if (d.glyphTimer <= 0) {
          d.glyph = RainModel.pickGlyph(rand)
          d.glyphTimer = 0.08 + rand() * 0.14
        }
      }

      if (d.y + d.h >= h - 2) {
        if (!d.snow && rand() < (d.layer === 1 ? 0.65 : 0.25)) {
          spawnSplash(d.x, d.role, d.tint, d.role === "accent" ? 3 : 2)
        }
        continue
      }
      nextDrops.push(d)
      if (d.snow === root.snow) matchingDrops++
    }

    var spawnBudget = 6
    while (matchingDrops < goal && spawnBudget > 0) {
      if (nextDrops.length >= dropCap && !evictLowestMismatched(nextDrops)) break
      nextDrops.push(makeDrop(false))
      matchingDrops++
      spawnBudget--
    }
    drops = nextDrops

    var nextSplashes = []
    for (var j = 0; j < splashes.length; j++) {
      var s = splashes[j]
      s.life -= simDt
      if (s.life <= 0) continue
      s.vy += 170 * simDt
      s.x += s.vx * simDt
      s.y += s.vy * simDt
      if (s.y > h - 2) {
        s.y = h - 2
        s.vy *= -0.28
      }
      nextSplashes.push(s)
    }
    splashes = nextSplashes

    paintParticles()
  }

  function paintParticles() {
    if (!poolsReady) return
    var rainGlyphs = RainModel.usesGlyphs(look, script, "rain")
    var i
    for (i = 0; i < dropPool.length; i++) {
      var r = dropPool[i]
      var g = glyphPool[i]
      if (i < drops.length) {
        var d = drops[i]
        var col = colorForRole(d.role, d.tint)
        var fadeIn = d.y < 14 ? Math.max(0, Math.min(1, (d.y + d.h) / 14)) : 1
        var alpha = d.alpha * fadeIn * (d.fade === undefined ? 1 : d.fade)
        if (rainGlyphs && !d.snow) {
          r.visible = false
          g.visible = alpha > 0.03
          g.x = Math.round(d.x)
          g.y = Math.round(d.y)
          g.text = d.glyph
          g.color = col
          g.opacity = alpha
        } else {
          g.visible = false
          r.visible = alpha > 0.03
          r.x = Math.round(d.x)
          r.y = Math.round(d.y)
          r.width = d.w
          r.height = d.h
          r.color = col
          r.opacity = alpha
          r.rotation = d.snow ? 0 : Math.max(-22, Math.min(22, -currentWind * 0.18))
        }
      } else {
        r.visible = false
        g.visible = false
      }
    }
    for (i = 0; i < splashPool.length; i++) {
      var sp = splashPool[i]
      if (i < splashes.length) {
        var s = splashes[i]
        var sa = Math.max(0, Math.min(1, s.life / s.maxLife))
        sp.visible = sa > 0.03
        sp.x = Math.round(s.x)
        sp.y = Math.round(s.y)
        sp.width = s.size
        sp.height = s.size
        sp.color = colorForRole(s.role, s.tint)
        sp.opacity = sa * 0.9
      } else {
        sp.visible = false
      }
    }
  }

  onActiveChanged: {
    if (active) {
      initPools()
      if (width >= 40) seedDrops()
    } else {
      cursorInside = false
      clearTransientEffects()
      drops = []
      splashes = []
      if (!snow || targetDrops <= 0) driftLevel = 0
      paintParticles()
    }
  }

  onWidthChanged: {
    if (active && poolsReady && width >= 40 && Math.abs(width - seededWidth) > 20) seedDrops()
  }

  onPrecipChanged: {
    if (!active || !poolsReady) return
    if (Style.reduceMotion) {
      seedDrops()
      return
    }
    nudgeBreeze(snow ? 42 : -42)
    triggerWash()
  }

  onTargetDropsChanged: {
    if (active && poolsReady && Style.reduceMotion) seedDrops()
  }

  onLookChanged: {
    if (!active || !poolsReady) return
    paintParticles()
    triggerWash()
  }

  onScriptChanged: {
    if (!active || !poolsReady) return
    paintParticles()
    triggerWash()
  }

  SequentialAnimation {
    id: washAnim
    NumberAnimation {
      target: root
      property: "washAlpha"
      from: 0.16
      to: 0
      duration: Style.duration(280)
      easing.type: Easing.OutCubic
    }
  }

  Component.onCompleted: {
    if (active) {
      initPools()
      if (width >= 40) seedDrops()
    }
  }

  Connections {
    target: Style
    function onReduceMotionChanged() {
      if (!Style.reduceMotion) return
      root.clearTransientEffects()
      if (root.active && root.poolsReady && root.width >= 40) root.seedDrops()
    }
  }

  FrameAnimation {
    running: root.active && !Style.reduceMotion
    onTriggered: {
      var dt = Math.min(0.05, Math.max(0.001, frameTime))
      root.stepStage(dt)
    }
  }

  Rectangle {
    anchors.fill: parent
    z: 0
    gradient: Gradient {
      GradientStop { position: 0.0; color: Util.alpha(root.animatedAccent, root.pausedSky ? 0.04 : 0.11) }
      GradientStop { position: 0.65; color: "transparent" }
      GradientStop { position: 1.0; color: Util.alpha(root.foreground, 0.04) }
    }
  }

  Rectangle {
    anchors.fill: parent
    z: 1
    visible: root.washAlpha > 0.004
    opacity: root.washAlpha
    color: root.animatedAccent
  }

  Item {
    id: starLayer
    anchors.fill: parent
    z: 1
    opacity: root.pausedSky ? 1 : 0
    visible: opacity > 0.02

    Behavior on opacity {
      enabled: root.active
      NumberAnimation { duration: Style.duration(360); easing.type: Easing.OutCubic }
    }

    Repeater {
      model: 12
      Rectangle {
        required property int index
        antialiasing: false
        width: index % 4 === 0 ? 2 : 1
        height: width
        x: Math.round(((index * 83 + 29) % 94 + 3) / 100 * root.width)
        y: Math.round(((index * 47 + 13) % 72 + 8) / 100 * root.height)
        color: index % 3 === 0 ? root.animatedAccent : root.foreground
        opacity: {
          var wave = 0.22 + 0.38 * (0.5 + 0.5 * Math.sin(root.starTime * (1.2 + (index % 3) * 0.45) + index * 1.7))
          var shimmer = root.shimmerPhase > 0
            ? Math.max(0, 1 - Math.abs((x / Math.max(1, root.width)) - (1 - root.shimmerPhase)) * 4) * root.shimmerPhase * 0.7
            : 0
          return Math.min(1, wave + shimmer)
        }
      }
    }
  }

  Item {
    id: boltLayer
    anchors.fill: parent
    z: 2
    visible: root.boltAlpha > 0.02
    opacity: root.boltAlpha

    Repeater {
      model: [
        { dx: 0, dy: 0, w: 2, h: 10 },
        { dx: -3, dy: 9, w: 4, h: 2 },
        { dx: -4, dy: 10, w: 2, h: 12 },
        { dx: -3, dy: 21, w: 6, h: 2 },
        { dx: 1, dy: 22, w: 2, h: 14 },
        { dx: -2, dy: 35, w: 4, h: 2 },
        { dx: -2, dy: 36, w: 1, h: 12 }
      ]
      Rectangle {
        required property var modelData
        antialiasing: false
        x: Math.round(root.width * root.boltX) + modelData.dx
        y: modelData.dy + 2
        width: modelData.w
        height: modelData.h
        color: root.look === "candy" ? root.foreground : root.skyAccent
      }
    }
  }

  Rectangle {
    anchors.fill: parent
    z: 2
    visible: root.flashAlpha > 0.005
    opacity: root.flashAlpha
    color: root.look === "candy" ? root.foreground : root.skyAccent
  }

  Item {
    id: particleLayer
    anchors.fill: parent
    z: 3
  }

  Item {
    id: driftLayer
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    height: Style.space(12)
    z: 4
    visible: root.driftLevel > 0.01

    Repeater {
      model: 14
      Rectangle {
        required property int index
        antialiasing: false
        readonly property real moundFactor: 0.45 + 0.55 * Math.abs(Math.sin(index * 1.15 + 0.6))
        width: Math.ceil(parent.width / 14) + 2
        height: Math.max(1, Math.round(root.driftLevel * moundFactor * Style.space(7)))
        x: Math.round(index * (parent.width / 14))
        anchors.bottom: parent.bottom
        radius: 1
        color: root.look === "frost" ? "#DCF2FF" : root.foreground
        opacity: 0.24 + root.driftLevel * 0.34
      }
    }
  }

  Rectangle {
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    height: 1
    z: 4
    color: Util.alpha(root.animatedAccent, root.pausedSky ? 0.12 : 0.26)
  }

  MouseArea {
    id: stageMouse
    anchors.fill: parent
    z: 5
    enabled: !Style.reduceMotion
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton
    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    onEntered: {
      root.cursorInside = true
      root.pointerEntered()
    }
    onExited: root.cursorInside = false
    onPositionChanged: function(mouse) {
      root.cursorX = mouse.x
      root.cursorInside = true
    }
    onClicked: function(mouse) {
      if ((mouse.modifiers & Qt.ShiftModifier) !== 0) {
        root.slowMotion = !root.slowMotion
        return
      }
      root.triggerBurst(mouse.x)
    }
  }

  Rectangle {
    anchors.left: parent.left
    anchors.top: parent.top
    anchors.bottom: parent.bottom
    width: Math.min(parent.width, Style.space(230))
    z: 5
    enabled: false
    gradient: Gradient {
      orientation: Gradient.Horizontal
      GradientStop { position: 0.0; color: root.LayoutMirroring.enabled ? "transparent" : Util.alpha(Commons.Color.popups.background, 0.52) }
      GradientStop { position: root.LayoutMirroring.enabled ? 0.28 : 0.72; color: Util.alpha(Commons.Color.popups.background, 0.24) }
      GradientStop { position: 1.0; color: root.LayoutMirroring.enabled ? Util.alpha(Commons.Color.popups.background, 0.52) : "transparent" }
    }
  }

  Item {
    id: heroSlot
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    anchors.leftMargin: Style.space(12)
    anchors.rightMargin: Style.space(12)
    implicitHeight: childrenRect.height
    z: 6
  }

  Row {
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    anchors.rightMargin: Style.space(8)
    anchors.bottomMargin: Style.space(5)
    spacing: Style.space(6)
    z: 7
    enabled: false

    Text {
      textFormat: Text.PlainText
      text: root.previewLabel
      visible: opacity > 0.02
      opacity: root.previewing && root.previewLabel !== "" ? 0.78 : 0
      color: root.animatedAccent
      font.family: root.fontFamily
      font.pixelSize: Math.max(9, Style.font.caption - 1)
      font.bold: true
      font.letterSpacing: 1.0

      Behavior on opacity { NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }
    }

    Text {
      textFormat: Text.PlainText
      text: "0.25\u00d7"
      visible: opacity > 0.02
      opacity: root.slowMotion ? 0.85 : 0
      color: root.animatedAccent
      font.family: root.fontFamily
      font.pixelSize: Math.max(9, Style.font.caption - 1)
      font.bold: true
      font.letterSpacing: 0.8

      Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
    }
  }

  Component {
    id: dropRectComp
    Rectangle {
      visible: false
      antialiasing: false
      radius: 0.5
    }
  }

  Component {
    id: dropGlyphComp
    Text {
      visible: false
      textFormat: Text.PlainText
      font.family: root.fontFamily
      font.pixelSize: 10
    }
  }

  Component {
    id: splashRectComp
    Rectangle {
      visible: false
      antialiasing: false
    }
  }
}
