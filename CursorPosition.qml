import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Item {
    id: root
    readonly property string runtime: Quickshell.env("XDG_RUNTIME_DIR") || ""
    readonly property string instance: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || ""
    property point position: Qt.point(-100000, -100000)
    property double lastMoved: 0
    property bool failed: false
    property bool trackingPopup: false

    IdleMonitor { id: idle; enabled: root.enabled; timeout: 8; respectInhibitors: false }

    // One read-only IPC request for all displays. The transparent area around
    // an orb can therefore pass pointer input through to the underlying app.
    Socket {
        id: socket
        path: root.runtime + "/hypr/" + root.instance + "/.socket.sock"
        onConnectedChanged: if (connected) { write("j/cursorpos"); flush() }
        onError: root.failed = true
        parser: SplitParser {
            splitMarker: "}"
            onRead: data => {
                if (!data.trim()) return
                socket.connected = false
                try {
                    const point = JSON.parse(data + "}")
                    if (!Number.isFinite(point.x) || !Number.isFinite(point.y)) return
                    root.failed = false
                    if (root.position.x === point.x && root.position.y === point.y) return
                    root.lastMoved = Date.now()
                    root.position = Qt.point(point.x, point.y)
                } catch (error) { root.failed = true }
            }
        }
    }

    Timer {
        running: root.enabled && !idle.isIdle && root.instance !== "" && root.runtime !== ""
        repeat: true
        triggeredOnStart: true
        interval: root.failed ? 2500 : root.trackingPopup ? 32
            : root.lastMoved && sampleTime - root.lastMoved < 900 ? 75 : 200
        property double sampleTime: 0
        onTriggered: {
            sampleTime = Date.now()
            if (!socket.connected) socket.connected = true
        }
    }
}
