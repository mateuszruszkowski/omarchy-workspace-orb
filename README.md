# Workspace Orb

A small translucent circle shows the active workspace on each monitor. Move the pointer near it to enlarge it, then click or hover for two seconds to see that monitor’s workspaces and the apps on each one. Select a row to switch. Assigned empty workspaces appear in the list too.

![Workspace Orb on a sample display, showing the active workspace and the applications on each workspace](docs/preview.png)

## Install on Omarchy

Requires the Omarchy shell with its Quickshell plugin API and a running Hyprland session.

```sh
omarchy plugin add https://github.com/mateuszruszkowski/omarchy-workspace-orb.git --enable
omarchy bar move matt.workspace-orb --after omarchy.clock
```

The second command puts the settings icon immediately after the built-in clock. If you use a different clock, place the icon from the bar settings instead.

## Using the orb

- Drag the circle to place it anywhere on its monitor. It stays where you release it. Each output remembers its own position.
- Click the circle for immediate access, or leave the pointer on the visible circle until the workspace list opens. Choose a row to switch. Esc or a click outside the card on the same monitor closes the list.
- Open the small settings icon beside the clock to change the orb on every monitor. Preferences take effect immediately and persist across shell restarts.

| Setting | Default | Effect |
| --- | --- | --- |
| Size | 42 px | Resting diameter in logical pixels at the default shell scale |
| Proximity range | 100% | Distance beyond the resting circle’s edge, measured in resting diameters |
| Zoom | 150% | Enlarged diameter. Set to 100% for a fixed-size circle |
| Opacity | 74% | Resting background opacity |
| Open on hover | On | Opens the workspace list while the pointer rests on the visible circle |
| Hover delay | 2 s | Time on the circle before the list opens |

Workspace numbers come from Hyprland’s current workspace ownership and numeric workspace rules assigned to an output by name or description. Window counts group applications by their desktop-entry display name. The plugin ships English and Polish labels and uses the active Omarchy theme.

## Update or disable

```sh
omarchy plugin update matt.workspace-orb
omarchy plugin disable matt.workspace-orb
```

Updates follow the repository’s default branch. Tagged versions and their notes are available under [Releases](https://github.com/mateuszruszkowski/omarchy-workspace-orb/releases).

## Development

Clone the repository and run the checks from its root. The model tests use Node.js built-ins and synthetic inputs. Manifest validation uses an installed copy of Omarchy.

```sh
node --test
omarchy plugin validate .
```

Interaction settings are stored in `$XDG_CONFIG_HOME/omarchy/workspace-orb.ini` and monitor positions in `$XDG_STATE_HOME/omarchy/workspace-orb.ini`. The usual defaults are `~/.config` and `~/.local/state`. The repository includes an [agent and contributor guide](AGENTS.md) with the live verification steps.

Released under the [MIT License](LICENSE).
