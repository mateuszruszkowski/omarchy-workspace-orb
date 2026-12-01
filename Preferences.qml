import QtQuick
import QtCore
import Quickshell
import "Options.js" as Options

Item {
    id: root
    readonly property int baseSize: Options.normalize("baseSize", store.baseSize)
    readonly property int reachPercent: Options.normalize("reachPercent", store.reachPercent)
    readonly property int zoomPercent: Options.normalize("zoomPercent", store.zoomPercent)
    readonly property int idleOpacity: Options.normalize("idleOpacity", store.idleOpacity)
    readonly property int dwellMs: Options.normalize("dwellMs", store.dwellMs)
    readonly property bool dwellEnabled: store.dwellEnabled
    property Item previewOwner: null
    readonly property string previewOption: previewOwner?.option ?? ""

    function beginPreview(owner) { previewOwner = owner }
    function endPreview(owner) {
        if (previewOwner === owner) previewOwner = null
    }

    function setOption(key, value) {
        const bounded = Options.normalize(key, value)
        if (bounded !== undefined && store[key] !== bounded) store[key] = bounded
    }
    function resetOptions() {
        for (const key of Object.keys(Options.fields)) setOption(key, Options.fields[key].initial)
    }

    Settings {
        id: store
        location: "file://" + (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config"))
                  + "/omarchy/workspace-orb.ini"
        category: "Interaction"
        property int baseSize: Options.fields.baseSize.initial
        property int reachPercent: Options.fields.reachPercent.initial
        property int zoomPercent: Options.fields.zoomPercent.initial
        property int idleOpacity: Options.fields.idleOpacity.initial
        property int dwellMs: Options.fields.dwellMs.initial
        property bool dwellEnabled: Options.fields.dwellEnabled.initial
    }
}
