import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Item {
    id: root
    property var grab: null
    property bool installRequested: false
    signal began(real x, real y)
    signal released(real x, real y)
    signal canceled()

    // A previous shell can finish tearing down after its replacement starts.
    readonly property double owner: Date.now() * 1000 + Math.floor(Math.random() * 1000)
    readonly property string bridgePath: decodeURIComponent(String(Qt.resolvedUrl("window-drop.lua")).replace(/^file:\/\//, ""))

    function refresh() { bindings.running = true }
    function install() {
        installRequested = true
        Quickshell.execDetached(["hyprctl", "eval", "assert(loadfile(" + JSON.stringify(bridgePath) + "))(" + owner + ")"])
    }
    function uninstall() {
        if (!installRequested) return
        const lua = "local b=workspace_orb_bridge; if not b or b.owner <= " + owner
                  + " then if b and b.stop then b.stop() end; workspace_orb_bridge={owner=" + owner + "} end"
        Quickshell.execDetached(["hyprctl", "eval", lua])
    }
    function cancel() {
        if (!grab) return
        canceled()
        grab = null
    }
    function drop(monitor) {
        if (!grab || !monitor) return
        const lua = "local b=workspace_orb_bridge; if b and b.owner == " + owner
                  + " and b.drop then b.drop(" + grab.token + "," + JSON.stringify(grab.address) + ","
                  + monitor.id + "," + JSON.stringify(monitor.name) + ") end"
        Quickshell.execDetached(["hyprctl", "eval", lua])
    }

    Process {
        id: bindings
        command: ["hyprctl", "-j", "binds"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const stockDrag = JSON.parse(text).some(b => b.mouse && b.modmask === 64 && b.key === "mouse:272"
                        && !b.release && !b.submap && b.dispatcher === "HL.Dispatcher(drag)")
                    if (stockDrag) root.install()
                } catch (error) { console.warn("Workspace Orb: cannot read drag binding", error.message) }
            }
        }
    }
    Component.onCompleted: refresh()
    Component.onDestruction: uninstall()
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded") { root.cancel(); root.refresh(); return }
            if (event.name === "closewindow" && root.grab && "0x" + event.data === root.grab.address) root.cancel()
            if (event.name !== "custom") return
            if (event.data === "workspace-orb cancel") { root.cancel(); return }
            const parts = /^workspace-orb (begin|release) (0x[0-9a-fA-F]+) (-?\d+(?:\.\d+)?) (-?\d+(?:\.\d+)?) (\d+)$/.exec(event.data)
            if (!parts) return
            const [, action, address, x, y, token] = parts
            if (action === "begin") {
                root.cancel()
                root.grab = { address: address, token: Number(token) }
                root.began(Number(x), Number(y))
            } else if (root.grab && root.grab.address === address && root.grab.token === Number(token)) {
                root.released(Number(x), Number(y))
                root.grab = null
            }
        }
    }
}
