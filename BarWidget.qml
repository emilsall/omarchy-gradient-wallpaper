import QtQuick
import Quickshell
import qs.Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "emilsall.gradient-wallpaper"

  readonly property var wallpaperService: bar && bar.shell
    && typeof bar.shell.serviceFor === "function"
    ? bar.shell.serviceFor(moduleName) : null

  readonly property bool enabled: setting("enabled", "On") !== "Off"
  readonly property bool opened: panelLoader.item ? panelLoader.item.opened === true : false
  readonly property real openPanelIndicatorWidth: Style.bar.iconSlot
  readonly property real openPanelIndicatorHeight: Math.max(Style.space(10), Math.round(Style.bar.iconSlot * 0.55))
  readonly property bool popoutSwitchClosing: panelLoader.item ? panelLoader.item.popoutSwitchClosing === true : false

  function setEnabledSetting(val) {
    var entry = { id: root.moduleName }
    for (var key in root.settings) if (key !== "id") entry[key] = root.settings[key]
    entry["enabled"] = val
    root.settings = entry
    if (root.bar && root.bar.shell && typeof root.bar.shell.updateEntryInline === "function")
      root.bar.shell.updateEntryInline(root.moduleName, entry)
    root.configureService()
  }

  function configureService() {
    if (!wallpaperService) return
    if ("hostWidget" in wallpaperService) wallpaperService.hostWidget = root
    if (typeof wallpaperService.configure === "function")
      wallpaperService.configure(root.settings || ({}))
  }

  function injectPanel() {
    var target = panelLoader.item
    if (!target) return
    if ("bar" in target) target.bar = root.bar
    if ("settings" in target) target.settings = root.settings
    if ("anchorItem" in target) target.anchorItem = button
    if ("hostWidget" in target) target.hostWidget = root
    if ("service" in target) target.service = root.wallpaperService
  }

  function open() { if (panelLoader.item) panelLoader.item.open() }
  function openTab(tabName) {
    if (panelLoader.item) {
      if (tabName && "activeTab" in panelLoader.item) panelLoader.item.activeTab = tabName
      if (!panelLoader.item.opened) panelLoader.item.open()
    }
  }
  function close() { if (panelLoader.item) panelLoader.item.close() }
  function toggle() { if (panelLoader.item) panelLoader.item.toggle() }
  function closeForPopoutSwitch() { if (panelLoader.item) panelLoader.item.closeForPopoutSwitch() }

  implicitWidth: Style.bar.iconSlot
  implicitHeight: root.barSize

  onBarChanged: {
    Qt.callLater(injectPanel)
    Qt.callLater(configureService)
  }
  onSettingsChanged: {
    Qt.callLater(injectPanel)
    Qt.callLater(configureService)
  }
  onWallpaperServiceChanged: {
    Qt.callLater(injectPanel)
    Qt.callLater(configureService)
  }
  Component.onCompleted: {
    Qt.callLater(injectPanel)
    Qt.callLater(configureService)
  }

  Loader {
    id: panelLoader
    active: true
    source: Qt.resolvedUrl("Panel.qml")
    visible: false
    onLoaded: {
      root.injectPanel()
      Qt.callLater(root.injectPanel)
    }
  }

  // Minimal geometric mesh-gradient emblem rendered natively so BarIconContent's
  // bounds pass measures it reliably at every bar scale.
  Component {
    id: iconComponent
    Item {
      readonly property real size: button.iconSize
      readonly property real cx: (parent.width - size) / 2
      readonly property real cy: (parent.height - size) / 2

      Rectangle {
        x: parent.cx
        y: parent.cy
        width: parent.size
        height: parent.size
        radius: parent.size * 0.28
        color: "transparent"
        border.width: Math.max(1.2, parent.size * 0.1)
        border.color: button.foreground
        antialiasing: true
      }

      Rectangle {
        x: parent.cx + parent.size * 0.20
        y: parent.cy + parent.size * 0.22
        width: parent.size * 0.36
        height: width
        radius: width / 2
        color: button.foreground
        opacity: 0.95
        antialiasing: true
      }

      Rectangle {
        x: parent.cx + parent.size * 0.44
        y: parent.cy + parent.size * 0.42
        width: parent.size * 0.36
        height: width
        radius: width / 2
        color: button.foreground
        opacity: 0.45
        antialiasing: true
      }
    }
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    iconComponent: iconComponent
    dimmed: !root.enabled
    tooltipText: {
      if (!root.enabled) return "Gradient Wallpaper · Disabled (Right-click to enable)"
      var name = root.wallpaperService && root.wallpaperService.activeGradient
        ? String(root.wallpaperService.activeGradient.name || "Custom")
        : "Active"
      return "Gradient Wallpaper · " + name + "\nLeft-click: Panel · Middle-click: Randomize · Right-click: Toggle"
    }

    onPressed: function(b) {
      if (b === Qt.LeftButton) {
        root.toggle()
      } else if (b === Qt.RightButton) {
        root.setEnabledSetting(root.enabled ? "Off" : "On")
      } else if (b === Qt.MiddleButton) {
        if (root.wallpaperService) {
          if (!root.enabled) root.setEnabledSetting("On")
          root.wallpaperService.randomize(true)
        }
      }
    }
  }
}
