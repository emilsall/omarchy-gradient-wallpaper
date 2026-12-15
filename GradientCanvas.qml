import QtQuick

Item {
  id: root

  property var colors: ["#ed625d", "#42b6c6", "#f79f88", "#b2dfe6", "#03232d"]
  property real chaos: 0.5
  property real grain: 0.5
  property real seed: 42
  property bool animated: false
  property real animationSpeed: 1.0
  // Optional pixel resolution override (used during high-res PNG export)
  property vector2d resolutionOverride: Qt.vector2d(0, 0)

  property real animTime: 0.0

  FrameAnimation {
    id: driftClock
    running: root.animated && root.visible && root.opacity > 0.001
    onTriggered: {
      // Keep drift gentle and serene; wrap cleanly far beyond any session length
      var dt = Math.min(frameTime, 0.05)
      root.animTime = (root.animTime + dt * 0.45 * root.animationSpeed) % 6283.1853
    }
  }

  ShaderEffect {
    id: shader
    anchors.fill: parent

    readonly property var _c: root.colors
    readonly property int _n: _c && _c.length ? _c.length : 0

    readonly property real uSeed: root.seed
    readonly property real uChaos: root.chaos
    readonly property real uGrain: root.grain
    readonly property real uTime: root.animTime
    readonly property real uColorCount: Math.max(2, Math.min(6, _n))
    readonly property vector2d uResolution: root.resolutionOverride.x > 0 && root.resolutionOverride.y > 0
      ? root.resolutionOverride
      : Qt.vector2d(Math.max(1, width), Math.max(1, height))
    readonly property color uColor0: _n > 0 ? Qt.color(String(_c[0])) : Qt.color("#03232d")
    readonly property color uColor1: _n > 1 ? Qt.color(String(_c[1])) : uColor0
    readonly property color uColor2: _n > 2 ? Qt.color(String(_c[2])) : uColor1
    readonly property color uColor3: _n > 3 ? Qt.color(String(_c[3])) : uColor2
    readonly property color uColor4: _n > 4 ? Qt.color(String(_c[4])) : uColor3
    readonly property color uColor5: _n > 5 ? Qt.color(String(_c[5])) : uColor4

    fragmentShader: Qt.resolvedUrl("shaders/gradient.frag.qsb")
  }
}
