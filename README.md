# Workspace Orb

A small translucent circle shows the active workspace on each monitor. Move the pointer near it and the circle grows around its number. On hover, a thin green ring runs clockwise around the number. When the ring completes, the workspace list opens. Click to open it immediately, then select a row to switch. Assigned empty workspaces appear in the list too.

![Workspace Orb on a sample display, showing the active workspace and the applications on each workspace](docs/preview.png)

[Watch the hover and menu animation](docs/motion.webp)

## Install on Omarchy

Requires the Omarchy shell with its Quickshell plugin API and a running Hyprland session.

```sh
omarchy plugin add https://github.com/mateuszruszkowski/omarchy-workspace-orb.git --enable
omarchy bar move matt.workspace-orb --after omarchy.clock
```

The second command puts the settings icon immediately after the built-in clock. If you use a different clock, place the icon from the bar settings instead.

## Using the orb

- Drag the circle to place it anywhere on its monitor. It stays where you release it. Each output remembers its own position.
- To send a window to another display, hold **Super + left mouse button** on the window and drag the pointer onto an orb. A list shows each connected display and its current workspace. Point at a display and release to move the window there. You can release either Super or the button first. Escape or release outside a display row to finish the drag without sending the window.
- Display drops use Omarchy’s standard Super + left mouse binding on Hyprland with Lua configuration. The plugin attaches when it loads. Ordinary window drags, the workspace picker and the separate Super + Alt workspace overview keep their usual gestures.
- The list stays open as you move between the orb and its rows. Move more than 50 logical pixels away from both the card and the orb to dismiss it without clicking.
- Moving the pointer to another monitor also dismisses the list. You can type in the window under the pointer there when focus follows the mouse. Esc or a click outside the card on the same monitor also closes the list.
- Open the gear beside the clock and drag a slider. Watch the orbs change on every monitor while the mouse button is down. The distance slider outlines the detection area, the zoom slider shows the enlarged circle, and the delay slider previews the countdown. Releasing the slider keeps the value.
- The orb and workspace card use dark glass and emerald accents. With Omarchy’s reduced motion enabled, size and menu transitions are immediate. Hover still uses your selected delay.

| Setting | Default | Effect |
| --- | --- | --- |
| Size | 42 px | Resting diameter in logical pixels at the default shell scale |
| Proximity range | 100% | Distance beyond the resting circle’s edge, measured in resting diameters |
| Zoom | 150% | Enlarged diameter. Set to 100% for a fixed-size circle |
| Opacity | 74% | Resting background opacity |
| Open on hover | On | Opens the workspace list while the pointer rests on the visible circle |
| Hover delay | 1 s | From **Immediately** to **1 s**, in 0.1 s steps. Existing delays within that range are preserved. Longer delays use 1 s. |

Workspace numbers come from Hyprland’s current workspace ownership and numeric workspace rules assigned to an output by name or description. Window counts group applications by their desktop-entry display name. The plugin ships English and Polish labels. Its typography, scale, and settings panel follow the active Omarchy theme.

## Update or disable

```sh
omarchy plugin update matt.workspace-orb
omarchy plugin disable matt.workspace-orb
```

Updates follow the repository’s default branch. Tagged versions and their notes are available under [Releases](https://github.com/mateuszruszkowski/omarchy-workspace-orb/releases).

## Development

Clone the repository and run the checks from its root. The model tests use Node.js built-ins. The compositor callback tests use Lua 5.4 and synthetic windows and monitors. Manifest validation uses an installed copy of Omarchy.

```sh
node --test
lua tests/window-drop.lua
omarchy plugin validate .
```

Interaction settings are stored in `$XDG_CONFIG_HOME/omarchy/workspace-orb.ini` and monitor positions in `$XDG_STATE_HOME/omarchy/workspace-orb.ini`. The usual defaults are `~/.config` and `~/.local/state`. The repository includes an [agent and contributor guide](AGENTS.md) with the live verification steps.

Released under the [MIT License](LICENSE).
