# Mission Control for Omarchy

Live thumbnails of every open window, grouped by workspace. An overlay plugin for the Omarchy shell.

![Mission Control showing windows grouped by workspace](screenshot.png)

## Install

    omarchy plugin add https://github.com/atish23/omarchy-mission-control.git --enable

## Open it

Toggle command:

    omarchy-shell shell toggle atish23.mission-control {}

Middle mouse click, in `~/.config/hypr/bindings.lua`:

```lua
o.bind("mouse:274", "Mission Control", "omarchy-shell shell toggle atish23.mission-control {}")
```

Binding the middle button this way takes it away from apps (paste, open in new tab).

Three-finger swipe up, in `~/.config/hypr/input.lua`:

```lua
hl.gesture({ fingers = 3, direction = "up", action = "unset" })
hl.gesture({ fingers = 3, direction = "up", action = function() hl.dispatch(hl.dsp.exec_cmd("omarchy-shell shell toggle atish23.mission-control {}")) end })
```

## Use it

- Click a thumbnail to go to that window.
- Click a workspace box to go to that workspace.
- `1`-`9`, or arrows and `Enter`, pick a window.
- `Esc`, or a click outside, closes it.
- Workspaces sit side by side, and thumbnails resize to fit one screen.

Tested on Omarchy 4.6.0 with Hyprland 0.57.2.

Not affiliated with or endorsed by Apple. "Mission Control" is Apple's name for a similar macOS feature.
