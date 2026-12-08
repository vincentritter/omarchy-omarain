# Omarain

This file is for someone changing Omarain. How to install and use it lives in [README.md](README.md).

Omarain is an Omarchy bar plugin with a wallpaper rain service.

## Layout

`Omarain.qml` is the bar widget and panel. `Service.qml` draws the rain field and fetches weather. Decisions that can be tested without Quickshell belong in `RainModel.js`. `OmarainIcon.qml` draws the bar and hero mark as QML rectangles, not a rasterized SVG. `WeatherStage.qml` is the interactive live weather window behind the panel hero. `LookRain.qml` is the chip-hover preview. `state-io.py` reads and writes state, fetches weather, and reads the accelerometer. Do not go back to `FileView.setText`, `curl`, or `StdioCollector` on an unbounded child.

The live copy Omarchy loads is `~/.config/omarchy/plugins/vincentritter.omarain`. Copy changed files there and run `omarchy restart shell`. Plugin hot reload of QML is unreliable; a restart is the check that counts.

## Tests

```bash
node --test RainModel.test.js
python3 state-io.test.py
```

A new decision (mode, precipitation type, intensity, follow weather, look, speed, storm lightning, fullscreen coverage, weather URLs, precipitation) belongs in `RainModel.js` with a test that fails if that decision flips. QML is not unit-tested. Prove UI by using it in the running shell.

Follow weather runs on current precipitation at the weather widget's location, or this hour's Open-Meteo slot when the current snapshot is dry, switching automatically to snow for WMO snow codes (`71–77`, `85–86`). Later hours stay unused. Open-Meteo is the first weather source. Last manual intensity and precipitation type (`precip`) are separate persisted fields; hide both the Rain/Snow picker and the intensity slider while Follow weather is on. The mixed neon look is `candy`; the icy winter look is `frost`. Unknown looks, including `psychedelic`, normalize to theme. Matrix glyphs are rain-only and hidden when snow is active. Storm lightning fires only during `torrential` rain or live thunderstorm codes (`95+`), never during snow. Chip hover previews use `previewFallScale`, not the sim `speedScale`.

## UI

Match the built-in Omarchy panels so the widget feels native: `PanelHero`, `PanelSectionHeader`, `PanelSeparator`, `ToggleSwitch`, `PanelSlider`, `CursorSurface`, `PanelActionButton`. Do not invent form chrome.

The bar and hero mark is `OmarainIcon` (raindrops or pixel snow flurry; animated only in the panel hero, static in the bar). Do not bring back SVG tiles. `WeatherStage` frames `PanelHero` with a live preview of active or hovered settings, cursor wind, click bursts, and Shift-click slow motion. Type, look, and speed chips overlay `LookRain` on cursor; Candy's underline is a neon stripe. The help mark on the hero opens the about page; do not mention that page in the README.

Keep comments out of QML and JS unless the code cannot express a constraint.

## Persistence

Rain state lives in `~/.local/state/omarchy/omarain.json`. Weather location is `~/.local/state/omarchy/settings/weather.json` and may be missing. Reads and writes go through `state-io.py` with `O_NOFOLLOW` and a 64KiB cap. `FileView` is a watcher only (`preload: false`, `blockAllReads: true`). Fetch hosts are Open-Meteo and geojs over HTTPS. About links are `xdg-open --` after `openUrlAllowed`. IPC is `open`, `close`, `toggle`, and `toggleRain` only. Writes go through `mergeState` so a mode change does not drop intensity, precipitation type, resume mode, look, or speed.

## Screenshots

`preview.png` is the panel card. `screenshots/` has the panel and wallpaper rain shots. Recapture on an empty workspace so the terminal is not in the crop. Candy and Heavy make the rain read in a still; restore Theme and Steady afterwards. Do not commit a panel that opens the about page on every click; that is only a local capture trick.

## Git

Atomic commits. One coherent change per commit. Do not attribute commits to a tool.
