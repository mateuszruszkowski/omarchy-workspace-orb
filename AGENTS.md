# Working on Workspace Orb

The repository root is an installable Omarchy plugin. Keep the ID `matt.workspace-orb` stable so existing shell configuration and installations continue to work.

## Where to make changes

- `Panel.qml` maps Hyprland state to one orb per output, persists positions and dispatches numeric workspace choices. `Workspaces.js` combines live workspace ownership, rules and applications.
- `OrbWindow.qml` owns the visible circle, its circular input region, dragging and the workspace card. Keep saved coordinates relative to the resting diameter. During a drag, the same Wayland layer stays mapped through release.
- `CursorPosition.qml` samples the compositor’s cursor position once for all outputs. This allows nearby pointer motion to enlarge the orb while clicks outside its visible area still reach the desktop.
- `WindowDrag.qml` attaches `window-drop.lua` after the compositor’s native Super + left mouse binding and listens for its gesture events. The bridge owns the grabbed window identity and the targeted move. The panel owns monitor selection and checks the final release point against the visible rows.
- `Preferences.qml` owns persistent interaction settings. `Options.js` defines defaults and bounds. `BarWidget.qml` edits those settings for all monitors.
- Add user-facing strings to both files in `i18n/`. Render application names as plain text. For test fixtures and screenshots, use synthetic names and sample workspaces.

## Verify a change

Run `node --test`, `lua tests/window-drop.lua` and `omarchy plugin validate .` from the repository root. CI runs the Node and Lua tests for pushes and pull requests. Check visible or input-related changes on a running Omarchy desktop as well.

1. On two outputs with distinct workspace assignments, select an empty workspace from each orb. Check that the other monitor keeps its workspace. Return both to their original workspaces.
2. Approach the orb, click in the transparent area outside its visible boundary, then click its enlarged edge. Check which application receives each click.
3. With the delay set to one second, hover briefly and leave. Verify the countdown ring clears, then hover for the full delay. Dismiss with Esc while still over the orb and confirm it stays closed until a new hover. With the delay set to zero, drag the already-open orb and verify its saved position. With reduced motion enabled, verify that hover still waits for the selected delay.
4. Drag to an edge and release. Look for any positional jump or drop animation. Open the list there and verify that it fits on screen. Test with the card both above and below the orb. Move through the gap and 49 logical pixels past a card edge. The list should stay open. At 51 pixels from the edge and away from the orb it should close. Check a corner diagonally as well.
5. Hold each settings slider at two different values before releasing. Check both monitors for changes to size, opacity, detection radius, zoom and countdown. Release the slider or close the settings card and verify the preview clears. Reload the plugin in a test session and verify preferences and positions persist.
6. In a two-output Hyprland session with focus following the mouse, put a text editor or terminal on each output. Hover to open the left picker, move within its card, then cross onto the right editor and type without clicking. Verify the left picker closes and the editor receives the first character. Repeat in the other direction and with hover disabled and zoom at 100%.
7. Drag a tiled window using Super + left mouse onto an orb. Release over the other display and check the window’s address, new workspace, tiling and both active workspaces. Repeat with a floating window and release Super first. Check Escape, releasing outside a row, normal Super-drags away from the orb and the separate Super + Alt gesture. Reload the compositor or shell and check that one pair of Workspace Orb bindings remains.

## Release

Set `manifest.json` to the intended semantic version. Run the checks and review the public files for local machine data. Tag the tested commit as `v<version>` and create a GitHub Release from that tag. Verify the tag, release and default-branch CI before announcing it.
