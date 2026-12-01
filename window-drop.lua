-- Loaded by the shell after Hyprland's normal Super + left mouse binding.
local owner = ...
local previous = workspace_orb_bridge
if previous and previous.owner >= owner then return end
if previous and previous.stop then previous.stop() end

local bridge = { owner = owner }
workspace_orb_bridge = bridge
local sequence, held, released = 0, nil, nil
local keyCancellation
local function forget()
  if keyCancellation then keyCancellation:remove(); keyCancellation = nil end
  held, released = nil, nil
end
local function emit(action, grab, pos)
  local payload = string.format("workspace-orb %s %s %.4f %.4f %d", action, grab.address, pos.x, pos.y, grab.token)
  hl.dispatch(hl.dsp.event(payload))
end
local function finish()
  if not held then return end
  local grab, pos = held, hl.get_cursor_pos()
  forget()
  if not pos then return end
  released = grab
  emit("release", grab, pos)
end
local chord = "SUPER + mouse:272"
local press = hl.bind(chord, function()
  forget()
  -- Native dragBegin has already focused the grabbed window. The bounds check
  -- rules out a press on empty wallpaper while another window retains focus.
  local win, pos = hl.get_active_window(), hl.get_cursor_pos()
  if not win or not win.mapped or win.hidden or not win.visible or not pos then return end
  local at, size = win.at, win.size
  if pos.x < at.x or pos.y < at.y or pos.x >= at.x + size.x or pos.y >= at.y + size.y then return end
  sequence = sequence + 1
  held = { token = sequence, address = win.address, stable = win.stable_id }
  emit("begin", held, pos)
  -- The compositor also ends its grab when a key changes. Accept either
  -- release order, and cancel on Escape or an unrelated key.
  keyCancellation = hl.on("input.keyboard.key", function(code, _, state)
    if state == 0 and (code == 133 or code == 134) then
      finish()
    else
      hl.dispatch(hl.dsp.event("workspace-orb cancel"))
      forget()
    end
  end)
end, { transparent = true, non_consuming = true, description = "Workspace Orb: observe window grab" })

local release = hl.bind(chord, finish, { release = true, transparent = true, non_consuming = true, ignore_mods = true,
       description = "Workspace Orb: drop on display" })

function bridge.drop(token, address, monitorId, monitorName)
  if not released or released.token ~= token or released.address ~= address then return end
  local grab = released
  released = nil
  local win, monitor = hl.get_window("address:" .. grab.address), hl.get_monitor(monitorId)
  if not win or not win.mapped or win.stable_id ~= grab.stable then return end
  if not monitor or not monitor.enabled or monitor.is_mirror or monitor.name ~= monitorName then return end
  hl.dispatch(hl.dsp.window.move({ window = win, monitor = monitor.name, follow = false }))
end
function bridge.stop()
  forget()
  press:remove()
  release:remove()
end
