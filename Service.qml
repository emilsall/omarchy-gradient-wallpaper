import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons as Commons
import "GradientModel.js" as Model

Item {
  id: root

  property var shell: null
  property var manifest: null

  readonly property string homeDir: Quickshell.env("HOME")
  readonly property string stateDir: homeDir + "/.local/state/omarchy/gradient-wallpaper"
  readonly property string stateFile: stateDir + "/state.json"
  readonly property string exportDir: homeDir + "/Pictures/Gradient Wallpapers"
  readonly property string currentOmarchyDir: homeDir + "/.local/state/omarchy/current"
  readonly property string themeDir: currentOmarchyDir + "/theme"
  readonly property string themeGenFile: currentOmarchyDir + "/theme.generation"
  readonly property string themeNameFile: currentOmarchyDir + "/theme.name"

  // --- Settings synchronized from shell.json via BarWidget ---
  property bool pluginEnabled: true
  property string monitorMode: "all"       // "all" | "per-screen" | "specific"
  property string targetMonitor: ""
  property string autoRotateMode: "off"    // "off" | "login" | "15m" | "30m" | "1h" | "3h" | "6h" | "24h"
  property string autoRotateSource: "random" // "random" | "theme" | "favorites" | "presets"
  property bool themeSync: false
  property bool liveAnimate: false
  property real animationSpeed: 1.0

  // --- Persisted runtime state ---
  property var activeGradient: Model.defaultGradient()
  property var screenGradients: ({})       // { "<outputName>": gradient } for per-screen mode
  property string editingScreen: ""        // selected output when monitorMode === "per-screen"
  property var favorites: []
  property double lastRotatedAt: 0
  property int stateRevision: 0
  property int transitionToken: 0
  property bool transitionAnimated: true

  // --- Omarchy theme state ---
  property string themeName: ""
  property var themeColors: ({})
  property var themeColorList: []
  property string lastThemeGeneration: ""
  property bool themeLoaded: false

  // --- Internal lifecycle flags ---
  property bool stateLoaded: false
  property bool settingsConfigured: false
  property bool loginRotationHandled: false
  property string pendingSavePayload: ""

  // Reference to host BarWidget so IPC toggle can persist to shell.json cleanly
  property var hostWidget: null
  property var screenCanvasMap: ({})
  property string pendingIpcExportPath: ""

  function registerScreenCanvas(screenName, canvasItem) {
    var map = Object.assign({}, root.screenCanvasMap || {})
    map[screenName] = canvasItem
    root.screenCanvasMap = map
  }

  function exportScreenPng(destPath) {
    var names = root.screenNames()
    var targetName = root.monitorMode === "specific" && root.targetMonitor !== ""
      ? root.targetMonitor
      : (root.editingScreen !== "" ? root.editingScreen : (names.length > 0 ? names[0] : ""))
    var canvas = root.screenCanvasMap ? root.screenCanvasMap[targetName] : null
    if (!canvas && names.length > 0 && root.screenCanvasMap) {
      canvas = root.screenCanvasMap[names[0]]
    }
    if (!canvas) return ""
    var outPath = destPath && String(destPath).trim() !== ""
      ? String(destPath).trim()
      : (root.exportDir + "/" + Model.makeExportFilename(root.activeGradient.name))
    root.pendingIpcExportPath = outPath
    ipcExportDirProc.command = ["bash", "-c", "mkdir -p -- \"$(dirname -- \"$1\")\"", "gw-mkdir", outPath]
    ipcExportDirProc.running = true
    return outPath
  }

  Process {
    id: ipcExportDirProc
    onExited: function(exitCode) {
      if (exitCode !== 0 || root.pendingIpcExportPath === "") return
      var names = root.screenNames()
      var targetName = root.monitorMode === "specific" && root.targetMonitor !== ""
        ? root.targetMonitor
        : (root.editingScreen !== "" ? root.editingScreen : (names.length > 0 ? names[0] : ""))
      var canvas = root.screenCanvasMap ? root.screenCanvasMap[targetName] : null
      if (!canvas && names.length > 0 && root.screenCanvasMap) canvas = root.screenCanvasMap[names[0]]
      if (!canvas) return
      var sz = root.primaryExportSize()
      var savePath = root.pendingIpcExportPath
      root.pendingIpcExportPath = ""
      canvas.grabToImage(function(res) {
        res.saveToFile(savePath)
      }, sz)
    }
  }

  readonly property var currentEditedGradient: {
    var _rev = root.stateRevision
    if (root.monitorMode === "per-screen" && root.editingScreen !== "") {
      var sg = root.screenGradients[root.editingScreen]
      if (sg) return sg
    }
    return root.activeGradient
  }

  function screenNames() {
    var out = []
    var screens = Quickshell.screens
    if (!screens) return out
    for (var i = 0; i < screens.length; i++) {
      var n = String(screens[i].name || "")
      if (n !== "") out.push(n)
    }
    return out
  }

  function primaryExportSize() {
    var screens = Quickshell.screens
    if (screens && screens.length > 0) {
      var target = screens[0]
      var wantName = root.monitorMode === "specific"
        ? root.targetMonitor
        : (root.monitorMode === "per-screen" ? root.editingScreen : "")
      if (wantName !== "") {
        for (var i = 0; i < screens.length; i++) {
          if (String(screens[i].name || "") === wantName) {
            target = screens[i]
            break
          }
        }
      }
      var dpr = Math.max(1, Number(target.devicePixelRatio || 1))
      var w = Math.round(Math.max(1280, (target.width || 1920) * dpr))
      var h = Math.round(Math.max(720, (target.height || 1080) * dpr))
      return Qt.size(w, h)
    }
    return Qt.size(2560, 1440)
  }

  function gradientForScreen(screenName) {
    var _rev = root.stateRevision
    if (root.monitorMode === "per-screen") {
      var map = root.screenGradients || {}
      if (map[screenName]) return map[screenName]
    }
    return root.activeGradient
  }

  function screenShouldShow(screenName) {
    if (!root.pluginEnabled || !root.stateLoaded) return false
    if (root.monitorMode === "specific") {
      if (root.targetMonitor === "") return true
      return String(screenName || "") === root.targetMonitor
    }
    return true
  }

  function ensurePerScreenGradients() {
    var names = root.screenNames()
    if (names.length === 0) return
    if (root.editingScreen === "" || names.indexOf(root.editingScreen) < 0) {
      root.editingScreen = names[0]
    }
    if (root.monitorMode !== "per-screen") return
    var map = Object.assign({}, root.screenGradients || {})
    var changed = false
    for (var i = 0; i < names.length; i++) {
      var n = names[i]
      if (!map[n]) {
        map[n] = i === 0 ? Model.cloneGradient(root.activeGradient) : Model.generateRandomGradient()
        changed = true
      }
    }
    if (changed) {
      root.screenGradients = map
      root.bumpState(false)
      root.scheduleSave()
    }
  }

  function configure(settings) {
    var s = settings || {}
    var prevMode = root.monitorMode
    root.pluginEnabled = String(s.enabled !== undefined ? s.enabled : "On") !== "Off"
    var mm = String(s.monitorMode || "all")
    root.monitorMode = (mm === "per-screen" || mm === "specific") ? mm : "all"
    root.targetMonitor = String(s.targetMonitor || "")
    root.autoRotateMode = String(s.autoRotateMode || "off")
    root.autoRotateSource = String(s.autoRotateSource || "random")
    root.themeSync = String(s.themeSync || "Off") === "On"
    root.liveAnimate = String(s.animate || "Off") === "On"
    var spd = Number(s.animationSpeed)
    if (isNaN(spd)) root.animationSpeed = 1.0
    else if (spd > 5) root.animationSpeed = Math.max(0.2, Math.min(2.5, spd / 100.0))
    else root.animationSpeed = Math.max(0.2, Math.min(2.5, spd))
    root.settingsConfigured = true

    if (root.monitorMode === "per-screen" && prevMode !== "per-screen") {
      root.ensurePerScreenGradients()
    }
    if (root.monitorMode === "specific" && root.targetMonitor === "") {
      var names = root.screenNames()
      if (names.length > 0) root.targetMonitor = names[0]
    }

    root.maybeRunInitialRotation()
  }

  function bumpState(animated) {
    root.transitionAnimated = animated !== false
    root.transitionToken = root.transitionToken + 1
    root.stateRevision = root.stateRevision + 1
  }

  function applyGradient(grad, animated, targetScreenName) {
    var normalized = Model.normalizeGradient(grad)
    if (root.monitorMode === "per-screen") {
      var scr = targetScreenName || root.editingScreen
      if (!scr) {
        var names = root.screenNames()
        scr = names.length > 0 ? names[0] : ""
      }
      if (scr !== "") {
        var map = Object.assign({}, root.screenGradients || {})
        map[scr] = normalized
        root.screenGradients = map
        if (scr === root.editingScreen || root.editingScreen === "") {
          root.editingScreen = scr
          root.activeGradient = normalized
        }
      } else {
        root.activeGradient = normalized
      }
    } else {
      root.activeGradient = normalized
    }
    root.bumpState(animated !== false)
    root.scheduleSave()
  }

  function updateEditedField(mutator, animated, detachTheme) {
    var copy = Model.cloneGradient(root.currentEditedGradient)
    var wasTheme = copy.id === "omarchy-theme"
    mutator(copy)
    if (detachTheme !== false || !wasTheme) {
      copy.id = ""
      if (!copy.name || copy.name === "" || copy.name.indexOf("Random") === 0 || copy.name.indexOf("Theme") === 0) {
        copy.name = "Custom"
      }
    }
    root.applyGradient(copy, animated === true)
  }

  function randomize(allScreensInPerScreenMode) {
    if (root.monitorMode === "per-screen" && allScreensInPerScreenMode) {
      var names = root.screenNames()
      var map = Object.assign({}, root.screenGradients || {})
      for (var i = 0; i < names.length; i++) {
        map[names[i]] = Model.generateRandomGradient()
      }
      root.screenGradients = map
      if (names.length > 0 && map[root.editingScreen]) {
        root.activeGradient = map[root.editingScreen]
      }
      root.bumpState(true)
      root.scheduleSave()
      return
    }
    root.applyGradient(Model.generateRandomGradient(), true)
  }

  function shuffleSeed() {
    var copy = Model.cloneGradient(root.currentEditedGradient)
    copy.seed = Model.randomSeed()
    root.applyGradient(copy, true)
  }

  function isThemeGradient(g) {
    return !!(g && String(g.id || "") === "omarchy-theme")
  }

  function expectedThemeGradientName() {
    return root.themeName ? ("Theme · " + root.themeName) : "Omarchy Theme"
  }

  function refreshThemeBoundGradients(isLiveSwitch) {
    if (!root.pluginEnabled || !root.stateLoaded || !root.themeLoaded) return
    var expectedName = root.expectedThemeGradientName()

    if (root.monitorMode === "per-screen") {
      var names = root.screenNames()
      var map = Object.assign({}, root.screenGradients || {})
      var changed = false
      for (var i = 0; i < names.length; i++) {
        var scr = names[i]
        var cur = map[scr]
        var bound = root.isThemeGradient(cur)
        var shouldUpdate = isLiveSwitch
          ? (root.themeSync || bound)
          : (bound && cur.name !== expectedName)
        if (shouldUpdate) {
          var keep = bound ? cur : null
          map[scr] = Model.generateThemeGradient(root.themeColors, root.themeName, i > 0, keep)
          changed = true
        }
      }
      if (changed) {
        root.screenGradients = map
        if (root.editingScreen && map[root.editingScreen]) {
          root.activeGradient = map[root.editingScreen]
        } else if (names.length > 0 && map[names[0]]) {
          root.activeGradient = map[names[0]]
        }
        root.bumpState(isLiveSwitch)
        root.scheduleSave()
      }
      return
    }

    var activeIsTheme = root.isThemeGradient(root.activeGradient)
    var shouldUpdateActive = isLiveSwitch
      ? (root.themeSync || activeIsTheme)
      : (activeIsTheme && root.activeGradient.name !== expectedName)
    if (shouldUpdateActive) {
      var keepParams = activeIsTheme ? root.activeGradient : null
      var next = Model.generateThemeGradient(root.themeColors, root.themeName, false, keepParams)
      root.applyGradient(next, isLiveSwitch)
    }
  }

  function applyFromTheme(randomizeSubset) {
    var keep = root.isThemeGradient(root.currentEditedGradient) ? root.currentEditedGradient : null
    var g = Model.generateThemeGradient(
      root.themeColors,
      root.themeName,
      randomizeSubset === true,
      keep
    )
    root.applyGradient(g, true)
  }

  function applyPreset(preset) {
    root.applyGradient(Model.cloneGradient(preset), true)
  }

  function nextPreset() {
    var cur = root.currentEditedGradient
    var idx = -1
    for (var i = 0; i < Model.PRESETS.length; i++) {
      if (cur && cur.id && Model.PRESETS[i].id === cur.id) {
        idx = i
        break
      }
    }
    var next = Model.PRESETS[(idx + 1) % Model.PRESETS.length]
    root.applyPreset(next)
    return next.name
  }

  function nextFavorite() {
    var favs = root.favorites || []
    if (favs.length === 0) return ""
    var cur = root.currentEditedGradient
    var idx = -1
    for (var i = 0; i < favs.length; i++) {
      if (Model.gradientsEqual(cur, favs[i])) {
        idx = i
        break
      }
    }
    var next = favs[(idx + 1) % favs.length]
    root.applyGradient(Model.cloneGradient(next), true)
    return next.name || "Favorite"
  }

  function isCurrentFavorited() {
    var _rev = root.stateRevision
    var cur = root.currentEditedGradient
    var favs = root.favorites || []
    for (var i = 0; i < favs.length; i++) {
      if (Model.gradientsEqual(cur, favs[i])) return true
    }
    return false
  }

  function saveFavorite(customName) {
    var cur = Model.cloneGradient(root.currentEditedGradient)
    var name = String(customName || "").trim()
    if (!name) {
      name = (cur.name && cur.name !== "Custom" && cur.name !== "Random")
        ? cur.name
        : ("Gradient " + ((root.favorites ? root.favorites.length : 0) + 1))
    }
    cur.id = "fav-" + Date.now() + "-" + Math.floor(Math.random() * 1000)
    cur.name = name

    var next = Model.toArray(root.favorites)
    next.unshift(cur)
    if (next.length > 48) next = next.slice(0, 48)
    root.favorites = next
    root.stateRevision = root.stateRevision + 1
    root.scheduleSave()
    return cur
  }

  function removeFavorite(favId) {
    var favs = root.favorites || []
    var next = []
    for (var i = 0; i < favs.length; i++) {
      if (favs[i].id !== favId) next.push(favs[i])
    }
    root.favorites = next
    root.stateRevision = root.stateRevision + 1
    root.scheduleSave()
  }

  function renameFavorite(favId, newName) {
    var trimmed = String(newName || "").trim()
    if (!trimmed) return
    var favs = root.favorites || []
    var next = []
    for (var i = 0; i < favs.length; i++) {
      var item = Model.cloneGradient(favs[i])
      if (item.id === favId) item.name = trimmed
      next.push(item)
    }
    root.favorites = next
    root.stateRevision = root.stateRevision + 1
    root.scheduleSave()
  }

  function pickRotationGradient(avoidGradient) {
    var source = root.autoRotateSource || "random"
    if (source === "theme") {
      return Model.generateThemeGradient(root.themeColors, root.themeName, true, null)
    }
    if (source === "favorites") {
      var favs = root.favorites || []
      if (favs.length > 0) {
        if (favs.length === 1) return Model.cloneGradient(favs[0])
        var candidates = favs.filter(function(f) { return !Model.gradientsEqual(f, avoidGradient) })
        var pool = candidates.length > 0 ? candidates : favs
        return Model.cloneGradient(pool[Math.floor(Math.random() * pool.length)])
      }
      source = "presets"
    }
    if (source === "presets") {
      var presetCandidates = Model.PRESETS.filter(function(p) { return !Model.gradientsEqual(p, avoidGradient) })
      var presetPool = presetCandidates.length > 0 ? presetCandidates : Model.PRESETS
      return Model.cloneGradient(presetPool[Math.floor(Math.random() * presetPool.length)])
    }
    return Model.generateRandomGradient()
  }

  function performAutoRotation() {
    if (!root.pluginEnabled) return
    if (root.monitorMode === "per-screen") {
      var names = root.screenNames()
      var map = Object.assign({}, root.screenGradients || {})
      for (var i = 0; i < names.length; i++) {
        map[names[i]] = root.pickRotationGradient(map[names[i]])
      }
      root.screenGradients = map
      if (root.editingScreen && map[root.editingScreen]) {
        root.activeGradient = map[root.editingScreen]
      } else if (names.length > 0) {
        root.activeGradient = map[names[0]]
      }
      root.lastRotatedAt = Date.now()
      root.bumpState(true)
      root.scheduleSave()
      return
    }
    root.lastRotatedAt = Date.now()
    root.applyGradient(root.pickRotationGradient(root.activeGradient), true)
  }

  function maybeRunInitialRotation() {
    if (!root.stateLoaded || !root.settingsConfigured || root.loginRotationHandled) return
    if (!root.pluginEnabled) return
    if (root.autoRotateSource === "theme" && !root.themeLoaded) return

    root.loginRotationHandled = true
    if (root.autoRotateMode === "login") {
      root.performAutoRotation()
      return
    }
    var intervalMs = Model.scheduleIntervalMs(root.autoRotateMode)
    if (intervalMs > 0 && (Date.now() - root.lastRotatedAt) >= intervalMs) {
      root.performAutoRotation()
    }
  }

  function setPluginEnabledViaShell(wantEnabled) {
    var val = wantEnabled ? "On" : "Off"
    root.pluginEnabled = wantEnabled
    if (root.hostWidget && typeof root.hostWidget.setEnabledSetting === "function") {
      root.hostWidget.setEnabledSetting(val)
    }
  }

  // --- Periodic auto-rotate check (robust across system suspend) ---
  Timer {
    id: rotationCheckTimer
    interval: 60000
    repeat: true
    running: root.pluginEnabled && Model.scheduleIntervalMs(root.autoRotateMode) > 0
    onTriggered: {
      var intervalMs = Model.scheduleIntervalMs(root.autoRotateMode)
      if (intervalMs > 0 && (Date.now() - root.lastRotatedAt) >= intervalMs) {
        root.performAutoRotation()
      }
    }
  }

  // --- Debounced atomic state persistence ---
  Timer {
    id: saveTimer
    interval: 180
    repeat: false
    onTriggered: root.flushSave()
  }

  function scheduleSave() {
    saveTimer.restart()
  }

  function flushSave() {
    var payload = JSON.stringify({
      version: 1,
      activeGradient: root.activeGradient,
      screenGradients: root.screenGradients,
      editingScreen: root.editingScreen,
      favorites: root.favorites,
      lastRotatedAt: root.lastRotatedAt
    }, null, 2)

    if (stateWriter.running) {
      root.pendingSavePayload = payload
      return
    }
    root.pendingSavePayload = ""
    stateWriter.command = [
      "bash", "-c",
      "mkdir -p -- \"$1\" && printf '%s\\n' \"$3\" > \"$2.tmp\" && mv -f -- \"$2.tmp\" \"$2\"",
      "gradient-wallpaper-save",
      root.stateDir,
      root.stateFile,
      payload
    ]
    stateWriter.running = true
  }

  Process {
    id: stateWriter
    onExited: {
      if (root.pendingSavePayload !== "") {
        var next = root.pendingSavePayload
        root.pendingSavePayload = ""
        stateWriter.command = [
          "bash", "-c",
          "mkdir -p -- \"$1\" && printf '%s\\n' \"$3\" > \"$2.tmp\" && mv -f -- \"$2.tmp\" \"$2\"",
          "gradient-wallpaper-save",
          root.stateDir,
          root.stateFile,
          next
        ]
        stateWriter.running = true
      }
    }
  }

  Process {
    id: stateReader
    command: ["bash", "-c", "[[ -f \"$1\" ]] && cat -- \"$1\"", "gradient-wallpaper-load", root.stateFile]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var raw = String(text || "").trim()
        if (raw !== "") {
          try {
            var parsed = JSON.parse(raw)
            if (parsed.activeGradient) {
              root.activeGradient = Model.normalizeGradient(parsed.activeGradient)
            }
            if (parsed.screenGradients && typeof parsed.screenGradients === "object") {
              var cleanMap = {}
              for (var k in parsed.screenGradients) {
                cleanMap[k] = Model.normalizeGradient(parsed.screenGradients[k])
              }
              root.screenGradients = cleanMap
            }
            if (parsed.editingScreen) root.editingScreen = String(parsed.editingScreen)
            if (Array.isArray(parsed.favorites)) {
              var favs = []
              for (var i = 0; i < parsed.favorites.length; i++) {
                favs.push(Model.normalizeGradient(parsed.favorites[i]))
              }
              root.favorites = favs
            }
            if (parsed.lastRotatedAt) root.lastRotatedAt = Number(parsed.lastRotatedAt) || 0
          } catch (e) {}
        }
        root.stateLoaded = true
        root.ensurePerScreenGradients()
        root.bumpState(false)
        root.refreshThemeBoundGradients(false)
        root.maybeRunInitialRotation()
      }
    }
  }

  // --- Omarchy theme reader & live watcher ---
  function readTheme() {
    if (!themeReader.running) themeReader.running = true
  }

  Process {
    id: themeReader
    command: [
      "bash", "-c",
      "printf 'NAME:%s\\n' \"$(cat \"$1\" 2>/dev/null || true)\"; printf 'GEN:%s\\n' \"$(cat \"$2\" 2>/dev/null || true)\"; cat \"$3\" 2>/dev/null || true",
      "gradient-wallpaper-theme",
      root.themeNameFile,
      root.themeGenFile,
      root.themeDir + "/colors.toml"
    ]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var raw = String(text || "")
        var lines = raw.split(/\r?\n/)
        var tName = ""
        var tGen = ""
        var bodyLines = []
        for (var i = 0; i < lines.length; i++) {
          if (i === 0 && lines[i].indexOf("NAME:") === 0) tName = lines[i].slice(5).trim()
          else if (i === 1 && lines[i].indexOf("GEN:") === 0) tGen = lines[i].slice(4).trim()
          else bodyLines.push(lines[i])
        }
        var colorsMap = Model.parseThemeColorsToml(bodyLines.join("\n"))
        var prevName = root.themeName
        var prevGen = root.lastThemeGeneration
        root.themeName = tName
        root.themeColors = colorsMap
        root.themeColorList = Model.uniqueHexList([
          colorsMap.background,
          colorsMap.lighter_background,
          colorsMap.accent,
          colorsMap.red,
          colorsMap.orange,
          colorsMap.yellow,
          colorsMap.green,
          colorsMap.cyan,
          colorsMap.blue,
          colorsMap.magenta,
          colorsMap.foreground
        ].filter(function(x) { return !!x }))
        root.lastThemeGeneration = tGen
        var wasLoaded = root.themeLoaded
        root.themeLoaded = true

        var switched = wasLoaded && (
          (tGen !== "" && prevGen !== "" && tGen !== prevGen) ||
          (tName !== "" && prevName !== "" && tName !== prevName)
        )
        if (switched) {
          root.refreshThemeBoundGradients(true)
        } else {
          root.refreshThemeBoundGradients(false)
        }
        root.maybeRunInitialRotation()
      }
    }
  }

  Timer {
    id: themeRefreshDebounce
    interval: 120
    repeat: false
    onTriggered: root.readTheme()
  }

  // Watch the directory (catches atomic rename/mv of theme.generation and theme/)
  FileView {
    id: themeDirWatcher
    path: root.currentOmarchyDir
    watchChanges: true
    printErrors: false
    onFileChanged: themeRefreshDebounce.restart()
  }

  // Also react immediately when Omarchy Shell pushes a live theme update to Commons.Color
  Connections {
    target: Commons.Color
    function onThemeShellValuesChanged() { themeRefreshDebounce.restart() }
    function onAccentChanged() { themeRefreshDebounce.restart() }
    function onBackgroundChanged() { themeRefreshDebounce.restart() }
  }

  // --- IPC Handler for Hyprland keybinds & CLI control ---
  IpcHandler {
    target: "emilsall.gradient-wallpaper"

    function randomize(): string {
      root.randomize(true)
      return "ok"
    }

    function shuffle(): string {
      root.shuffleSeed()
      return "ok"
    }

    function theme(): string {
      root.applyFromTheme(true)
      return "ok"
    }

    function nextPreset(): string {
      return root.nextPreset()
    }

    function nextFavorite(): string {
      var name = root.nextFavorite()
      return name !== "" ? name : "no-favorites"
    }

    function toggle(): string {
      root.setPluginEnabledViaShell(!root.pluginEnabled)
      return root.pluginEnabled ? "on" : "off"
    }

    function setEnabled(state: string): string {
      var on = String(state || "").toLowerCase() !== "off" && state !== "0" && state !== "false"
      root.setPluginEnabledViaShell(on)
      return root.pluginEnabled ? "on" : "off"
    }

    function applyPreset(presetId: string): string {
      for (var i = 0; i < Model.PRESETS.length; i++) {
        if (Model.PRESETS[i].id === presetId) {
          root.applyPreset(Model.PRESETS[i])
          return Model.PRESETS[i].name
        }
      }
      return "not-found"
    }

    function togglePanel(): string {
      if (root.hostWidget && typeof root.hostWidget.toggle === "function") {
        root.hostWidget.toggle()
        return "ok"
      }
      return "unavailable"
    }

    function openTab(tabName: string): string {
      if (root.hostWidget && typeof root.hostWidget.openTab === "function") {
        root.hostWidget.openTab(String(tabName || "presets"))
        return "ok"
      }
      return "unavailable"
    }

    function closePanel(): string {
      if (root.hostWidget && typeof root.hostWidget.close === "function") {
        root.hostWidget.close()
        return "ok"
      }
      return "unavailable"
    }

    function exportPng(destPath: string): string {
      var p = root.exportScreenPng(destPath)
      return p !== "" ? p : "unavailable"
    }
  }

  Component.onCompleted: {
    stateReader.running = true
    readTheme()
  }

  // --- Wayland Background Layer per Screen (with smooth 420ms crossfade & fade-out) ---
  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: bgWin
      required property var modelData
      readonly property string screenName: String(modelData.name || "")
      readonly property bool shouldShow: root.screenShouldShow(screenName)

      screen: modelData
      visible: bgWin.shouldShow || layerFade.running || layerOpacity > 0.001
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      anchors { top: true; bottom: true; left: true; right: true }
      WlrLayershell.namespace: "omarchy-gradient-wallpaper"
      WlrLayershell.layer: WlrLayer.Background
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

      property real layerOpacity: shouldShow ? 1.0 : 0.0
      property var slotAGrad: root.gradientForScreen(screenName)
      property var slotBGrad: root.gradientForScreen(screenName)
      property bool aOnTop: true
      property real crossfadeOpacity: 1.0

      onShouldShowChanged: {
        layerFade.stop()
        layerFade.to = shouldShow ? 1.0 : 0.0
        layerFade.start()
      }

      NumberAnimation {
        id: layerFade
        target: bgWin
        property: "layerOpacity"
        duration: 420
        easing.type: Easing.InOutCubic
      }

      NumberAnimation {
        id: crossfadeAnim
        target: bgWin
        property: "crossfadeOpacity"
        from: 0.0
        to: 1.0
        duration: 420
        easing.type: Easing.InOutCubic
      }

      function syncScreenGradient(animated) {
        var next = root.gradientForScreen(bgWin.screenName)
        var currentTop = bgWin.aOnTop ? bgWin.slotAGrad : bgWin.slotBGrad
        if (Model.gradientsEqual(currentTop, next)) return

        if (!animated || !bgWin.visible) {
          crossfadeAnim.stop()
          if (bgWin.aOnTop) bgWin.slotAGrad = Model.cloneGradient(next)
          else bgWin.slotBGrad = Model.cloneGradient(next)
          bgWin.crossfadeOpacity = 1.0
          return
        }

        // Snap any in-flight fade before starting the next crossfade
        if (crossfadeAnim.running) {
          crossfadeAnim.stop()
          bgWin.crossfadeOpacity = 1.0
        }
        if (bgWin.aOnTop) {
          bgWin.slotBGrad = Model.cloneGradient(next)
          bgWin.aOnTop = false
        } else {
          bgWin.slotAGrad = Model.cloneGradient(next)
          bgWin.aOnTop = true
        }
        crossfadeAnim.restart()
      }

      Connections {
        target: root
        function onTransitionTokenChanged() {
          bgWin.syncScreenGradient(root.transitionAnimated)
        }
        function onMonitorModeChanged() {
          bgWin.syncScreenGradient(true)
        }
      }

      Item {
        id: screenLayerRoot
        anchors.fill: parent
        opacity: bgWin.layerOpacity

        Component.onCompleted: root.registerScreenCanvas(bgWin.screenName, screenLayerRoot)

        GradientCanvas {
          id: canvasA
          anchors.fill: parent
          colors: bgWin.slotAGrad.colors
          chaos: bgWin.slotAGrad.chaos
          grain: bgWin.slotAGrad.grain
          seed: bgWin.slotAGrad.seed
          animated: root.liveAnimate && bgWin.shouldShow
          animationSpeed: root.animationSpeed
          z: bgWin.aOnTop ? 1 : 0
          opacity: bgWin.aOnTop ? bgWin.crossfadeOpacity : 1.0
          visible: opacity > 0.001
        }

        GradientCanvas {
          id: canvasB
          anchors.fill: parent
          colors: bgWin.slotBGrad.colors
          chaos: bgWin.slotBGrad.chaos
          grain: bgWin.slotBGrad.grain
          seed: bgWin.slotBGrad.seed
          animated: root.liveAnimate && bgWin.shouldShow
          animationSpeed: root.animationSpeed
          z: bgWin.aOnTop ? 0 : 1
          opacity: bgWin.aOnTop ? 1.0 : bgWin.crossfadeOpacity
          visible: opacity > 0.001
        }
      }
    }
  }
}
