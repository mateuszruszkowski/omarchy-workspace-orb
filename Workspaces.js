// Rules include assigned but uncreated workspaces. Live ownership takes precedence
// when a workspace moves to another output or a monitor is unplugged.
function rowsFor(monitor, rules, workspaces, toplevels, applicationName) {
    if (!monitor) return []
    const ids = new Set()
    const description = "desc:" + monitor.description
    for (const rule of rules) {
        if (rule.enabled === false || (rule.monitor !== monitor.name && rule.monitor !== description)) continue
        if (/^[1-9]\d*$/.test(rule.workspaceString)) ids.add(Number(rule.workspaceString))
    }
    for (const ws of workspaces) {
        if (ws.id <= 0) continue
        if (ws.monitor && ws.monitor.name === monitor.name) ids.add(ws.id)
        else ids.delete(ws.id)
    }
    if (monitor.activeWorkspace && monitor.activeWorkspace.id > 0) ids.add(monitor.activeWorkspace.id)

    const appsByWorkspace = new Map()
    for (const win of toplevels) {
        const ws = win.workspace
        if (!ws || !ids.has(ws.id)) continue
        const ipc = win.lastIpcObject || {}
        const appId = (win.wayland && win.wayland.appId) || ipc.class || ipc.initialClass
        const name = applicationName(appId)
        if (!appsByWorkspace.has(ws.id)) appsByWorkspace.set(ws.id, new Map())
        const counts = appsByWorkspace.get(ws.id)
        counts.set(name, (counts.get(name) || 0) + 1)
    }
    return Array.from(ids).sort((a, b) => a - b).map(id => ({
        id: id,
        apps: Array.from(appsByWorkspace.get(id) || [], ([name, count]) => ({ name: name, count: count }))
            .sort((a, b) => a.name.localeCompare(b.name))
    }))
}
