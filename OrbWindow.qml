import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.Commons as Commons
import "Options.js" as Options

PanelWindow {
  id: root

  required property var entries
  required property int activeId
  required property point savedPosition
  property var preferences: null
  property point cursorLocal: Qt.point(-100000, -100000)
  property bool expanded: false
  property bool windowDrag: false
  property bool showingDisplays: false
  property var monitors: []
  property bool dwellBlocked: false
  signal positionSaved(real nx, real ny)
  signal chosen(int workspaceId)

  readonly property int diameter: Commons.Style.space(preferences?.baseSize ?? 42)
  readonly property int maxX: Math.max(0, (screen?.width ?? 0) - diameter)
  readonly property int maxY: Math.max(0, (screen?.height ?? 0) - diameter)
  readonly property OrbPointer activeDrag: popupPointer.dragging ? popupPointer : pointer.dragging ? pointer : null
  readonly property int orbX: activeDrag ? activeDrag.dragPosition.x : Math.round(savedPosition.x < 0
    ? Math.max(0, maxX - Commons.Style.space(18)) : clamp(savedPosition.x, 0, 1) * maxX)
  readonly property int orbY: activeDrag ? activeDrag.dragPosition.y : Math.round(savedPosition.y < 0
    ? Math.min(maxY, Commons.Style.bar.sizeHorizontal + Commons.Style.space(14)) : clamp(savedPosition.y, 0, 1) * maxY)
  readonly property real reach: diameter * (preferences?.reachPercent ?? 100) / 100
  readonly property real cursorDistance: Math.hypot(cursorLocal.x - orbX - diameter / 2,
                                                     cursorLocal.y - orbY - diameter / 2)
  readonly property string previewOption: preferences?.previewOption ?? ""
  readonly property bool magnified: previewOption === "zoomPercent" || cursorDistance <= diameter / 2 + reach
                                    || pointer.containsMouse || pointer.pressed || popupPointer.pressed || expanded
  readonly property int zoomedDiameter: Math.round(diameter * (preferences?.zoomPercent ?? 150) / 100)
  property real zoomAmount: magnified ? 1 : 0
  Behavior on zoomAmount {
    NumberAnimation {
      duration: Commons.Style.duration(root.magnified ? 180 : 120)
      easing.type: Easing.Bezier
      easing.bezierCurve: Commons.Style.easeOut
    }
  }
  readonly property real faceSize: Math.min(width, height, diameter + (zoomedDiameter - diameter) * zoomAmount)
  readonly property bool cardVisible: expanded || card.reveal > 0
  readonly property bool cursorOverFace: containsPoint(cursorLocal.x, cursorLocal.y)
  readonly property bool mouseOverFace: pointer.overFace
  readonly property bool orbPressed: (pointer.pressed && pointer.startedOnOrb)
                                    || (popupPointer.pressed && popupPointer.startedOnOrb)
  readonly property bool dwellReady: !windowDrag && (preferences?.dwellEnabled ?? true) && mouseOverFace && previewOption === ""
                                     && !pointer.pressed && !popupPointer.pressed && !expanded && !dwellBlocked

  function faceDistance(x, y) {
    return Math.hypot(x - knob.x - knob.width / 2, y - knob.y - knob.height / 2) - knob.width / 2
  }
  function containsPoint(x, y) {
    return faceDistance(x, y) <= 0
  }
  function monitorAtPoint(x, y) {
    if (!expanded || !windowDrag || !list.contains(list.mapFromItem(surface, x, y))) return null
    for (let i = 0; i < targets.count; ++i) {
      const row = targets.itemAt(i)
      if (row && row.contains(row.mapFromItem(surface, x, y))) return row.modelData
    }
    return null
  }
  function dismissIfDistant(x, y) {
    if (!expanded || orbPressed || card.reveal < 1) return
    const dx = Math.max(card.x - x, 0, x - card.x - card.width)
    const dy = Math.max(card.y - y, 0, y - card.y - card.height)
    const limit = 50
    if (Math.hypot(dx, dy) > limit && faceDistance(x, y) > limit) expanded = false
  }
  function faceOrigin(position, size, extent) {
    return clamp(position + (diameter - size) / 2, 0, Math.max(0, extent - size))
  }
  function rearmAfterExit() {
    if (!expanded && !pointer.pressed && !popupPointer.pressed && !cursorOverFace && !mouseOverFace) dwellBlocked = false
  }
  onCursorOverFaceChanged: rearmAfterExit()
  onMouseOverFaceChanged: rearmAfterExit()

  Timer {
    id: dwell
    interval: root.preferences?.dwellMs ?? Options.fields.dwellMs.initial
    running: root.dwellReady
    onRunningChanged: dwellRing.restart()
    onIntervalChanged: dwellRing.restart()
    onTriggered: if (root.dwellReady) root.expanded = true
  }
  readonly property color ink: "#e5f7ed"
  readonly property color mutedInk: "#a9c2b5"
  readonly property color accent: "#79dda9"
  readonly property color rimColor: "#69b693"
  readonly property color glassTop: "#152820"
  readonly property color glassBottom: "#070e0b"
  readonly property string currentNumber: activeId > 0 ? Commons.I18n.formatNumber(activeId) : "·"
  function clamp(value, low, high) { return Math.max(low, Math.min(high, value)) }

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  component Label: Text {
    textFormat: Text.PlainText
    color: root.ink
    font.family: Commons.Style.font.family
    font.pixelSize: Commons.Style.font.body
    renderType: Text.NativeRendering
  }
  color: "transparent"
  // Keep the layer mapped throughout a drag. Only the circle and its input
  // region move, so the compositor has no window to animate on release.
  anchors { top: true; left: true; bottom: true; right: true }
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "matt-workspace-orb"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  mask: Region { item: knob; shape: RegionShape.Ellipse }

  Rectangle {
    visible: root.previewOption === "reachPercent"
    width: root.diameter + 2 * root.reach
    height: width
    x: root.orbX + (root.diameter - width) / 2
    y: root.orbY + (root.diameter - height) / 2
    radius: width / 2
    color: "transparent"
    border.width: Math.max(1, Commons.Style.space(1))
    border.color: Commons.Util.alpha(root.rimColor, 0.62)
  }

  Rectangle {
    id: knob
    x: root.faceOrigin(root.orbX, width, root.width)
    y: root.faceOrigin(root.orbY, height, root.height)
    width: root.faceSize
    height: root.faceSize
    readonly property bool hot: root.mouseOverFace || pointer.pressed || root.expanded
    radius: width / 2
    readonly property real faceAlpha: hot ? Math.max(idleAlpha, 0.94) : idleAlpha
    readonly property real idleAlpha: (root.preferences?.idleOpacity ?? 74) / 100
    gradient: Gradient {
      GradientStop { position: 0; color: Commons.Util.alpha(root.glassTop, knob.faceAlpha) }
      GradientStop { position: 1; color: Commons.Util.alpha(root.glassBottom, knob.faceAlpha) }
    }
    border.width: 1
    border.color: Commons.Util.alpha(root.rimColor, hot ? 0.92 : 0.65)
    Accessible.role: Accessible.Button
    Accessible.name: strings.t("orb.open").arg(root.currentNumber)
    Accessible.onPressAction: root.expanded = !root.expanded

    Item {
      id: dwellRing
      anchors.fill: parent
      readonly property bool preview: root.previewOption === "dwellMs"
      property real progress: 0
      property double startedAt: 0

      function restart() {
        startedAt = Date.now()
        syncAnimation()
      }

      function syncAnimation() {
        // The timer owns activation. This animation also serves the settings preview.
        dwellFill.stop()
        progress = 0
        if (dwell.interval === 0 || (!dwell.running && !preview) || Commons.Style.reduceMotion) return
        const elapsed = root.clamp(Date.now() - startedAt, 0, dwell.interval)
        progress = elapsed / dwell.interval
        dwellFill.duration = dwell.interval - elapsed
        if (dwellFill.duration > 0) dwellFill.start()
      }

      onPreviewChanged: if (!dwell.running) restart()
      Connections {
        target: Commons.Style
        function onReduceMotionChanged() { dwellRing.syncAnimation() }
      }
      NumberAnimation {
        id: dwellFill
        target: dwellRing
        property: "progress"
        to: 1
        easing.type: Easing.Linear
      }

      Rectangle {
        id: rim
        anchors { fill: parent; margins: Commons.Style.space(4) }
        radius: width / 2
        color: "transparent"
        border.width: 1
        border.color: Commons.Util.alpha(root.rimColor, dwell.running || dwellRing.preview ? 0.45 : 0.22)
      }
      Shape {
        anchors.fill: parent
        visible: dwellRing.progress > 0 && !Commons.Style.reduceMotion
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
          fillColor: "transparent"
          strokeColor: root.accent
          strokeWidth: Math.max(1, Commons.Style.space(2))
          capStyle: ShapePath.RoundCap
          PathAngleArc {
            centerX: knob.width / 2
            centerY: knob.height / 2
            radiusX: Math.max(0, (rim.width - 1) / 2)
            radiusY: radiusX
            startAngle: -90
            sweepAngle: 360 * dwellRing.progress
          }
        }
      }
    }

    Label {
      anchors.centerIn: parent
      text: root.currentNumber
      style: Text.Outline
      styleColor: root.glassBottom
      font.pixelSize: Math.max(1, Math.round(Commons.Style.font.heading * root.diameter / Commons.Style.space(42)))
      font.weight: Font.DemiBold
    }
  }

  component OrbPointer: MouseArea {
    property bool insidePopup: false
    anchors.fill: parent
    hoverEnabled: true
    preventStealing: true
    cursorShape: dragging ? Qt.ClosedHandCursor
      : !insidePopup || overFace ? Qt.OpenHandCursor : Qt.ArrowCursor
    readonly property bool overFace: containsMouse && root.containsPoint(mouseX, mouseY)
    property point start
    property point origin
    property point dragPosition
    property bool dragging: false
    property bool startedOnOrb: false
    onPressed: function(event) {
      startedOnOrb = !insidePopup || root.containsPoint(event.x, event.y)
      start = Qt.point(event.x, event.y)
      origin = Qt.point(root.orbX, root.orbY)
      dragging = false
    }
    onPositionChanged: function(event) {
      if (!pressed || !startedOnOrb) return
      const dx = event.x - start.x, dy = event.y - start.y
      if (!dragging && Math.hypot(dx, dy) < Qt.styleHints.startDragDistance) return
      dragPosition = Qt.point(root.clamp(origin.x + dx, 0, root.maxX),
                          root.clamp(origin.y + dy, 0, root.maxY))
      dragging = true
    }
    onReleased: function(event) {
      if (dragging) {
        root.dwellBlocked = true
        const x = root.clamp(origin.x + event.x - start.x, 0, root.maxX)
        const y = root.clamp(origin.y + event.y - start.y, 0, root.maxY)
        root.positionSaved(x / Math.max(1, root.maxX), y / Math.max(1, root.maxY))
        if (insidePopup) root.expanded = false
        dragging = false
      } else {
        root.expanded = !insidePopup && !root.expanded
      }
    }
    onCanceled: dragging = false
  }
  OrbPointer { id: pointer }

  onExpandedChanged: {
    // Closing a popup returns pointer focus to the orb even without a mouse move.
    // Wait for an actual exit before a stationary pointer can open it again.
    if (expanded) showingDisplays = windowDrag
    dwellBlocked = expanded || cursorOverFace || mouseOverFace || popupPointer.overFace
    if (expanded && !windowDrag) Qt.callLater(() => { if (expanded && !windowDrag) surface.forceActiveFocus() })
  }

  PanelWindow {
    id: overlay
    screen: root.screen
    visible: root.cardVisible || popupPointer.pressed
    color: "transparent"
    anchors { left: true; right: true; top: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "matt-workspace-orb-popup"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.expanded && !root.windowDrag ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    // Let clicks reach the desktop while the card fades out.
    mask: Region { item: surface.enabled && !root.windowDrag ? surface : null }

    Item {
      id: surface
      anchors.fill: parent
      enabled: root.expanded || popupPointer.pressed
      focus: root.expanded && !root.windowDrag
      Keys.onEscapePressed: root.expanded = false
      HoverHandler {
        id: popupHover
        blocking: false
        enabled: !root.windowDrag
        function dismissAtPointer() {
          if (hovered) root.dismissIfDistant(point.position.x, point.position.y)
        }
        onPointChanged: dismissAtPointer()
        onHoveredChanged: {
          if (hovered) Qt.callLater(dismissAtPointer)
          else if (!root.windowDrag && !popupPointer.pressed && !root.orbPressed) root.expanded = false
        }
      }
      OrbPointer { id: popupPointer; insidePopup: true }

      Rectangle {
        id: card
        readonly property int pad: Commons.Style.space(10)
        readonly property int gap: Commons.Style.space(8)
        readonly property int anchorSize: Math.min(surface.width, surface.height, root.zoomedDiameter)
        readonly property real anchorLeft: root.faceOrigin(root.orbX, anchorSize, surface.width)
        readonly property real anchorTop: root.faceOrigin(root.orbY, anchorSize, surface.height)
        readonly property real below: anchorTop + anchorSize + gap
        readonly property real roomBelow: Math.max(0, surface.height - below - gap)
        readonly property real roomAbove: Math.max(0, anchorTop - 2 * gap)
        readonly property bool openBelow: naturalHeight <= roomBelow || roomBelow >= roomAbove
        readonly property real naturalHeight: pad * 2 + header.height + gap + rows.implicitHeight
        property real reveal: root.expanded && !popupPointer.dragging ? 1 : 0
        onRevealChanged: if (reveal === 1) popupHover.dismissAtPointer()
        Behavior on reveal {
          NumberAnimation {
            duration: Commons.Style.duration(root.expanded ? 180 : 120)
            easing.type: Easing.Bezier
            easing.bezierCurve: Commons.Style.easeOut
          }
        }
        opacity: reveal
        transform: Scale {
          origin.x: root.clamp(card.anchorLeft + card.anchorSize / 2 - card.x, 0, card.width)
          origin.y: card.openBelow ? 0 : card.height
          xScale: 0.97 + 0.03 * card.reveal
          yScale: xScale
        }
        width: Math.min(Commons.Style.space(320), Math.max(1, surface.width - 2 * gap))
        height: Math.min(naturalHeight, openBelow ? roomBelow : roomAbove)
        x: root.clamp(anchorLeft + anchorSize - width, gap, surface.width - width - gap)
        y: openBelow ? below : anchorTop - gap - height
        gradient: Gradient {
          GradientStop { position: 0; color: root.glassTop }
          GradientStop { position: 1; color: root.glassBottom }
        }
        border.width: 1
        border.color: Commons.Util.alpha(root.rimColor, 0.56)
        radius: Commons.Style.space(14)
        LayoutMirroring.enabled: Commons.I18n.rightToLeft
        LayoutMirroring.childrenInherit: true
        MouseArea { anchors.fill: parent }

        Item {
          id: header
          anchors { top: parent.top; left: parent.left; right: parent.right; margins: card.pad }
          height: Math.max(title.implicitHeight, output.implicitHeight) + Commons.Style.space(10)
          Label {
            id: title
            anchors { left: parent.left; leftMargin: Commons.Style.space(6); verticalCenter: parent.verticalCenter }
            text: strings.t(root.showingDisplays ? "drop.title" : "panel.title")
            font.pixelSize: Commons.Style.font.title
            font.weight: Font.DemiBold
          }
          Label {
            id: output
            anchors { left: title.right; right: parent.right; margins: Commons.Style.space(6); verticalCenter: parent.verticalCenter }
            horizontalAlignment: Commons.I18n.rightToLeft ? Text.AlignLeft : Text.AlignRight
            text: root.showingDisplays ? "" : root.screen?.name ?? ""
            elide: Text.ElideRight
            font.pixelSize: Commons.Style.font.bodySmall
            color: root.mutedInk
          }
        }
        Flickable {
          id: list
          anchors {
            top: header.bottom; topMargin: card.gap
            left: parent.left; right: parent.right; bottom: parent.bottom
            leftMargin: card.pad; rightMargin: card.pad; bottomMargin: card.pad
          }
          clip: true
          contentWidth: width
          contentHeight: rows.implicitHeight
          boundsBehavior: Flickable.StopAtBounds
          flickableDirection: Flickable.VerticalFlick
          QQC.ScrollBar.vertical: QQC.ScrollBar { policy: QQC.ScrollBar.AsNeeded }

          // A compositor grab owns the mouse, so wheel and touch scrolling
          // cannot reveal offscreen displays. Scroll at either visible edge.
          readonly property point dragPoint: mapFromItem(surface, root.cursorLocal.x, root.cursorLocal.y)
          readonly property int scrollDirection: {
            if (!root.windowDrag || !root.expanded || contentHeight <= height || !contains(dragPoint)) return 0
            const edge = Math.min(Commons.Style.space(16), height / 3)
            if (dragPoint.y < edge && !atYBeginning) return -1
            if (dragPoint.y > height - edge && !atYEnd) return 1
            return 0
          }
          Timer {
            interval: 32
            repeat: true
            running: list.scrollDirection !== 0
            onTriggered: list.contentY = root.clamp(list.contentY + list.scrollDirection * Commons.Style.space(6),
                                                     0, Math.max(0, list.contentHeight - list.height))
          }

          Column {
            id: rows
            width: list.width
            spacing: Commons.Style.space(4)
            Repeater {
              id: targets
              model: root.monitors
              Rectangle {
                id: targetRow
                required property var modelData
                readonly property bool pointed: list.contains(list.dragPoint) && list.dragPoint.x >= x
                    && list.dragPoint.x < x + width && list.dragPoint.y + list.contentY >= y
                    && list.dragPoint.y + list.contentY < y + height
                width: rows.width
                height: Commons.Style.space(45)
                radius: Commons.Style.space(8)
                color: Commons.Util.alpha(pointed ? root.accent : root.ink, pointed ? 0.18 : 0.035)
                border.width: pointed ? 1 : 0
                border.color: root.rimColor
                Label {
                  anchors { left: parent.left; right: workspace.left; margins: Commons.Style.space(11); verticalCenter: parent.verticalCenter }
                  text: targetRow.modelData.name
                  elide: Text.ElideRight
                  color: targetRow.pointed ? root.accent : root.ink
                  font.weight: Font.DemiBold
                }
                Label {
                  id: workspace
                  anchors { right: parent.right; rightMargin: Commons.Style.space(11); verticalCenter: parent.verticalCenter }
                  readonly property var active: targetRow.modelData.activeWorkspace
                  text: active ? strings.t("drop.workspace").arg(active.name || Commons.I18n.formatNumber(active.id)) : ""
                  color: root.mutedInk
                  font.pixelSize: Commons.Style.font.bodySmall
                }
              }
            }
            Repeater {
              model: root.entries
              Rectangle {
                id: row
                required property var modelData
                readonly property bool current: modelData.id === root.activeId
                width: rows.width
                height: Math.max(Commons.Style.space(45), names.implicitHeight + Commons.Style.space(18))
                radius: Commons.Style.space(8)
                color: Commons.Util.alpha(current ? root.accent : root.ink, current ? 0.14 : rowMouse.containsMouse ? 0.09 : 0.035)
                border.width: current ? 1 : 0
                border.color: Commons.Util.alpha(root.accent, 0.40)
                function selectWorkspace() {
                  root.chosen(modelData.id)
                }

                Rectangle {
                  id: badge
                  anchors { left: parent.left; leftMargin: Commons.Style.space(8); verticalCenter: parent.verticalCenter }
                  width: Math.max(Commons.Style.space(30), number.implicitWidth + Commons.Style.space(10))
                  height: Commons.Style.space(28)
                  radius: Commons.Style.space(6)
                  color: Commons.Util.alpha(row.current ? root.accent : root.ink, row.current ? 0.18 : 0.07)
                  Label {
                    id: number
                    anchors.centerIn: parent
                    text: Commons.I18n.formatNumber(row.modelData.id)
                    font.pixelSize: Commons.Style.font.subtitle
                    font.weight: Font.DemiBold
                    color: row.current ? root.accent : root.ink
                  }
                }
                Label {
                  id: names
                  anchors { left: badge.right; right: parent.right; leftMargin: Commons.Style.space(11); rightMargin: Commons.Style.space(row.current ? 32 : 12); verticalCenter: parent.verticalCenter }
                  readonly property bool occupied: row.modelData.apps.length > 0
                  text: occupied ? row.modelData.apps.map(app => app.count > 1
                    ? strings.t("row.count").arg(app.name).arg(Commons.I18n.formatNumber(app.count)) : app.name).join("  ·  ")
                    : strings.t("row.empty")
                  color: occupied ? root.ink : root.mutedInk
                  wrapMode: Text.Wrap
                }
                Label {
                  visible: row.current
                  anchors { right: parent.right; rightMargin: Commons.Style.space(11); verticalCenter: parent.verticalCenter }
                  text: "✓"
                  color: root.accent
                  font.pixelSize: Commons.Style.font.subtitle
                }
                MouseArea {
                  id: rowMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: row.selectWorkspace()
                  Accessible.role: Accessible.Button
                  Accessible.name: strings.t("row.read").arg(Commons.I18n.formatNumber(row.modelData.id)).arg(names.text)
                  Accessible.onPressAction: row.selectWorkspace()
                }
              }
            }
          }
        }
      }
    }
  }
}
