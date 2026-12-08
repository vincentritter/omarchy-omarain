import QtQuick
import qs.Commons
import qs.Commons as Commons

Item {
  id: root

  property real iconSize: Style.font.icon
  property color color: Commons.Color.foreground
  property bool snow: false
  property bool animated: false
  property bool paused: false
  property real fallRate: 1.0
  property real windLean: 0

  readonly property real u: iconSize / 32
  readonly property bool motionLive: animated && !paused && !Style.reduceMotion
  readonly property real effectiveRate: Math.max(0.25, Math.min(2.6, fallRate))

  property real t: 0
  property real arrivalOffset: 0
  property real pulseScale: 1.0

  function playArrival() {
    if (Style.reduceMotion) return
    arrivalAnim.restart()
  }

  function playPulse() {
    if (Style.reduceMotion) return
    pulseAnim.restart()
  }

  implicitWidth: iconSize
  implicitHeight: iconSize
  width: iconSize
  height: iconSize
  clip: animated

  SequentialAnimation {
    id: arrivalAnim
    NumberAnimation {
      target: root
      property: "arrivalOffset"
      from: -4
      to: 0
      duration: Style.duration(220)
      easing.type: Easing.OutCubic
    }
  }

  SequentialAnimation {
    id: pulseAnim
    NumberAnimation {
      target: root
      property: "pulseScale"
      from: 0.86
      to: 1.0
      duration: Style.duration(220)
      easing.type: Easing.Bezier
      easing.bezierCurve: Style.easeOut
    }
  }

  FrameAnimation {
    running: root.motionLive
    onTriggered: {
      var dt = Math.min(0.05, Math.max(0, frameTime))
      root.t += dt * root.effectiveRate
    }
  }

  Item {
    id: markLayer
    anchors.fill: parent
    transformOrigin: Item.Center
    scale: root.pulseScale
    transform: Translate { y: root.arrivalOffset * root.u }

    component Drop: Rectangle {
      property real px
      property real py
      property real pw
      property real ph
      property real pr
      property real po: 1
      property bool falling: true
      property real speed: 14
      property real phase: 0

      readonly property real cycleY: {
        if (!falling || !root.motionLive) return py
        var span = 30
        var v = (py + root.t * speed + phase * span) % span
        if (v < 0) v += span
        return v - 4
      }
      readonly property real edgeFade: {
        if (!falling || !root.motionLive) return 1
        var topFade = Math.max(0, Math.min(1, (cycleY + 4) / 6))
        var botFade = Math.max(0, Math.min(1, (26 - cycleY) / 6))
        return topFade * botFade
      }
      readonly property real splashPulse: {
        if (falling || !root.motionLive) return 1
        return 0.55 + 0.45 * Math.sin(root.t * 3.4 + phase * 6.28)
      }

      x: (px + (falling && root.motionLive ? root.windLean * 0.035 : 0)) * root.u
      y: cycleY * root.u
      width: Math.max(1, pw * root.u)
      height: Math.max(1, ph * root.u)
      radius: Math.max(0.5, pr * root.u)
      color: root.color
      opacity: po * edgeFade * splashPulse

      Behavior on y {
        enabled: root.animated && !root.motionLive
        NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic }
      }
      Behavior on x {
        enabled: root.animated && !root.motionLive
        NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic }
      }
    }

    component Flake: Rectangle {
      property real px
      property real py
      property real pw
      property real ph: pw
      property real po: 1
      property bool core: false
      property real phase: 0

      readonly property real driftX: (!core && root.motionLive)
        ? Math.sin(root.t * 1.9 + phase * 6.28) * 1.6 + root.windLean * 0.025
        : 0
      readonly property real driftY: (!core && root.motionLive)
        ? Math.cos(root.t * 1.4 + phase * 6.28) * 1.2
        : 0
      readonly property real twinkle: (!core && root.motionLive)
        ? (0.62 + 0.38 * Math.sin(root.t * 2.8 + phase * 6.28))
        : 1

      x: (px + driftX) * root.u
      y: (py + driftY) * root.u
      width: Math.max(1, pw * root.u)
      height: Math.max(1, ph * root.u)
      radius: Math.max(0.5, 0.5 * root.u)
      color: root.color
      opacity: po * twinkle

      Behavior on x {
        enabled: root.animated && !root.motionLive
        NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic }
      }
      Behavior on y {
        enabled: root.animated && !root.motionLive
        NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic }
      }
    }

    Item {
      id: rainGroup
      anchors.fill: parent
      transformOrigin: Item.Center
      opacity: root.animated ? (root.snow ? 0 : 1) : 1
      scale: root.animated && root.snow ? 0.84 : 1
      visible: root.animated ? opacity > 0.02 : !root.snow
      transform: Translate {
        y: root.animated && root.snow ? 3 * root.u : 0
        Behavior on y {
          enabled: root.animated
          NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic }
        }
      }

      Behavior on opacity {
        enabled: root.animated
        NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic }
      }
      Behavior on scale {
        enabled: root.animated
        NumberAnimation {
          duration: Style.duration(220)
          easing.type: Easing.Bezier
          easing.bezierCurve: Style.easeOut
        }
      }

      Drop { px: 8; py: 6; pw: 3; ph: 6; pr: 0.6; po: 0.38; speed: 12; phase: 0.1 }
      Drop { px: 14.5; py: 4; pw: 4; ph: 9; pr: 0.7; speed: 17; phase: 0.35 }
      Drop { px: 22; py: 8; pw: 2.5; ph: 5; pr: 0.5; po: 0.62; speed: 14; phase: 0.6 }
      Drop { px: 10.5; py: 16; pw: 3; ph: 7; pr: 0.6; po: 0.72; speed: 16; phase: 0.8 }
      Drop { px: 18; py: 15; pw: 2; ph: 4; pr: 0.4; po: 0.45; speed: 13; phase: 0.25 }
      Drop { px: 7; py: 25; pw: 2; ph: 2; pr: 0.4; po: 0.5; falling: false; phase: 0.15 }
      Drop { px: 16; py: 26; pw: 3; ph: 2; pr: 0.4; po: 0.85; falling: false; phase: 0.55 }
      Drop { px: 23; py: 24; pw: 1.5; ph: 1.5; pr: 0.3; po: 0.4; falling: false; phase: 0.85 }
    }

    Item {
      id: snowGroup
      anchors.fill: parent
      transformOrigin: Item.Center
      opacity: root.animated ? (root.snow ? 1 : 0) : 1
      scale: root.animated && !root.snow ? 0.84 : 1
      rotation: root.animated && !root.snow ? -28 : 0
      visible: root.animated ? opacity > 0.02 : root.snow
      transform: Translate {
        y: root.animated && !root.snow ? -3 * root.u : 0
        Behavior on y {
          enabled: root.animated
          NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic }
        }
      }

      Behavior on opacity {
        enabled: root.animated
        NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic }
      }
      Behavior on scale {
        enabled: root.animated
        NumberAnimation {
          duration: Style.duration(220)
          easing.type: Easing.Bezier
          easing.bezierCurve: Style.easeOut
        }
      }
      Behavior on rotation {
        enabled: root.animated
        NumberAnimation {
          duration: Style.duration(260)
          easing.type: Easing.Bezier
          easing.bezierCurve: Style.easeOut
        }
      }

      Item {
        anchors.fill: parent
        transformOrigin: Item.Center
        rotation: root.motionLive ? Math.sin(root.t * 1.25) * 6 : 0

        Behavior on rotation {
          enabled: root.animated && !root.motionLive
          NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic }
        }

        Flake { px: 14.5; py: 7; pw: 3; ph: 13; core: true }
        Flake { px: 9.5; py: 12; pw: 13; ph: 3; core: true }
        Flake { px: 11.5; py: 9; pw: 2.2; po: 0.7; core: true }
        Flake { px: 18.3; py: 9; pw: 2.2; po: 0.7; core: true }
        Flake { px: 11.5; py: 15.8; pw: 2.2; po: 0.7; core: true }
        Flake { px: 18.3; py: 15.8; pw: 2.2; po: 0.7; core: true }
      }

      Flake { px: 6; py: 7; pw: 2.5; po: 0.45; phase: 0.1 }
      Flake { px: 24; py: 6; pw: 2; po: 0.55; phase: 0.35 }
      Flake { px: 7.5; py: 23.5; pw: 3; po: 0.65; phase: 0.55 }
      Flake { px: 15; py: 25; pw: 2.5; po: 0.85; phase: 0.75 }
      Flake { px: 22.5; py: 22.5; pw: 2.5; po: 0.5; phase: 0.92 }
    }
  }
}
