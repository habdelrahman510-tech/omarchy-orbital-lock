# Changelog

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
