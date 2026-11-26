# Changelog

## 0.4.0 — 2026-11-26

- Added a restrained glass sheen on the password pill with three corner
  presets (`pill`, `rounded`, `square`) and an optional focus glow. The sheen
  follows the pill radius exactly and does not sample or saturate the wallpaper.
- Added an auth-method row and a password peek button; `Ctrl+E` toggles the
  reveal while the input is live. Media controls are unchanged.
- Added an opt-in wrong-password sound via `pw-play` and a one-shot orbit ripple.
  No notification or crash plumbing is touched.
- Added an opt-in desktop crossfade: a pre-lock desktop still dissolves into the
  already-decoded blurred wallpaper in 180 ms, and the same frame covers the
  unlock handoff. A hard timeout falls back to the stock instant wallpaper.
- Added an accent rim pulse and a slow overscanned wallpaper parallax. Both are
  disabled by `reducedMotion` and cannot trigger a wallpaper reload.
- Added `omarchy-shell lock settings`, a window with a real live lock preview,
  all new toggles, atomic saves, and one timestamped backup per save. It is
  unavailable while the session is locked.
- Added tests for config normalization, the crossfade gates, and plugin-entry
  merging that proves other `shell.json` keys are untouched.

## 0.3.0 — 2026-11-26

- Added visible minute motion: a bright comet with a fading trail and a
  counter-sweeping satellite, both crossing the visible orbital arc and back
  once a minute. The clock readout stays exact; only the presentation moves.
- Added the `showMinuteMotion` setting (default on) for lower-power machines.
- Fixed the media progress bar: it now reads MPRIS position from the live
  getter, hides when `mpris:length` is unsupported, resets on track changes,
  and shows real progress in preview when a player is present.
- Preloaded wallpapers into Qt's image cache so the blurred background is
  present on the first visible lock frame.
- Refreshed the upstream baseline check and documented the intentional fork
  divergence from Omarchy 4.5.0's fingerprint changes.

## 0.2.3

- Upstream Orbital Lock plugin baseline: theme-aware orbital clock, native PAM
  and fingerprint authentication, power actions, and media controls.
