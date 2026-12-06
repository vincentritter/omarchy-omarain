# Changelog

## 1.2.3 — 2026-12-06

### Fixed

- Added an explicit `weatherConsent` marker in `omarain.json` so upgrades from legacy releases that auto-saved `"mode": "auto"` or `"resumeMode": "auto"` downgrade to manual rain and require a fresh opt-in before starting Open-Meteo or GeoJS requests.

Thanks to [@HANCORE-linux](https://github.com/HANCORE-linux) for catching the upgrade path during marketplace verification review.

## 1.2.2 — 2026-12-06

### Fixed

- Defaulted fresh installs and missing, invalid, or unreadable state files to manual `Steady` rain instead of `Auto`, so Omarain no longer sends saved coordinates to Open-Meteo or contacts GeoJS until Follow weather is explicitly enabled.
- Prevented failed or restarted `read-weather` runs in `Service.qml` from falling back to GeoJS IP geolocation, disclosed Open-Meteo and IP fallback in the Follow weather toggle copy, rejected out-of-range or non-finite coordinates, rejected userinfo in HTTPS redirects, and stopped `state-io.py read` from creating missing state directories.

Thanks to [@HANCORE-linux](https://github.com/HANCORE-linux) for catching this during marketplace verification review.

## 1.2.1 — 2026-12-03

### Fixed

- Stopped requesting weather location or forecasts at startup, on timers, or on file changes when Follow weather is off or Omarain is paused, and cancelled in-flight weather fetches when Follow weather is turned off.
- Enforced a whole-request deadline on weather fetches in `state-io.py` alongside the socket inactivity timeout and response size limit, plus a 15-second process watchdog in `Service.qml`, so slow or trickling responses cannot occupy the forecast slot.

Thanks to [@HANCORE-linux](https://github.com/HANCORE-linux) for catching both during marketplace verification review.

## 1.2.0 — 2026-11-29

### Added

- Snowfall simulation with square pixel flakes across three depth layers, gentler fall speeds, per-flake sideways sway, a slow wandering ambient breeze when wind is calm, and coalescing bottom-edge snowdrifts that slowly melt instead of splashing.
- Automatic rain-to-snow switching in Follow weather for WMO snow codes (`71–77`, `85–86`), plus a manual Rain / Snow selector in the panel when Follow weather is off.
- `Frost` look with an icy glacier palette alongside `Theme`, `Candy`, `Matrix`, and `Amber`.
- Restrained ambient lightning flashes behind the drops during `Torrential` rain and live thunderstorms (`WMO >= 95`), never during snow.
- Per-monitor Hyprland fullscreen detection that hides the overlay and pauses rendering while a real fullscreen window covers the screen.
- Snow-aware hover previews in `LookRain`, a pixel-flurry bar and hero icon in `OmarainIcon` when snow is active, and snow/rain-aware hero status labels.

### Changed

- Replaced the reactive QML `Repeater` in `Service.qml` with a free-list imperative item pool, lazy Matrix glyph delegates, opaque base colors with quantized opacity, and ~30 FPS timer pacing — cutting worst-case CPU usage by more than 5×.
- Added exact-match fast paths to string normalizers and hoisted ambient breeze calculation out of the per-cell loop in `RainModel.js`.
- Paused accelerometer tilt polling while precipitation is inactive.
- Hid Matrix `Glyphs` while snow is active.

### Fixed

- Dropped the removed `ScreenMoveRemap` component from `Service.qml` for current Omarchy shell compatibility.
- Qualified `Commons.Color` across QML files to avoid bare `Color` shadowing.
- Re-enabled `stdinEnabled` on `stateWrite` processes so consecutive state writes persist reliably.
- Kept keyboard focus on the selected chip when changing looks in the panel.
- Prevented small far-layer snowflakes from shrinking established snowdrifts.

## 1.1.0 — 2026-09-21

- Added the bar widget and Omarchy-styled keyboard panel with Follow weather, manual intensity slider (`Light`, `Steady`, `Heavy`, `Torrential`), speed presets (`Calm`, `Natural`, `Hyper`), looks (`Theme`, `Candy`, `Matrix` with optional glyphs, `Amber`), chip hover previews, and an about view.
- Added Open-Meteo current and this-hour precipitation lookup with geojs IP location fallback, wind lean, and IIO / Apple SMC accelerometer tilt.
- Hardened file I/O, HTTPS fetching, and IPC through `state-io.py` with `O_NOFOLLOW` and a 64 KiB cap.

## 1.0.0 — 2026-09-17

- Initial release: sparse pixel rain overlay on Hyprland's bottom layer using the active Omarchy theme palette.
