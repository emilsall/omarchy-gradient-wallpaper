# Gradient Wallpaper

Generate organic, grainy mesh-gradient wallpapers directly on the GPU inside Omarchy Shell — zero external dependencies, zero background daemons, instant 60fps live editing, smooth 420 ms crossfades, and clean restoration of your Omarchy theme wallpaper when disabled.

![Gradient Wallpaper preview](preview.png)

## Features

- **GPU mesh-gradient & grain shader**: Domain-warped organic multi-color fields (2–6 colors) with physically aligned analog film grain (`Chaos`, `Grain`, and `Layout seed`) rendered at native monitor resolution.
- **12 curated presets + live Omarchy Theme palette**: Includes **Coral & Teal** (`#ed625d`, `#42b6c6`, `#f79f88`, `#b2dfe6`, `#03232d`), **Midnight Aurora**, **Peach Horizon**, **Nordic Frost**, **Velvet Dusk**, **Emerald Mist**, **Solar Flare**, **Cyber Lavender**, **Moss & Gold**, **Rose Quartz**, **Abyssal Ink**, and **Terracotta Sea** — plus a live card generated from your active Omarchy theme.
- **Automatic Omarchy theme tracking**: Selecting **Theme** automatically regenerates your wallpaper whenever you switch Omarchy themes (and you can also enable **Always follow Omarchy theme** in Settings to override even custom presets on theme switches).
- **Full manual editor**: Add or remove 2–6 colors, edit via interactive Hue/Saturation/Lightness sliders or direct `#hex` input, pick swatches from your current Omarchy theme, tune Chaos and Grain in real time, step or shuffle the layout pattern, and import palettes from `coolors.co` URLs or hex lists.
- **Favorites**: Save named gradients with live thumbnails, apply with one click, and rotate through favorites automatically.
- **Scheduled auto-rotation**: Automatically switch wallpapers on login or every 15 min / 30 min / 1 h / 3 h / 6 h / daily — sourcing from **Random**, **Theme**, **Favorites**, or **Presets**.
- **Multi-monitor support**: Show the same gradient across **All** monitors, a **Unique** independent gradient per screen, or pin to a **Specific** Hyprland output while leaving other monitors on your theme wallpaper.
- **Optional live drift animation**: Subtle GPU-driven organic flow with adjustable speed (20–250%) while keeping matte film grain anchored.
- **Full-resolution PNG export**: Export the current gradient at native monitor resolution to `~/Pictures/Gradient Wallpapers/`.
- **Clean disable & restore**: Toggle off from the panel header, right-click the bar icon, or disable the plugin to smoothly fade out the gradient layer and reveal your Omarchy theme wallpaper.

## Screenshots

### Presets

Browse curated presets or generate a gradient live from your active Omarchy theme:

![Presets tab](screenshots/panel-presets.png)

### Manual Editor

Fine-tune 2–6 colors with visual Hue/Saturation/Lightness tracks, hex input, active theme swatches, real-time Chaos and Grain sliders, layout pattern seed controls, and URL palette import:

![Edit tab](screenshots/panel-edit.png)

### Favorites

Save custom or randomized gradients with names and switch between them at any time:

![Favorites tab](screenshots/panel-favorites.png)

### Settings

Configure multi-monitor behavior, automatic rotation schedule and source, Omarchy theme sync, live GPU drift animation speed, and bar placement:

![Settings tab](screenshots/panel-settings.png)

### Fullscreen Wallpapers

**Coral & Teal** (`chaos: 0.5`, `grain: 0.5`):

![Coral & Teal fullscreen wallpaper](screenshots/wallpaper-coral-teal.png)

**Midnight Aurora** (`chaos: 0.58`, `grain: 0.42`):

![Midnight Aurora fullscreen wallpaper](screenshots/wallpaper-midnight-aurora.png)

## Requirements

- Omarchy (Quickshell-based `omarchy-shell`)
- Hyprland (provided by Omarchy)

No extra system packages or background systemd services are required — the compiled Qt 6 RHI shader (`shaders/gradient.frag.qsb`) is bundled directly in the plugin.

## Installation

### Via Omarchy Plugin CLI (recommended)

```sh
omarchy plugin add https://github.com/emilsall/omarchy-gradient-wallpaper.git --enable
```

Omarchy clones and validates the plugin, registers it at `~/.config/omarchy/plugins/emilsall.gradient-wallpaper`, and enables its bar widget and background service.

### Local install from a cloned repository

```sh
git clone https://github.com/emilsall/omarchy-gradient-wallpaper.git
cd omarchy-gradient-wallpaper
./install.sh
```

Pass `--symlink` to symlink the working tree during development, or `--no-enable` to copy without enabling.

## Usage

### Bar Icon Shortcuts

| Action | Behavior |
| --- | --- |
| **Left-click** | Open or close the Gradient Wallpaper panel |
| **Middle-click** | Instantly generate a new random gradient wallpaper |
| **Right-click** | Toggle the wallpaper layer On / Off (restores theme wallpaper when off) |

### Settings Reference

All plugin settings are stored in `~/.config/omarchy/shell.json` and can be adjusted either from the panel or via `omarchy bar set emilsall.gradient-wallpaper <key> <value>`:

| Key | Options / Range | Default | Description |
| --- | --- | --- | --- |
| `enabled` | `On`, `Off` | `On` | Master toggle. When `Off`, the gradient layer fades out and your Omarchy theme wallpaper is restored. |
| `barSection` | `left`, `center`, `right` | `left` | Omarchy bar section hosting the plugin icon. |
| `monitorMode` | `all`, `per-screen`, `specific` | `all` | Same gradient on all monitors, unique gradient per monitor, or restricted to one output. |
| `targetMonitor` | Hyprland output name (e.g. `HDMI-A-1`) | `""` | Output used when `monitorMode` is `specific`. |
| `autoRotateMode` | `off`, `login`, `15m`, `30m`, `1h`, `3h`, `6h`, `24h` | `off` | Schedule for automatic wallpaper rotation. |
| `autoRotateSource` | `random`, `theme`, `favorites`, `presets` | `random` | Pool used for automatic rotations. |
| `themeSync` | `Off`, `On` | `Off` | Always switch to a theme gradient on Omarchy theme changes, even when using a custom preset or favorite. |
| `animate` | `Off`, `On` | `Off` | Enable slow GPU drift animation while keeping film grain anchored. |
| `animationSpeed` | `20`–`250` (%) | `100` | Speed multiplier for live drift animation. |

Saved gradients, per-monitor state, and favorites are persisted atomically in `~/.local/state/omarchy/gradient-wallpaper/state.json`. Exported PNGs are written to `~/Pictures/Gradient Wallpapers/`.

### Hyprland Keybinds & IPC

Control the plugin from scripts or Hyprland bindings via `omarchy-shell`:

```sh
# Generate a fresh random gradient
omarchy-shell emilsall.gradient-wallpaper randomize

# Shuffle layout pattern (keeps current colors, chaos, and grain)
omarchy-shell emilsall.gradient-wallpaper shuffle

# Generate a fresh gradient from the active Omarchy theme
omarchy-shell emilsall.gradient-wallpaper theme

# Cycle presets or favorites
omarchy-shell emilsall.gradient-wallpaper nextPreset
omarchy-shell emilsall.gradient-wallpaper nextFavorite

# Apply a preset by ID (e.g. coral-teal, midnight-aurora, velvet-dusk)
omarchy-shell emilsall.gradient-wallpaper applyPreset coral-teal

# Toggle wallpaper On/Off (restores theme wallpaper when off)
omarchy-shell emilsall.gradient-wallpaper toggle

# Open a specific panel tab (presets, edit, favorites, settings)
omarchy-shell emilsall.gradient-wallpaper openTab edit

# Export current wallpaper as PNG
omarchy-shell emilsall.gradient-wallpaper exportPng ""
```

## Disabling & Removing

To temporarily restore your Omarchy theme wallpaper without removing the plugin:

- Toggle the switch in the panel header, or
- Right-click the bar icon, or
- Run `omarchy plugin disable emilsall.gradient-wallpaper`

To uninstall completely:

```sh
omarchy plugin remove emilsall.gradient-wallpaper
```

Or if installed locally with `./install.sh`:

```sh
./uninstall.sh             # keeps saved favorites in ~/.local/state/omarchy/gradient-wallpaper
./uninstall.sh --purge-state  # also deletes saved state and favorites
```

## Development

To modify the GLSL fragment shader (`shaders/gradient.frag`) and rebuild the Qt 6 RHI shader bundle (`shaders/gradient.frag.qsb`), ensure Qt 6's `qsb` tool (`qt6-shadertools`) is installed and run:

```sh
./shaders/compile.sh
```

Validate the manifest at any time with:

```sh
omarchy plugin validate .
```

## License

[MIT](LICENSE)
