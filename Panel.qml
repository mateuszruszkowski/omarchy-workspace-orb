import QtQuick
import QtCore
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Commons as Commons
import "Workspaces.js" as Workspaces

Item {
    id: root
    property var service: null
    property var rules: []
    property OrbWindow openOrb: null
    Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

    CursorPosition {
        id: cursor
        trackingPopup: root.openOrb !== null
        enabled: trackingPopup || (!!root.service && (root.service.zoomPercent > 100 || root.service.dwellEnabled))
    }

    function applicationName(appId) {
        if (!appId) return strings.t("unknownApp")
        const entry = DesktopEntries.byId(appId) || DesktopEntries.heuristicLookup(appId)
        return entry && entry.name ? entry.name : appId
    }

    Process {
        id: query
        command: ["hyprctl", "-j", "workspacerules"]
        property bool pending: false
        function refresh() {
            if (running) pending = true
            else running = true
        }
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                try {
                    const rules = JSON.parse(text)
                    if (Array.isArray(rules)) root.rules = rules
                } catch (error) { console.warn("Workspace Orb: could not read workspace rules", error.message) }
            }
        }
        onExited: if (pending) { pending = false; Qt.callLater(refresh) }
    }
    Component.onCompleted: query.refresh()
    Connections {
        target: Hyprland
        function onFocusedMonitorChanged() {
            const orb = root.openOrb
            const monitor = Hyprland.focusedMonitor
            if (orb && !orb.orbPressed && monitor && monitor.name !== orb.screen?.name) orb.expanded = false
        }
        function onRawEvent(event) {
            if (["configreloaded", "monitoraddedv2", "monitorremoved"].includes(event.name)) query.refresh()
        }
    }

    Variants {
        model: Quickshell.screens.filter(screen => screen.name && screen.name !== "FALLBACK")
        delegate: OrbWindow {
            id: orb
            required property var modelData
            screen: modelData
            readonly property var monitor: Hyprland.monitors.values.find(output => output.name === modelData.name) || null
            preferences: root.service
            cursorLocal: monitor ? Qt.point(cursor.position.x - monitor.x, cursor.position.y - monitor.y)
                                 : Qt.point(-100000, -100000)
            onCursorLocalChanged: {
                if (!expanded || orbPressed || !monitor || !screen || !cursor.lastMoved) return
                if (cursorLocal.x < 0 || cursorLocal.y < 0 || cursorLocal.x >= screen.width || cursorLocal.y >= screen.height) {
                    expanded = false
                } else {
                    dismissIfDistant(cursorLocal.x, cursorLocal.y)
                }
            }
            activeId: monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : 0
            entries: cardVisible ? Workspaces.rowsFor(monitor, root.rules, Hyprland.workspaces.values,
                                                   Hyprland.toplevels.values, root.applicationName) : []
            savedPosition: placement.relativePosition
            Settings {
                id: placement
                location: "file://" + (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state"))
                          + "/omarchy/workspace-orb.ini"
                category: orb.modelData.name
                property point relativePosition: Qt.point(-1, -1)
            }
            onPositionSaved: (nx, ny) => { placement.relativePosition = Qt.point(nx, ny) }
            onExpandedChanged: {
                if (expanded) {
                    const previous = root.openOrb
                    root.openOrb = orb
                    if (previous && previous !== orb) previous.expanded = false
                    query.refresh()
                    Hyprland.refreshMonitors()
                    Hyprland.refreshWorkspaces()
                    Hyprland.refreshToplevels()
                } else if (root.openOrb === orb) {
                    root.openOrb = null
                }
            }
            onChosen: workspaceId => {
                if (!expanded || !Number.isInteger(workspaceId) || workspaceId < 1 ||
                    !entries.some(row => row.id === workspaceId)) return
                Hyprland.dispatch(Hyprland.usingLua ? 'hl.dsp.focus({ workspace = "' + workspaceId + '" })'
                                                    : "workspace " + workspaceId)
                expanded = false
            }
        }
    }
}
