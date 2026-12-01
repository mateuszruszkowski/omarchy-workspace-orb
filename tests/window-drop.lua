-- Exercise the compositor callbacks with synthetic window and monitor identities.
local source = { address = "0xabc", stable_id = "one", visible = true, mapped = true,
                 at = { x = 20, y = 30 }, size = { x = 120, y = 80 } }
local target = { name = "TEST-2", enabled = true, id = 2 }
local pos = { x = 50, y = 50 }
local events, moves, mouse, keys = {}, {}, {}, nil
hl = {
  get_active_window = function() return source end,
  get_cursor_pos = function() return pos end,
  get_window = function(selector) if selector == "address:0xabc" then return source end end,
  get_monitor = function(id) if id == target.id then return target end end,
  on = function(name, fn)
    assert(name == "input.keyboard.key")
    keys = fn
    return { remove = function() keys = nil end }
  end,
  bind = function(chord, fn, opts)
    assert(chord == "SUPER + mouse:272" and opts.non_consuming and opts.transparent)
    local action = opts.release and "release" or "press"
    mouse[action] = fn
    return { remove = function() mouse[action] = nil end }
  end,
  dispatch = function(action)
    if type(action) == "string" then table.insert(events, action) else table.insert(moves, action) end
  end,
  dsp = { event = function(data) return data end, window = { move = function(args) return args end } },
}
local attach = assert(loadfile("window-drop.lua"))
attach(1)
local bridge = workspace_orb_bridge
attach(1)
assert(bridge == workspace_orb_bridge)

pos.x = 150
mouse.press()
assert(#events == 0 and not keys) -- empty desktop with a previously focused window
pos.x = 51.5
mouse.press()
assert(events[1] == "workspace-orb begin 0xabc 51.5000 50.0000 1" and keys)
pos.x = 400
mouse.release()
assert(events[2] == "workspace-orb release 0xabc 400.0000 50.0000 1" and not keys)
bridge.drop(1, "0xdead", 2, "TEST-2")
bridge.drop(9, "0xabc", 2, "TEST-2")
bridge.drop(1, "0xabc", 2, "TEST-2")
bridge.drop(1, "0xabc", 2, "TEST-2")
assert(#moves == 1 and moves[1].window == source and moves[1].monitor == target.name and moves[1].follow == false)

pos.x = 60
mouse.press()
keys(133, 0, 0) -- releasing Super first still finishes exactly once
local n = #events
mouse.release()
assert(n == #events and events[n]:match("release .+ 2$") and not keys)
target.enabled = false
bridge.drop(2, "0xabc", 2, "TEST-2")
assert(#moves == 1)
target.enabled = true

mouse.press()
keys(9, 0, 1) -- Escape
mouse.release()
bridge.drop(3, "0xabc", 2, "TEST-2")
assert(events[#events] == "workspace-orb cancel" and #moves == 1)
mouse.press()
mouse.release()
source.stable_id = "reused"
bridge.drop(4, "0xabc", 2, "TEST-2")
assert(#moves == 1)
mouse.press()
mouse.release()
mouse.press() -- a late commit from the previous drag cannot touch a new grab
bridge.drop(5, "0xabc", 2, "TEST-2")
assert(#moves == 1)
bridge.stop()
assert(not keys and not mouse.press and not mouse.release)
