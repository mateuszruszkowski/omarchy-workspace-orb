import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.Commons as Commons

PanelWindow {
  id: root

  required property var entries
  required property int activeId
  required property point savedPosition
  property var preferences: null
  property point cursorLocal: Qt.point(-100000, -100000)
  property bool expanded: false
  property bool dwellBlocked: false
  signal positionSaved(real nx, real ny)
  signal chosen(int workspaceId)

  readonly property int diameter: Commons.Style.space(preferences?.baseSize ?? 42)
  readonly property int maxX: Math.max(0, (screen?.width ?? 0) - diameter)
  readonly property int maxY: Math.max(0, (screen?.height ?? 0) - diameter)
  readonly property int orbX: pointer.dragging ? pointer.dragPosition.x : Math.round(savedPosition.x < 0
    ? Math.max(0, maxX - Commons.Style.space(18)) : clamp(savedPosition.x, 0, 1) * maxX)
  readonly property int orbY: pointer.dragging ? pointer.dragPosition.y : Math.round(savedPosition.y < 0
    ? Math.min(maxY, Commons.Style.bar.sizeHorizontal + Commons.Style.space(14)) : clamp(savedPosition.y, 0, 1) * maxY)
  readonly property real reach: diameter * (preferences?.reachPercent ?? 100) / 100
  readonly property real cursorDistance: Math.hypot(cursorLocal.x - orbX - diameter / 2,
                                                     cursorLocal.y - orbY - diameter / 2)
  readonly property string previewOption: preferences?.previewOption ?? ""
  readonly property bool magnified: previewOption === "zoomPercent" || cursorDistance <= diameter / 2 + reach
                                    || pointer.containsMouse || pointer.pressed || expanded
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
  readonly property bool mouseOverFace: pointer.containsMouse && containsPoint(pointer.mouseX, pointer.mouseY)
  readonly property bool dwellReady: (preferences?.dwellEnabled ?? true) && mouseOverFace
                                     && !pointer.pressed && !pointer.dragging && !expanded && !dwellBlocked

  function containsPoint(x, y) {
    return Math.hypot(x - knob.x - knob.width / 2, y - knob.y - knob.height / 2) <= knob.width / 2
  }
  function faceOrigin(position, size, extent) {
    return clamp(position + (diameter - size) / 2, 0, Math.max(0, extent - size))
  }
  function rearmAfterExit() {
    if (!expanded && !pointer.pressed && !cursorOverFace && !mouseOverFace) dwellBlocked = false
  }
  onCursorOverFaceChanged: rearmAfterExit()
  onMouseOverFaceChanged: rearmAfterExit()

  Timer {
    id: dwell
    interval: root.preferences?.dwellMs ?? 2000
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
        if ((!dwell.running && !preview) || Commons.Style.reduceMotion) return
        const elapsed = root.clamp(Date.now() - startedAt, 0, dwell.interval)
        progress = elapsed / dwell.interval
        dwellFill.duration = Commons.Style.duration(dwell.interval - elapsed)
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

  MouseArea {
    id: pointer
    anchors.fill: parent
    hoverEnabled: true
    preventStealing: true
    cursorShape: dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
    property point start
    property point origin
    property point dragPosition
    property bool dragging: false
    onPressed: function(event) {
      start = Qt.point(event.x, event.y)
      origin = Qt.point(root.orbX, root.orbY)
      dragging = false
    }
    onPositionChanged: function(event) {
      if (!pressed) return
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
        dragging = false
      } else {
        root.expanded = !root.expanded
      }
    }
    onCanceled: dragging = false
  }

  onExpandedChanged: {
    // Closing a popup returns pointer focus to the orb even without a mouse move.
    // Wait for an actual exit before a stationary pointer can open it again.
    dwellBlocked = expanded || cursorOverFace || mouseOverFace
    if (expanded) Qt.callLater(() => { if (expanded) surface.forceActiveFocus() })
  }

  PanelWindow {
    id: overlay
    screen: root.screen
    visible: root.cardVisible
    color: "transparent"
    anchors { left: true; right: true; top: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "matt-workspace-orb-popup"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.expanded ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    // Let clicks reach the desktop while the card fades out.
    mask: Region { item: root.expanded ? surface : null }

    Item {
      id: surface
      anchors.fill: parent
      enabled: root.expanded
      focus: root.expanded
      Keys.onEscapePressed: root.expanded = false
      MouseArea { anchors.fill: parent; onClicked: root.expanded = false }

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
        property real reveal: root.expanded ? 1 : 0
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
            text: strings.t("panel.title")
            font.pixelSize: Commons.Style.font.title
            font.weight: Font.DemiBold
          }
          Label {
            id: output
            anchors { left: title.right; right: parent.right; margins: Commons.Style.space(6); verticalCenter: parent.verticalCenter }
            horizontalAlignment: Commons.I18n.rightToLeft ? Text.AlignLeft : Text.AlignRight
            text: root.screen ? root.screen.name : ""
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

          Column {
            id: rows
            width: list.width
            spacing: Commons.Style.space(4)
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
