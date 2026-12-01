const assert = require("node:assert/strict")
const fs = require("node:fs")
const path = require("node:path")
const vm = require("node:vm")
const test = require("node:test")

const root = path.join(__dirname, "..")
const read = file => fs.readFileSync(path.join(root, file), "utf8")
const json = file => JSON.parse(read(file))
// QML imports these classic scripts into their own scope.
const script = (file, symbol) => vm.runInNewContext(read(file) + "\n" + symbol)
const rowsFor = script("Workspaces.js", "rowsFor")
const normalize = script("Options.js", "normalize")
const fields = script("Options.js", "fields")
const laptop = { name: "eDP-1", description: "Internal display", activeWorkspace: { id: 3 } }
const external = { name: "DP-1", description: "External display", activeWorkspace: { id: 2 } }

test("workspace ownership follows live moves and retains assigned empty workspaces", () => {
    const rules = [
        { monitor: "eDP-1", workspaceString: "1" },
        { monitor: "desc:Internal display", workspaceString: "5" },
        { monitor: "eDP-1", workspaceString: "4", enabled: false },
        { monitor: "eDP-1", workspaceString: "special:drawer" },
        { monitor: "DP-1", workspaceString: "2" }
    ]
    const live = [{ id: 1, monitor: external }, { id: 7, monitor: laptop }, { id: -1, monitor: laptop }]
    const ids = monitor => Array.from(rowsFor(monitor, rules, live, [], String), row => row.id)
    assert.deepEqual(ids(laptop), [3, 5, 7])
    assert.deepEqual(ids(external), [1, 2])
})

test("application names group duplicate windows on the correct numbered workspace", () => {
    const ws = laptop.activeWorkspace
    const literal = "<b>Editor</b>"
    const windows = [
        { workspace: ws, wayland: { appId: "editor" } },
        { workspace: ws, lastIpcObject: { initialClass: "editor" } },
        { workspace: ws, lastIpcObject: { class: "files" } },
        { workspace: { id: -1 }, lastIpcObject: { class: "hidden" } }
    ]
    const names = { editor: literal, files: "Files" }
    const [row] = rowsFor(laptop, [], [], windows, id => names[id])
    const counts = Object.fromEntries(Array.from(row.apps, app => [app.name, app.count]))
    assert.deepEqual(counts, { [literal]: 2, Files: 1 })
    assert.equal(row.id, 3)
})

test("interaction settings bound persisted values and reject unknown keys", () => {
    assert.equal(normalize("baseSize", 1), 28)
    assert.equal(normalize("idleOpacity", 130), 100)
    assert.equal(normalize("reachPercent", 0), 0)
    assert.equal(normalize("zoomPercent", 142.6), 143)
    assert.equal(normalize("dwellEnabled", false), false)
    assert.equal(normalize("__proto__", true), undefined)
})

test("hover delay accepts immediate activation and preserves valid legacy values", () => {
    assert.equal(normalize("dwellMs", undefined), 1000)
    assert.equal(normalize("dwellMs", Infinity), 1000)
    assert.equal(normalize("dwellMs", 2501), 1000)
    assert.equal(normalize("dwellMs", -1), 0)
    assert.equal(normalize("dwellMs", 0), 0)
    assert.equal(normalize("dwellMs", 500), 500)
    assert.equal(normalize("dwellMs", 750), 750)
    assert.equal(fields.dwellMs.step, 100)
})

test("manifest entry points exist and releases match the manifest version", () => {
    const manifest = json("manifest.json")
    assert.equal(manifest.id, "matt.workspace-orb")
    assert.match(manifest.version, /^\d+\.\d+\.\d+$/)
    assert.deepEqual(Object.keys(manifest.entryPoints).sort(), ["barWidget", "panel", "service"])
    for (const file of Object.values(manifest.entryPoints)) assert.ok(fs.statSync(path.join(root, file)).isFile())
    if (process.env.GITHUB_REF_TYPE === "tag") assert.equal(process.env.GITHUB_REF_NAME, "v" + manifest.version)
})

test("English and Polish labels expose the same keys and placeholders", () => {
    const en = json("i18n/en.json")
    const pl = json("i18n/pl.json")
    assert.deepEqual(Object.keys(pl).sort(), Object.keys(en).sort())
    for (const key of Object.keys(en)) {
        assert.ok(pl[key].trim())
        assert.deepEqual((pl[key].match(/%\d+/g) || []).sort(), (en[key].match(/%\d+/g) || []).sort())
    }
})
