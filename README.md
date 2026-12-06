# Omarain

Omarain is a blissful rain and snow overlay on the Omarchy wallpaper, for a bit of ambiance. Raindrops fall in front of the current background and kick a few specks sideways when they hit the bottom edge; snowflakes sway down on a gentle breeze and settle into soft pixel drifts before melting away. Most drops use the theme foreground at two opacities; a thinner slice uses the accent, the way Omarchy's screensaver throws a few brighter glyphs through the rain.

![Omarain over the wallpaper](screenshots/rain.png)

It sits on Hyprland’s bottom layer, so windows and the bar stay above it. The surface does not take clicks, and pauses on any monitor covered by a fullscreen window. Double-clicking the desktop still opens the wallpaper picker.

If the machine exposes an accelerometer (IIO or Apple SMC `position`), tilting the chassis leans the rain and snow.

## Use

Left-click the bar icon to open the panel. The switch turns the overlay off and on, restoring the last mode. Right-click the icon to do the same without opening the panel.

Omarain starts in manual Steady rain with Rain/Snow and intensity controls visible. Turning Follow weather on matches rain or snow at the weather widget's location while precipitation is falling outside. Open-Meteo supplies the current snapshot, and this hour if that snapshot is already dry. If the location is missing, Omarain asks geojs for an IP location, then Open-Meteo. Torrential rain and live thunderstorms add occasional subtle lightning flashes behind the drops. The panel also sets speed and look. Candy is mixed neon, Frost is icy glacier tones, and Matrix can fall as glyphs in rain mode.

![Omarain panel](preview.png)

## Install

```bash
omarchy plugin add https://github.com/vincentritter/omarchy-omarain.git --enable
```

That lands in `~/.config/omarchy/plugins/vincentritter.omarain`. Omarain complements [Tinytray](https://github.com/vincentritter/omarchy-tinytray): rain on the wallpaper, widgets in the drawer. Host it there, or leave it on the right of the bar.

## Update

```bash
omarchy plugin update vincentritter.omarain --yes
```

## Remove

```bash
omarchy plugin remove vincentritter.omarain --yes
```

Disable without removing with `omarchy plugin disable vincentritter.omarain`. `~/.local/state/omarchy/omarain.json` is left in place so a later install can restore precipitation type, intensity, look, and speed.

## Tests

From the checkout:

```bash
node --test RainModel.test.js
python3 state-io.test.py
```

Omarain is [MIT](LICENSE) licensed. It needs Omarchy. State, weather, and tilt use Python 3.

Built by [Vincent Ritter](https://vincentritter.com?ts=omarain).
