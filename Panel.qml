import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "GradientModel.js" as Model

Panel {
  id: root
  moduleName: "emilsall.gradient-wallpaper"
  manageIpc: false

  property var anchorItem: null
  property var hostWidget: null
  property var service: null
  readonly property var barIdentity: hostWidget || root

  readonly property color foreground: bar ? bar.foreground : Commons.Color.foreground
  readonly property color accent: Commons.Color.accent
  readonly property color mutedFg: Qt.darker(foreground, 1.45)
  readonly property color surfaceBg: Commons.Color.popups.background
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family

  // --- Settings mirrored from shell.json ---
  readonly property bool widgetEnabled: setting("enabled", "On") !== "Off"
  readonly property string barSection: setting("barSection", "left")
  readonly property string monitorMode: setting("monitorMode", "all")
  readonly property string targetMonitor: setting("targetMonitor", "")
  readonly property string autoRotateMode: setting("autoRotateMode", "off")
  readonly property string autoRotateSource: setting("autoRotateSource", "random")
  readonly property bool themeSync: setting("themeSync", "Off") === "On"
  readonly property bool liveAnimate: setting("animate", "Off") === "On"
  readonly property int animationSpeed: Math.max(20, Math.min(250, Math.round(Number(setting("animationSpeed", 100)) || 100)))

  // --- UI state ---
  property string activeTab: "presets"
  property int selectedColorIndex: 0
  property string hexDraft: ""
  property real draftH: 0
  property real draftS: 70
  property real draftL: 55
  property string favoriteNameDraft: ""
  property string importDraft: ""
  property string importError: ""
  property string statusNotice: ""
  property bool exporting: false
  property string pendingExportPath: ""
  property size pendingExportSize: Qt.size(2560, 1440)
  property var monitorOptions: []
  property string placementError: ""

  readonly property var activeGradient: {
    var _rev = service ? service.stateRevision : 0
    return service ? service.currentEditedGradient : Model.defaultGradient()
  }
  readonly property var favoritesList: {
    var _rev = service ? service.stateRevision : 0
    return service && service.favorites ? service.favorites : []
  }
  readonly property bool isFavorited: {
    var _rev = service ? service.stateRevision : 0
    return service ? service.isCurrentFavorited() : false
  }
  readonly property var themePreviewGradient: {
    var _c = service ? service.themeColorList : []
    var _n = service ? service.themeName : ""
    return Model.generateThemeGradient(service ? service.themeColors : ({}), _n, false, null)
  }

  readonly property var tabOptions: [
    { value: "presets", label: "Presets" },
    { value: "edit", label: "Edit" },
    { value: "favorites", label: "Favorites" },
    { value: "settings", label: "Settings" }
  ]

  readonly property var sectionOptions: [
    { value: "left", label: "Left" },
    { value: "center", label: "Centre" },
    { value: "right", label: "Right" }
  ]

  function syncColorEditorFromActive() {
    var cols = root.activeGradient && root.activeGradient.colors ? root.activeGradient.colors : Model.DEFAULT_COLORS
    if (root.selectedColorIndex >= cols.length) root.selectedColorIndex = Math.max(0, cols.length - 1)
    var hex = cols[root.selectedColorIndex] || "#42b6c6"
    root.hexDraft = hex
    var hsl = Model.hexToHsl(hex)
    root.draftH = hsl.h
    root.draftS = hsl.s
    root.draftL = hsl.l
  }

  onActiveGradientChanged: syncColorEditorFromActive()
  onSelectedColorIndexChanged: syncColorEditorFromActive()

  function open() {
    refreshMonitors()
    syncColorEditorFromActive()
    controller.show()
  }
  function close() { controller.hide() }
  function toggle() { opened ? close() : open() }

  function switchPanel(direction) {
    if (root.bar && typeof root.bar.switchPanelFrom === "function")
      return root.bar.switchPanelFrom(root.barIdentity, direction)
    return false
  }

  function updateSetting(key, value) {
    var entry = { id: root.moduleName }
    for (var k in root.settings) if (k !== "id") entry[k] = root.settings[k]
    entry[key] = value
    root.settings = entry
    if (root.hostWidget && "settings" in root.hostWidget) root.hostWidget.settings = entry
    if (root.bar && root.bar.shell && typeof root.bar.shell.updateEntryInline === "function")
      root.bar.shell.updateEntryInline(root.moduleName, entry)
    if (root.service && typeof root.service.configure === "function")
      root.service.configure(entry)
  }

  function toggleEnabled() {
    root.updateSetting("enabled", root.widgetEnabled ? "Off" : "On")
  }

  function ensureEnabledForAction() {
    if (!root.widgetEnabled) root.updateSetting("enabled", "On")
  }

  function showNotice(msg) {
    root.statusNotice = msg
    noticeTimer.restart()
  }

  Timer {
    id: noticeTimer
    interval: 3400
    repeat: false
    onTriggered: root.statusNotice = ""
  }

  function applyColorChange(newHex) {
    if (!root.service) return
    var normalized = Model.normalizeHex(newHex, "")
    if (!normalized) return
    var idx = root.selectedColorIndex
    root.service.updateEditedField(function(g) {
      if (idx >= 0 && idx < g.colors.length) g.colors[idx] = normalized
    }, false)
  }

  function applyHslChange() {
    var hex = Model.hslToHex(root.draftH, root.draftS, root.draftL)
    root.hexDraft = hex
    root.applyColorChange(hex)
  }

  function addColorSlot() {
    if (!root.service) return
    var cur = root.activeGradient.colors || []
    if (cur.length >= 6) return
    var base = Model.hexToHsl(cur[cur.length - 1] || "#42b6c6")
    var nextHex = Model.hslToHex((base.h + 45) % 360, Math.max(45, base.s), Math.min(78, Math.max(28, base.l)))
    root.service.updateEditedField(function(g) {
      g.colors.push(nextHex)
    }, false)
    root.selectedColorIndex = cur.length
  }

  function removeSelectedColor() {
    if (!root.service) return
    var cur = root.activeGradient.colors || []
    if (cur.length <= 2) return
    var idx = root.selectedColorIndex
    root.service.updateEditedField(function(g) {
      g.colors.splice(idx, 1)
    }, false)
    if (root.selectedColorIndex >= cur.length - 1) {
      root.selectedColorIndex = Math.max(0, cur.length - 2)
    }
  }

  function shuffleColorOrder() {
    if (!root.service) return
    root.service.updateEditedField(function(g) {
      g.colors = Model.shuffleArray(g.colors)
    }, true)
  }

  function applyImportString() {
    root.importError = ""
    var parsed = Model.parseImportedPalette(root.importDraft)
    if (!parsed) {
      root.importError = "Paste a coolors.co URL, palette URL, or 2–6 hex colors."
      return
    }
    if (!root.service) return
    root.ensureEnabledForAction()
    var copy = Model.cloneGradient(root.activeGradient)
    copy.id = ""
    copy.name = "Imported"
    copy.colors = parsed.colors
    if (parsed.chaos !== undefined) copy.chaos = parsed.chaos
    if (parsed.grain !== undefined) copy.grain = parsed.grain
    copy.seed = Model.randomSeed()
    root.service.applyGradient(copy, true)
    root.importDraft = ""
    root.showNotice("Imported " + parsed.colors.length + " colors")
  }

  // --- High-resolution GPU PNG Export ---
  function startPngExport() {
    if (!root.service || root.exporting) return
    root.exporting = true
    var sz = root.service.primaryExportSize()
    var filename = Model.makeExportFilename(root.activeGradient.name)
    root.pendingExportSize = sz
    root.pendingExportPath = root.service.exportDir + "/" + filename
    exportDirProc.command = ["mkdir", "-p", root.service.exportDir]
    exportDirProc.running = true
  }

  Process {
    id: exportDirProc
    onExited: function(exitCode) {
      if (exitCode !== 0) {
        root.exporting = false
        root.showNotice("Export failed: could not create folder")
        return
      }
      // Override shader resolution so pixel-aligned film grain renders crisply at full output resolution
      previewCanvas.resolutionOverride = Qt.vector2d(root.pendingExportSize.width, root.pendingExportSize.height)
      exportGrabDelay.restart()
    }
  }

  Timer {
    id: exportGrabDelay
    interval: 40
    repeat: false
    onTriggered: {
      var ok = previewCanvas.grabToImage(function(result) {
        previewCanvas.resolutionOverride = Qt.vector2d(0, 0)
        var saved = result.saveToFile(root.pendingExportPath)
        root.exporting = false
        if (saved) {
          var shortPath = root.pendingExportPath.replace(root.service.homeDir, "~")
          root.showNotice("Exported " + root.pendingExportSize.width + "×" + root.pendingExportSize.height + " → " + shortPath)
        } else {
          root.showNotice("Export failed: could not write PNG")
        }
      }, root.pendingExportSize)
      if (!ok) {
        previewCanvas.resolutionOverride = Qt.vector2d(0, 0)
        root.exporting = false
        root.showNotice("Export failed: render grab unavailable")
      }
    }
  }

  // --- Monitor list & bar section move ---
  function refreshMonitors() {
    if (!monitorProc.running) monitorProc.running = true
  }

  Process {
    id: monitorProc
    command: ["hyprctl", "monitors", "-j"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var opts = []
        try {
          var monitors = JSON.parse(String(text || "[]"))
          for (var i = 0; i < monitors.length; i++) {
            var n = String(monitors[i].name || "")
            if (n !== "") opts.push(n)
          }
        } catch (e) {}
        root.monitorOptions = opts
      }
    }
  }

  function moveToSection(section) {
    if (placementProc.running || section === root.barSection) return
    root.placementError = ""
    root.updateSetting("barSection", section)
    placementProc.command = ["omarchy", "bar", "move", root.moduleName, "--section", section]
    placementProc.running = true
  }

  Process {
    id: placementProc
    stderr: StdioCollector { id: placementStderr; waitForEnd: true }
    onExited: function(exitCode) {
      if (exitCode !== 0)
        root.placementError = String(placementStderr.text || "Could not move the widget.").trim()
    }
  }

  // --- Reusable inline HSL gradient slider component ---
  component ColorTrackSlider: Item {
    id: sliderItem
    property real value: 0
    property real maximum: 100
    property string label: ""
    property string valueText: ""
    property var stops: []
    signal moved(real newValue)

    width: parent.width
    height: Style.space(34)

    Row {
      width: parent.width
      anchors.top: parent.top
      Text {
        text: sliderItem.label
        color: root.mutedFg
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
        width: parent.width - valText.implicitWidth
      }
      Text {
        id: valText
        text: sliderItem.valueText
        color: root.foreground
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
      }
    }

    Item {
      id: trackArea
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      height: Style.space(16)

      Rectangle {
        id: trackBar
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: Style.space(8)
        radius: height / 2
        border.width: 1
        border.color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.22)

        gradient: Gradient {
          orientation: Gradient.Horizontal
          GradientStop { position: 0.0; color: sliderItem.stops.length > 0 ? sliderItem.stops[0] : "#000000" }
          GradientStop { position: 0.17; color: sliderItem.stops.length > 1 ? sliderItem.stops[1] : (sliderItem.stops[0] || "#888888") }
          GradientStop { position: 0.33; color: sliderItem.stops.length > 2 ? sliderItem.stops[2] : (sliderItem.stops[sliderItem.stops.length - 1] || "#888888") }
          GradientStop { position: 0.50; color: sliderItem.stops.length > 3 ? sliderItem.stops[3] : (sliderItem.stops[sliderItem.stops.length - 1] || "#888888") }
          GradientStop { position: 0.67; color: sliderItem.stops.length > 4 ? sliderItem.stops[4] : (sliderItem.stops[sliderItem.stops.length - 1] || "#888888") }
          GradientStop { position: 0.83; color: sliderItem.stops.length > 5 ? sliderItem.stops[5] : (sliderItem.stops[sliderItem.stops.length - 1] || "#888888") }
          GradientStop { position: 1.0; color: sliderItem.stops.length > 6 ? sliderItem.stops[6] : (sliderItem.stops[sliderItem.stops.length - 1] || "#ffffff") }
        }
      }

      Rectangle {
        readonly property real ratio: sliderItem.maximum > 0 ? Math.max(0, Math.min(1, sliderItem.value / sliderItem.maximum)) : 0
        x: Math.round(ratio * (trackBar.width - width))
        anchors.verticalCenter: trackBar.verticalCenter
        width: Style.space(14)
        height: width
        radius: width / 2
        color: root.foreground
        border.width: 2
        border.color: root.surfaceBg
        antialiasing: true
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        function updateFromX(mx) {
          var ratio = Math.max(0, Math.min(1, mx / Math.max(1, width)))
          sliderItem.moved(Math.round(ratio * sliderItem.maximum))
        }
        onPressed: function(e) { updateFromX(e.x) }
        onPositionChanged: function(e) { if (pressed) updateFromX(e.x) }
      }
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: root.anchorItem
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(376))
    contentHeight: panel.fittedContentHeight(panelColumn.implicitHeight)

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }

      Flickable {
        id: panelFlick
        anchors.fill: parent
        contentWidth: width
        contentHeight: panelColumn.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        interactive: contentHeight > height
        ScrollBar.vertical: ScrollBar { id: panelScrollBar; policy: ScrollBar.AsNeeded }

        Column {
          id: panelColumn
          width: panelFlick.width - (panelFlick.interactive ? panelScrollBar.width + Style.space(8) : 0)
          spacing: Style.space(12)

          // === HERO HEADER ===
          Item {
            id: header
            width: parent.width
            implicitHeight: hero.implicitHeight

            PanelHero {
              id: hero
              width: parent.width
              title: "Gradient Wallpaper"
              meta: root.widgetEnabled
                ? ("ACTIVE · " + String(root.activeGradient.name || "CUSTOM").toUpperCase())
                : "DISABLED · THEME WALLPAPER"
              foreground: root.foreground
              fontFamily: root.fontFamily
              iconOpacity: root.widgetEnabled ? 1.0 : 0.45
              iconComponent: Component {
                Rectangle {
                  width: Style.font.display * 1.2
                  height: width
                  radius: Style.space(6)
                  color: "transparent"
                  border.width: 1
                  border.color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.25)
                  GradientCanvas {
                    anchors.fill: parent
                    anchors.margins: 1
                    colors: root.activeGradient.colors
                    chaos: root.activeGradient.chaos
                    grain: root.activeGradient.grain
                    seed: root.activeGradient.seed
                    animated: false
                  }
                }
              }
              trailingControl: Component {
                ToggleSwitch {
                  checked: root.widgetEnabled
                  foreground: hero.foreground
                  accent: root.accent
                  onToggled: root.toggleEnabled()
                }
              }
            }
          }

          // === LIVE PREVIEW CARD ===
          Rectangle {
            id: previewFrame
            width: parent.width
            height: Math.round(width * 0.46)
            color: "#080e18"
            border.width: 1
            border.color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.18)

            GradientCanvas {
              id: previewCanvas
              anchors.fill: parent
              anchors.margins: 1
              colors: root.activeGradient.colors
              chaos: root.activeGradient.chaos
              grain: root.activeGradient.grain
              seed: root.activeGradient.seed
              animated: root.liveAnimate && root.opened
              animationSpeed: root.animationSpeed / 100.0
              opacity: root.widgetEnabled ? 1.0 : 0.45
            }

            // Subtle bottom metadata pill
            Rectangle {
              anchors.left: parent.left
              anchors.bottom: parent.bottom
              anchors.margins: Style.space(8)
              height: Style.space(22)
              width: metaRow.implicitWidth + Style.space(14)
              radius: Style.space(4)
              color: Qt.rgba(0.03, 0.05, 0.08, 0.72)
              border.width: 1
              border.color: Qt.rgba(1, 1, 1, 0.14)

              Row {
                id: metaRow
                anchors.centerIn: parent
                spacing: Style.space(6)

                Text {
                  text: String(root.activeGradient.name || "Custom") + " · #" + root.activeGradient.seed
                  color: "#f4f6f8"
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                }
              }
            }

            // Palette dot strip in bottom-right
            Rectangle {
              anchors.right: parent.right
              anchors.bottom: parent.bottom
              anchors.margins: Style.space(8)
              height: Style.space(22)
              width: dotRow.implicitWidth + Style.space(12)
              radius: Style.space(4)
              color: Qt.rgba(0.03, 0.05, 0.08, 0.72)
              border.width: 1
              border.color: Qt.rgba(1, 1, 1, 0.14)

              Row {
                id: dotRow
                anchors.centerIn: parent
                spacing: Style.space(4)
                Repeater {
                  model: root.activeGradient.colors
                  Rectangle {
                    required property string modelData
                    width: Style.space(9)
                    height: width
                    radius: width / 2
                    color: modelData
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.35)
                  }
                }
              }
            }
          }

          // Per-screen selector when editing unique gradients per monitor
          Row {
            visible: root.monitorMode === "per-screen" && root.monitorOptions.length > 1
            width: parent.width
            spacing: Style.space(6)

            Text {
              text: "Screen:"
              color: root.mutedFg
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
              anchors.verticalCenter: parent.verticalCenter
            }

            Repeater {
              model: root.monitorOptions
              Button {
                required property string modelData
                text: modelData
                fontFamily: root.fontFamily
                fontSize: Style.font.bodySmall
                foreground: root.foreground
                accent: root.accent
                bordered: true
                selected: root.service && root.service.editingScreen === modelData
                verticalPadding: Style.space(5)
                onClicked: {
                  if (root.service) {
                    root.service.editingScreen = modelData
                    root.service.stateRevision = root.service.stateRevision + 1
                  }
                }
              }
            }
          }

          // === QUICK ACTIONS BAR ===
          Row {
            width: parent.width
            spacing: Style.space(6)
            readonly property real btnW: Math.floor((width - spacing * 3) / 4)
            readonly property real btnH: Style.space(32)

            Button {
              width: parent.btnW
              height: parent.btnH
              text: "Random"
              fontFamily: root.fontFamily
              fontSize: Style.font.bodySmall
              foreground: root.foreground
              accent: root.accent
              bordered: true
              verticalPadding: Style.space(6)
              onClicked: {
                root.ensureEnabledForAction()
                if (root.service) root.service.randomize(false)
              }
            }

            Button {
              width: parent.btnW
              height: parent.btnH
              text: "Theme"
              fontFamily: root.fontFamily
              fontSize: Style.font.bodySmall
              foreground: root.foreground
              accent: root.accent
              bordered: true
              verticalPadding: Style.space(6)
              onClicked: {
                root.ensureEnabledForAction()
                if (root.service) root.service.applyFromTheme(true)
              }
            }

            Button {
              width: parent.btnW
              height: parent.btnH
              text: root.isFavorited ? "Saved" : "Save"
              fontFamily: root.fontFamily
              fontSize: Style.font.bodySmall
              foreground: root.foreground
              accent: root.accent
              bordered: true
              selected: root.isFavorited
              verticalPadding: Style.space(6)
              onClicked: {
                if (root.service) {
                  var fav = root.service.saveFavorite("")
                  root.showNotice("Saved to favorites as \"" + fav.name + "\"")
                }
              }
            }

            Button {
              width: parent.width - parent.btnW * 3 - parent.spacing * 3
              height: parent.btnH
              text: root.exporting ? "Saving…" : "Export"
              fontFamily: root.fontFamily
              fontSize: Style.font.bodySmall
              foreground: root.foreground
              accent: root.accent
              bordered: true
              enabled: !root.exporting
              verticalPadding: Style.space(6)
              onClicked: root.startPngExport()
            }
          }

          // Transient status toast
          Text {
            visible: root.statusNotice !== ""
            width: parent.width
            text: root.statusNotice
            color: root.accent
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
            wrapMode: Text.WordWrap
          }

          // === NAVIGATION TABS ===
          Item {
            id: tabBarContainer
            width: parent.width
            height: Style.space(38)

            readonly property int activeIndex: {
              for (var i = 0; i < root.tabOptions.length; i++) {
                if (root.tabOptions[i].value === root.activeTab) return i
              }
              return 0
            }
            readonly property real tabW: width / Math.max(1, root.tabOptions.length)

            // Baseline rule separating tab strip from tab content below
            Rectangle {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.bottom: parent.bottom
              height: 1
              color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.16)
            }

            Row {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.bottom: parent.bottom
              height: Style.space(32)

              Repeater {
                model: root.tabOptions

                Item {
                  id: tabItem
                  required property var modelData
                  required property int index
                  readonly property bool isActive: root.activeTab === modelData.value

                  width: tabBarContainer.tabW
                  height: parent.height

                  Rectangle {
                    anchors.fill: parent
                    anchors.bottomMargin: 1
                    color: tabItem.isActive
                      ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.08)
                      : (tabMouse.containsMouse
                        ? Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.05)
                        : "transparent")
                  }

                  Text {
                    anchors.centerIn: parent
                    text: modelData.label
                    color: tabItem.isActive
                      ? root.accent
                      : (tabMouse.containsMouse ? root.foreground : root.mutedFg)
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.bodySmall
                    font.weight: tabItem.isActive ? Font.DemiBold : Font.Normal
                  }

                  MouseArea {
                    id: tabMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.activeTab = modelData.value
                  }
                }
              }
            }

            // Sliding active tab underline indicator
            Rectangle {
              x: Math.round(tabBarContainer.activeIndex * tabBarContainer.tabW)
              width: Math.round(tabBarContainer.tabW)
              height: 2
              anchors.bottom: parent.bottom
              color: root.accent

              Behavior on x {
                NumberAnimation {
                  duration: 180
                  easing.type: Easing.OutCubic
                }
              }
            }
          }

          // =========================================================
          // TAB 1: PRESETS
          // =========================================================
          Column {
            visible: root.activeTab === "presets"
            width: parent.width
            spacing: Style.space(10)

            // Dynamic active Omarchy theme card
            Rectangle {
              width: parent.width
              height: Style.space(58)
              color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.04)
              border.width: 1
              border.color: root.activeGradient.id === "omarchy-theme"
                ? root.accent
                : Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.16)

              Row {
                anchors.fill: parent
                anchors.margins: Style.space(6)
                spacing: Style.space(10)

                Rectangle {
                  width: Style.space(76)
                  height: parent.height
                  border.width: 1
                  border.color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.2)
                  GradientCanvas {
                    anchors.fill: parent
                    anchors.margins: 1
                    colors: root.themePreviewGradient.colors
                    chaos: root.themePreviewGradient.chaos
                    grain: root.themePreviewGradient.grain
                    seed: root.themePreviewGradient.seed
                    animated: false
                  }
                }

                Column {
                  width: parent.width - Style.space(76) - themeDiceBtn.width - Style.space(20)
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: Style.space(2)

                  Text {
                    text: "Omarchy Theme · " + (root.service && root.service.themeName ? root.service.themeName : "Current")
                    color: root.foreground
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.body
                    elide: Text.ElideRight
                    width: parent.width
                  }
                  Text {
                    text: "Generated live from your active theme palette"
                    color: root.mutedFg
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.bodySmall
                    elide: Text.ElideRight
                    width: parent.width
                  }
                }

                Button {
                  id: themeDiceBtn
                  anchors.verticalCenter: parent.verticalCenter
                  text: "Mix"
                  fontFamily: root.fontFamily
                  fontSize: Style.font.bodySmall
                  foreground: root.foreground
                  accent: root.accent
                  bordered: true
                  verticalPadding: Style.space(6)
                  onClicked: {
                    root.ensureEnabledForAction()
                    if (root.service) root.service.applyFromTheme(true)
                  }
                }
              }

              MouseArea {
                anchors.fill: parent
                anchors.rightMargin: themeDiceBtn.width + Style.space(12)
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  root.ensureEnabledForAction()
                  if (root.service) root.service.applyFromTheme(false)
                }
              }
            }

            PanelSectionHeader {
              text: "CURATED PRESETS"
              foreground: root.foreground
              fontFamily: root.fontFamily
            }

            Grid {
              width: parent.width
              columns: 2
              spacing: Style.space(8)
              readonly property real cardW: Math.floor((width - spacing) / 2)

              Repeater {
                model: Model.PRESETS

                Rectangle {
                  required property var modelData
                  readonly property bool isCurrent: root.activeGradient && root.activeGradient.id === modelData.id

                  width: parent.cardW
                  height: Math.round(width * 0.56) + Style.space(26)
                  color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.04)
                  border.width: isCurrent ? 2 : 1
                  border.color: isCurrent
                    ? root.accent
                    : Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.16)

                  GradientCanvas {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: isCurrent ? 2 : 1
                    height: Math.round(parent.width * 0.56) - (isCurrent ? 2 : 1)
                    colors: modelData.colors
                    chaos: modelData.chaos
                    grain: modelData.grain
                    seed: modelData.seed
                    animated: false
                  }

                  Row {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: Style.space(7)
                    anchors.rightMargin: Style.space(7)
                    height: Style.space(26)
                    spacing: Style.space(4)

                    Text {
                      text: modelData.name
                      color: isCurrent ? root.accent : root.foreground
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.bodySmall
                      elide: Text.ElideRight
                      anchors.verticalCenter: parent.verticalCenter
                      width: parent.width - Style.space(46)
                    }

                    Row {
                      anchors.verticalCenter: parent.verticalCenter
                      spacing: 2
                      Repeater {
                        model: Model.toArray(modelData.colors).slice(0, 4)
                        Rectangle {
                          required property string modelData
                          width: Style.space(7)
                          height: width
                          radius: width / 2
                          color: modelData
                        }
                      }
                    }
                  }

                  MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                      root.ensureEnabledForAction()
                      if (root.service) root.service.applyPreset(modelData)
                    }
                  }
                }
              }
            }
          }

          // =========================================================
          // TAB 2: MANUAL EDITOR
          // =========================================================
          Column {
            visible: root.activeTab === "edit"
            width: parent.width
            spacing: Style.space(12)

            Row {
              width: parent.width
              PanelSectionHeader {
                text: "COLORS (" + (root.activeGradient.colors ? root.activeGradient.colors.length : 0) + "/6)"
                foreground: root.foreground
                fontFamily: root.fontFamily
                width: parent.width - reorderBtn.implicitWidth
                anchors.verticalCenter: parent.verticalCenter
              }

              Button {
                id: reorderBtn
                text: "Shuffle order"
                fontFamily: root.fontFamily
                fontSize: Style.font.bodySmall
                foreground: root.foreground
                accent: root.accent
                bordered: true
                verticalPadding: Style.space(4)
                onClicked: root.shuffleColorOrder()
              }
            }

            // Palette swatch chips
            Row {
              width: parent.width
              spacing: Style.space(6)
              readonly property int totalSlots: Math.min(6, (root.activeGradient.colors ? root.activeGradient.colors.length : 2) + ((root.activeGradient.colors && root.activeGradient.colors.length < 6) ? 1 : 0))
              readonly property real chipW: Math.floor((width - spacing * Math.max(0, totalSlots - 1)) / Math.max(1, totalSlots))

              Repeater {
                model: root.activeGradient.colors || []

                Rectangle {
                  required property string modelData
                  required property int index
                  readonly property bool selectedChip: root.selectedColorIndex === index

                  width: parent.chipW
                  height: Style.space(34)
                  radius: Style.space(4)
                  color: modelData
                  border.width: selectedChip ? 2.5 : 1
                  border.color: selectedChip
                    ? root.accent
                    : Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.25)

                  MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.selectedColorIndex = index
                  }
                }
              }

              // Add color chip (+)
              Rectangle {
                visible: (root.activeGradient.colors ? root.activeGradient.colors.length : 0) < 6
                width: parent.chipW
                height: Style.space(34)
                radius: Style.space(4)
                color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.06)
                border.width: 1
                border.color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.25)

                Text {
                  anchors.centerIn: parent
                  text: "+"
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.title
                }

                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.addColorSlot()
                }
              }
            }

            // Selected color HSL + Hex inspector card
            Rectangle {
              width: parent.width
              implicitHeight: colorInspectorCol.implicitHeight + Style.space(20)
              color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.04)
              border.width: 1
              border.color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.14)

              Column {
                id: colorInspectorCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Style.space(10)
                spacing: Style.space(8)

                Row {
                  width: parent.width
                  spacing: Style.space(6)

                  Rectangle {
                    width: Style.space(28)
                    height: Style.space(28)
                    radius: Style.space(4)
                    anchors.verticalCenter: parent.verticalCenter
                    color: Model.normalizeHex(root.hexDraft, "#42b6c6")
                    border.width: 1
                    border.color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.28)
                  }

                  TextField {
                    id: hexField
                    width: parent.width - Style.space(28) - (removeColorBtn.visible ? removeColorBtn.width + Style.space(6) : 0) - Style.space(6)
                    foreground: root.foreground
                    placeholderText: "#42b6c6"
                    text: root.hexDraft
                    onTextEdited: {
                      root.hexDraft = text
                      var normalized = Model.normalizeHex(text, "")
                      if (normalized && /^#?[0-9a-fA-F]{6}$/.test(text.trim())) {
                        var hsl = Model.hexToHsl(normalized)
                        root.draftH = hsl.h
                        root.draftS = hsl.s
                        root.draftL = hsl.l
                        root.applyColorChange(normalized)
                      }
                    }
                    onAccepted: {
                      var normalized = Model.normalizeHex(text, "")
                      if (normalized) {
                        root.hexDraft = normalized
                        var hsl = Model.hexToHsl(normalized)
                        root.draftH = hsl.h
                        root.draftS = hsl.s
                        root.draftL = hsl.l
                        root.applyColorChange(normalized)
                      }
                    }
                  }

                  Button {
                    id: removeColorBtn
                    visible: (root.activeGradient.colors ? root.activeGradient.colors.length : 0) > 2
                    text: "Remove"
                    fontFamily: root.fontFamily
                    fontSize: Style.font.bodySmall
                    foreground: root.foreground
                    accent: root.accent
                    bordered: true
                    verticalPadding: Style.space(6)
                    onClicked: root.removeSelectedColor()
                  }
                }

                ColorTrackSlider {
                  label: "Hue"
                  valueText: Math.round(root.draftH) + "°"
                  maximum: 359
                  value: root.draftH
                  stops: ["#ff0000", "#ffff00", "#00ff00", "#00ffff", "#0000ff", "#ff00ff", "#ff0000"]
                  onMoved: function(v) {
                    root.draftH = v
                    root.applyHslChange()
                  }
                }

                ColorTrackSlider {
                  label: "Saturation"
                  valueText: Math.round(root.draftS) + "%"
                  maximum: 100
                  value: root.draftS
                  stops: [
                    Model.hslToHex(root.draftH, 0, root.draftL),
                    Model.hslToHex(root.draftH, 17, root.draftL),
                    Model.hslToHex(root.draftH, 33, root.draftL),
                    Model.hslToHex(root.draftH, 50, root.draftL),
                    Model.hslToHex(root.draftH, 67, root.draftL),
                    Model.hslToHex(root.draftH, 83, root.draftL),
                    Model.hslToHex(root.draftH, 100, root.draftL)
                  ]
                  onMoved: function(v) {
                    root.draftS = v
                    root.applyHslChange()
                  }
                }

                ColorTrackSlider {
                  label: "Lightness"
                  valueText: Math.round(root.draftL) + "%"
                  maximum: 100
                  value: root.draftL
                  stops: [
                    "#000000",
                    Model.hslToHex(root.draftH, root.draftS, 17),
                    Model.hslToHex(root.draftH, root.draftS, 33),
                    Model.hslToHex(root.draftH, root.draftS, 50),
                    Model.hslToHex(root.draftH, root.draftS, 67),
                    Model.hslToHex(root.draftH, root.draftS, 83),
                    "#ffffff"
                  ]
                  onMoved: function(v) {
                    root.draftL = v
                    root.applyHslChange()
                  }
                }

                // Quick pick from Omarchy theme swatches
                Column {
                  visible: root.service && root.service.themeColorList && root.service.themeColorList.length > 0
                  width: parent.width
                  spacing: Style.space(5)

                  Text {
                    text: "Pick from " + (root.service && root.service.themeName ? root.service.themeName : "Omarchy") + " theme"
                    color: root.mutedFg
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.bodySmall
                  }

                  Flow {
                    width: parent.width
                    spacing: Style.space(5)
                    Repeater {
                      model: root.service ? root.service.themeColorList : []
                      Rectangle {
                        required property string modelData
                        width: Style.space(20)
                        height: width
                        radius: Style.space(3)
                        color: modelData
                        border.width: 1
                        border.color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.25)
                        MouseArea {
                          anchors.fill: parent
                          cursorShape: Qt.PointingHandCursor
                          onClicked: {
                            root.hexDraft = modelData
                            var hsl = Model.hexToHsl(modelData)
                            root.draftH = hsl.h
                            root.draftS = hsl.s
                            root.draftL = hsl.l
                            root.applyColorChange(modelData)
                          }
                        }
                      }
                    }
                  }
                }
              }
            }

            PanelSeparator { foreground: root.foreground }

            // Chaos slider
            Column {
              width: parent.width
              spacing: Style.space(4)

              Row {
                width: parent.width
                Text {
                  text: "Chaos"
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  width: parent.width - chaosVal.implicitWidth
                }
                Text {
                  id: chaosVal
                  text: Math.round((chaosSlider.dragging ? chaosSlider.liveValue : root.activeGradient.chaos * 100)) + "%"
                  color: root.mutedFg
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                }
              }

              PanelSlider {
                id: chaosSlider
                width: parent.width
                bar: root.bar
                minimum: 0
                maximum: 100
                step: 1
                integer: true
                value: Math.round(root.activeGradient.chaos * 100)
                onMoved: function(v) {
                  if (root.service) {
                    root.service.updateEditedField(function(g) { g.chaos = Math.round(v) / 100.0 }, false, false)
                  }
                }
                onReleased: function(v) {
                  if (root.service) {
                    root.service.updateEditedField(function(g) { g.chaos = Math.round(v) / 100.0 }, false, false)
                  }
                }
              }
            }

            // Grain slider
            Column {
              width: parent.width
              spacing: Style.space(4)

              Row {
                width: parent.width
                Text {
                  text: "Grain"
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  width: parent.width - grainVal.implicitWidth
                }
                Text {
                  id: grainVal
                  text: Math.round((grainSlider.dragging ? grainSlider.liveValue : root.activeGradient.grain * 100)) + "%"
                  color: root.mutedFg
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                }
              }

              PanelSlider {
                id: grainSlider
                width: parent.width
                bar: root.bar
                minimum: 0
                maximum: 100
                step: 1
                integer: true
                value: Math.round(root.activeGradient.grain * 100)
                onMoved: function(v) {
                  if (root.service) {
                    root.service.updateEditedField(function(g) { g.grain = Math.round(v) / 100.0 }, false, false)
                  }
                }
                onReleased: function(v) {
                  if (root.service) {
                    root.service.updateEditedField(function(g) { g.grain = Math.round(v) / 100.0 }, false, false)
                  }
                }
              }
            }

            // Layout / Seed controls
            Column {
              width: parent.width
              spacing: Style.space(6)

              Row {
                width: parent.width
                spacing: Style.space(6)

                Text {
                  text: "Layout pattern · #" + root.activeGradient.seed
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  anchors.verticalCenter: parent.verticalCenter
                  width: parent.width - seedPrevBtn.width - seedNextBtn.width - seedShuffleBtn.width - parent.spacing * 3
                }

                Button {
                  id: seedPrevBtn
                  text: "−"
                  fontFamily: root.fontFamily
                  fontSize: Style.font.body
                  foreground: root.foreground
                  accent: root.accent
                  bordered: true
                  verticalPadding: Style.space(5)
                  onClicked: {
                    root.ensureEnabledForAction()
                    if (root.service) {
                      root.service.updateEditedField(function(g) { g.seed = Math.max(1, g.seed - 1) }, false, false)
                    }
                  }
                }

                Button {
                  id: seedNextBtn
                  text: "+"
                  fontFamily: root.fontFamily
                  fontSize: Style.font.body
                  foreground: root.foreground
                  accent: root.accent
                  bordered: true
                  verticalPadding: Style.space(5)
                  onClicked: {
                    root.ensureEnabledForAction()
                    if (root.service) {
                      root.service.updateEditedField(function(g) { g.seed = g.seed + 1 }, false, false)
                    }
                  }
                }

                Button {
                  id: seedShuffleBtn
                  text: "Shuffle layout"
                  fontFamily: root.fontFamily
                  fontSize: Style.font.bodySmall
                  foreground: root.foreground
                  accent: root.accent
                  bordered: true
                  verticalPadding: Style.space(5)
                  onClicked: {
                    root.ensureEnabledForAction()
                    if (root.service) root.service.shuffleSeed()
                  }
                }
              }

              Text {
                width: parent.width
                text: "Rearranges where the color shapes sit while keeping your current colors, chaos, and grain."
                color: root.mutedFg
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
                wrapMode: Text.WordWrap
              }
            }

            PanelSeparator { foreground: root.foreground }

            // Import from URL or hex list
            Column {
              width: parent.width
              spacing: Style.space(6)

              PanelSectionHeader {
                text: "IMPORT PALETTE OR URL"
                foreground: root.foreground
                fontFamily: root.fontFamily
              }

              Row {
                width: parent.width
                spacing: Style.space(6)

                TextField {
                  width: parent.width - importBtn.width - parent.spacing
                  foreground: root.foreground
                  placeholderText: "coolors.co URL or #hex colors..."
                  text: root.importDraft
                  onTextEdited: root.importDraft = text
                  onAccepted: root.applyImportString()
                }

                Button {
                  id: importBtn
                  text: "Apply"
                  fontFamily: root.fontFamily
                  fontSize: Style.font.bodySmall
                  foreground: root.foreground
                  accent: root.accent
                  bordered: true
                  verticalPadding: Style.space(7)
                  enabled: root.importDraft.trim() !== ""
                  onClicked: root.applyImportString()
                }
              }

              Text {
                visible: root.importError !== ""
                width: parent.width
                text: root.importError
                color: Commons.Color.urgent
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
                wrapMode: Text.WordWrap
              }
            }
          }

          // =========================================================
          // TAB 3: FAVORITES
          // =========================================================
          Column {
            visible: root.activeTab === "favorites"
            width: parent.width
            spacing: Style.space(10)

            PanelSectionHeader {
              text: "SAVE CURRENT GRADIENT"
              foreground: root.foreground
              fontFamily: root.fontFamily
            }

            Row {
              width: parent.width
              spacing: Style.space(6)

              TextField {
                width: parent.width - saveFavBtn.width - parent.spacing
                foreground: root.foreground
                placeholderText: "Name this favorite (optional)"
                text: root.favoriteNameDraft
                onTextEdited: root.favoriteNameDraft = text
                onAccepted: saveFavBtn.clicked()
              }

              Button {
                id: saveFavBtn
                text: "Save"
                fontFamily: root.fontFamily
                fontSize: Style.font.bodySmall
                foreground: root.foreground
                accent: root.accent
                bordered: true
                selected: true
                verticalPadding: Style.space(7)
                onClicked: {
                  if (!root.service) return
                  var saved = root.service.saveFavorite(root.favoriteNameDraft)
                  root.favoriteNameDraft = ""
                  root.showNotice("Saved \"" + saved.name + "\"")
                }
              }
            }

            PanelSeparator { foreground: root.foreground }

            PanelSectionHeader {
              text: "SAVED FAVORITES (" + root.favoritesList.length + ")"
              foreground: root.foreground
              fontFamily: root.fontFamily
            }

            Text {
              visible: root.favoritesList.length === 0
              width: parent.width
              text: "No favorites yet. Customize or randomize a gradient you love and save it above — you can also set Auto-change to rotate exclusively through your favorites."
              color: root.mutedFg
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
              wrapMode: Text.WordWrap
            }

            Grid {
              visible: root.favoritesList.length > 0
              width: parent.width
              columns: 2
              spacing: Style.space(8)
              readonly property real cardW: Math.floor((width - spacing) / 2)

              Repeater {
                model: root.favoritesList

                Rectangle {
                  required property var modelData
                  readonly property bool isCurrent: Model.gradientsEqual(root.activeGradient, modelData)

                  width: parent.cardW
                  height: Math.round(width * 0.56) + Style.space(26)
                  color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.04)
                  border.width: isCurrent ? 2 : 1
                  border.color: isCurrent
                    ? root.accent
                    : Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.16)

                  GradientCanvas {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: isCurrent ? 2 : 1
                    height: Math.round(parent.width * 0.56) - (isCurrent ? 2 : 1)
                    colors: modelData.colors
                    chaos: modelData.chaos
                    grain: modelData.grain
                    seed: modelData.seed
                    animated: false
                  }

                  // Delete favorite badge in top-right
                  Rectangle {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: Style.space(6)
                    width: Style.space(20)
                    height: width
                    radius: width / 2
                    color: Qt.rgba(0.05, 0.05, 0.08, 0.72)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.2)
                    z: 2

                    Text {
                      anchors.centerIn: parent
                      text: "×"
                      color: "#ffffff"
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.body
                    }

                    MouseArea {
                      anchors.fill: parent
                      cursorShape: Qt.PointingHandCursor
                      onClicked: {
                        if (root.service) root.service.removeFavorite(modelData.id)
                      }
                    }
                  }

                  Text {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: Style.space(7)
                    anchors.rightMargin: Style.space(7)
                    height: Style.space(26)
                    verticalAlignment: Text.AlignVCenter
                    text: modelData.name || "Favorite"
                    color: isCurrent ? root.accent : root.foreground
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.bodySmall
                    elide: Text.ElideRight
                  }

                  MouseArea {
                    anchors.fill: parent
                    z: 1
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                      root.ensureEnabledForAction()
                      if (root.service) root.service.applyGradient(modelData, true)
                    }
                  }
                }
              }
            }
          }

          // =========================================================
          // TAB 4: SETTINGS
          // =========================================================
          Column {
            visible: root.activeTab === "settings"
            width: parent.width
            spacing: Style.space(12)

            PanelSectionHeader {
              text: "MONITORS"
              foreground: root.foreground
              fontFamily: root.fontFamily
            }

            ButtonGroup {
              width: parent.width
              options: Model.MONITOR_MODE_OPTIONS
              value: root.monitorMode
              foreground: root.foreground
              background: root.surfaceBg
              accent: root.accent
              fontFamily: root.fontFamily
              fontSize: Style.font.bodySmall
              focusable: false
              onChanged: function(val) { root.updateSetting("monitorMode", val) }
            }

            ComboBox {
              visible: root.monitorMode === "specific"
              width: parent.width
              model: root.monitorOptions
              currentIndex: Math.max(0, root.monitorOptions.indexOf(root.targetMonitor))
              onActivated: root.updateSetting("targetMonitor", String(currentText))
            }

            Text {
              width: parent.width
              text: root.monitorMode === "per-screen"
                ? "Each connected monitor displays its own independent gradient wallpaper."
                : root.monitorMode === "specific"
                  ? "Only the selected monitor shows the gradient; other monitors keep the Omarchy theme wallpaper."
                  : "All connected monitors display the same gradient wallpaper."
              color: root.mutedFg
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
              wrapMode: Text.WordWrap
            }

            PanelSeparator { foreground: root.foreground }

            PanelSectionHeader {
              text: "AUTOMATIC ROTATION"
              foreground: root.foreground
              fontFamily: root.fontFamily
            }

            ComboBox {
              width: parent.width
              model: Model.SCHEDULE_OPTIONS
              textRole: "label"
              currentIndex: {
                for (var i = 0; i < Model.SCHEDULE_OPTIONS.length; i++) {
                  if (Model.SCHEDULE_OPTIONS[i].value === root.autoRotateMode) return i
                }
                return 0
              }
              onActivated: function(idx) {
                if (idx >= 0 && idx < Model.SCHEDULE_OPTIONS.length) {
                  root.updateSetting("autoRotateMode", Model.SCHEDULE_OPTIONS[idx].value)
                }
              }
            }

            Column {
              visible: root.autoRotateMode !== "off"
              width: parent.width
              spacing: Style.space(8)

              Text {
                text: "Rotate from"
                color: root.mutedFg
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
              }

              ButtonGroup {
                width: parent.width
                options: Model.ROTATE_SOURCE_OPTIONS
                value: root.autoRotateSource
                foreground: root.foreground
                background: root.surfaceBg
                accent: root.accent
                fontFamily: root.fontFamily
                fontSize: Style.font.bodySmall
                focusable: false
                onChanged: function(val) { root.updateSetting("autoRotateSource", val) }
              }

              Button {
                width: parent.width
                text: "Rotate now"
                fontFamily: root.fontFamily
                fontSize: Style.font.bodySmall
                foreground: root.foreground
                accent: root.accent
                bordered: true
                verticalPadding: Style.space(7)
                onClicked: {
                  root.ensureEnabledForAction()
                  if (root.service) root.service.performAutoRotation()
                }
              }
            }

            PanelSeparator { foreground: root.foreground }

            Toggle {
              width: parent.width
              label: "Always follow Omarchy theme"
              description: "Switch to a theme gradient on theme change even when using a custom preset or favorite (Theme mode always follows automatically)"
              checked: root.themeSync
              foreground: root.foreground
              accent: root.accent
              fontFamily: root.fontFamily
              onClicked: root.updateSetting("themeSync", checked ? "Off" : "On")
            }

            Toggle {
              width: parent.width
              label: "Live drift animation"
              description: "Slow, organic GPU flow while keeping matte film grain anchored"
              checked: root.liveAnimate
              foreground: root.foreground
              accent: root.accent
              fontFamily: root.fontFamily
              onClicked: root.updateSetting("animate", checked ? "Off" : "On")
            }

            Column {
              visible: root.liveAnimate
              width: parent.width
              spacing: Style.space(4)

              Row {
                width: parent.width
                Text {
                  text: "Drift speed"
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  width: parent.width - speedVal.implicitWidth
                }
                Text {
                  id: speedVal
                  text: Math.round(speedSlider.dragging ? speedSlider.liveValue : root.animationSpeed) + "%"
                  color: root.mutedFg
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                }
              }

              PanelSlider {
                id: speedSlider
                width: parent.width
                bar: root.bar
                minimum: 20
                maximum: 250
                step: 5
                integer: true
                value: root.animationSpeed
                onReleased: function(v) { root.updateSetting("animationSpeed", Math.round(v)) }
              }
            }

            PanelSeparator { foreground: root.foreground }

            PanelSectionHeader {
              text: "BAR PLACEMENT"
              foreground: root.foreground
              fontFamily: root.fontFamily
            }

            ButtonGroup {
              width: parent.width
              options: root.sectionOptions
              value: root.barSection
              foreground: root.foreground
              background: root.surfaceBg
              accent: root.accent
              fontFamily: root.fontFamily
              fontSize: Style.font.bodySmall
              focusable: false
              enabled: !placementProc.running
              onChanged: function(val) { root.moveToSection(val) }
            }

            Text {
              visible: root.placementError !== ""
              width: parent.width
              text: root.placementError
              color: Commons.Color.urgent
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
              wrapMode: Text.WordWrap
            }

            Text {
              width: parent.width
              text: "Disable the switch at the top (or right-click the bar icon) to fade out the gradient layer and restore your Omarchy theme wallpaper."
              color: root.mutedFg
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
              wrapMode: Text.WordWrap
            }
          }
        }
      }
    }
  }
}
