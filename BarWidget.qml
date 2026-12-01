import QtQuick
import QtQuick.Controls as QQC
import qs.Commons as Commons
import qs.Ui as Ui
import "Options.js" as Options

Ui.BarWidget {
  id: root
  moduleName: "matt.workspace-orb"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight
  readonly property var preferences: root.bar?.shell?.serviceFor(root.moduleName) ?? null
  property bool popupOpen: false

  function close() { popupOpen = false }

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  Ui.WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰒓"
    active: root.popupOpen
    activeColor: Commons.Color.accent
    tooltipText: strings.t("settings.open")
    Accessible.role: Accessible.Button
    Accessible.name: strings.t("settings.open")
    Accessible.onPressAction: root.popupOpen = !root.popupOpen
    onPressed: mouseButton => { if (mouseButton === Qt.LeftButton) root.popupOpen = !root.popupOpen }
  }

  component Label: Text {
    textFormat: Text.PlainText
    color: Commons.Color.popups.text
    font.family: Commons.Style.font.family
    font.pixelSize: Commons.Style.font.body
    wrapMode: Text.Wrap
  }

  component OptionRow: Column {
    id: row
    required property string option
    required property string title
    required property int low
    required property int high
    required property int increment
    required property string unitKey
    readonly property int current: root.preferences ? Number(root.preferences[option]) : low
    readonly property bool previewing: root.popupOpen && enabled && range.dragging
    readonly property string displayValue: option === "dwellMs" && current === 0
      ? strings.t("settings.immediate") : strings.t(unitKey).arg(
        Commons.I18n.formatNumber(option === "dwellMs" ? current / 1000 : current))
    onPreviewingChanged: {
      if (previewing) root.preferences?.beginPreview(row)
      else root.preferences?.endPreview(row)
    }
    Component.onDestruction: root.preferences?.endPreview(row)
    function snapped(value) {
      return Math.max(low, Math.min(high, low + Math.round((value - low) / increment) * increment))
    }
    function commit(value) {
      if (root.preferences) root.preferences.setOption(option, snapped(value))
    }
    width: parent.width
    enabled: root.preferences !== null
    opacity: enabled ? 1 : 0.48
    Item {
      width: parent.width
      height: Math.max(caption.implicitHeight, readout.implicitHeight)
      Label {
        id: caption
        anchors { left: parent.left; right: readout.left; rightMargin: Commons.Style.space(8) }
        text: row.title
      }
      Label {
        id: readout
        anchors.right: parent.right
        text: row.displayValue
        font.weight: Font.DemiBold
      }
    }
    Ui.PanelSlider {
      id: range
      width: parent.width
      minimum: row.low
      maximum: row.high
      step: row.increment
      value: row.current
      fillColor: Commons.Color.accent
      trackColor: Commons.Util.alpha(Commons.Color.popups.text, 0.22)
      knobColor: activeFocus ? Commons.Color.accent : Commons.Color.popups.text
      activeFocusOnTab: true
      Accessible.role: Accessible.Slider
      Accessible.name: row.title
      Accessible.description: row.displayValue
      Accessible.onIncreaseAction: row.commit(row.current + row.increment)
      Accessible.onDecreaseAction: row.commit(row.current - row.increment)
      Keys.onLeftPressed: row.commit(row.current + (mirrored ? step : -step))
      Keys.onRightPressed: row.commit(row.current + (mirrored ? -step : step))
      Keys.onPressed: event => {
        if (event.key === Qt.Key_Home || event.key === Qt.Key_End) {
          row.commit(event.key === Qt.Key_Home ? minimum : maximum)
          event.accepted = true
        }
      }
      onMoved: next => row.commit(next)
      onReleased: next => row.commit(next)
    }
  }

  Ui.PopupCard {
    id: popup
    anchorItem: root
    owner: root
    bar: root.bar
    open: root.popupOpen
    contentWidth: fittedContentWidth(Commons.Style.space(320))
    contentHeight: fittedContentHeight(form.implicitHeight)
    Flickable {
      id: viewport
      anchors.fill: parent
      clip: true
      contentHeight: form.implicitHeight
      contentWidth: width
      interactive: contentHeight > height
      boundsBehavior: Flickable.StopAtBounds
      flickableDirection: Flickable.VerticalFlick
      QQC.ScrollBar.vertical: QQC.ScrollBar { policy: QQC.ScrollBar.AsNeeded }
      Keys.onEscapePressed: root.close()

      Column {
        id: form
        width: viewport.width - (viewport.interactive ? Commons.Style.space(12) : 0)
        spacing: Commons.Style.space(8)
        Label {
          width: parent.width
          text: strings.t("settings.title")
          font.pixelSize: Commons.Style.font.title
          font.bold: true
        }
        OptionRow {
          option: "baseSize"; title: strings.t("settings.size"); unitKey: "settings.pixels"
          low: 28; high: 80; increment: 1
        }
        OptionRow {
          option: "idleOpacity"; title: strings.t("settings.opacity"); unitKey: "settings.percent"
          low: 20; high: 100; increment: 1
        }
        OptionRow {
          option: "reachPercent"; title: strings.t("settings.reach"); unitKey: "settings.diameters"
          low: 0; high: 250; increment: 5
        }
        OptionRow {
          option: "zoomPercent"; title: strings.t("settings.zoom"); unitKey: "settings.percent"
          low: 100; high: 200; increment: 5
        }
        Rectangle { width: parent.width; height: 1; color: Commons.Util.alpha(Commons.Color.popups.text, 0.18) }
        Ui.Toggle {
          width: parent.width
          label: strings.t("settings.dwell")
          checked: !!root.preferences?.dwellEnabled
          enabled: root.preferences !== null
          Accessible.role: Accessible.CheckBox
          Accessible.name: label
          Accessible.checked: checked
          Accessible.onPressAction: root.preferences?.setOption("dwellEnabled", !checked)
          onClicked: root.preferences?.setOption("dwellEnabled", !checked)
        }
        OptionRow {
          enabled: !!root.preferences?.dwellEnabled
          option: "dwellMs"; title: strings.t("settings.delay"); unitKey: "settings.seconds"
          low: Options.fields.dwellMs.min
          high: Options.fields.dwellMs.max
          increment: Options.fields.dwellMs.step
        }
        Ui.Button {
          focusable: true
          text: strings.t("settings.reset")
          enabled: root.preferences !== null
          Accessible.role: Accessible.Button
          Accessible.name: text
          Accessible.onPressAction: root.preferences?.resetOptions()
          onClicked: root.preferences?.resetOptions()
        }
      }
    }
  }
}
