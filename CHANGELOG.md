# Changelog

## 0.6.0 — 2026-12-05

- Omafaze is now a feature inside Orbital Lock instead of a neighbour. The
  plugin speaks to the local broker on `/run/omafaze.sock` itself
  (`VERIFY <user> omafaze-lock`) and reads enrolled appearances with `META`.
  The `omafaze-lock` PAM route, the `omafaze` CLI availability probe, the
  status-file reader, and the `omafaze reset` wrapper are gone, so package
  updates and `omafaze doctor` have nothing in the lock path to reconfigure.
- A face match still clears the broker's own lockout; a password unlock sends
  `RESET` over the same socket. Face failures remain separate from the
  escalating password lockout.
- The post-update hook no longer runs `omafaze doctor --after-update`. That
  doctor scored this lock-only setup as broken and switched the session back to
  `omarchy.lock`, silently disabling Orbital Lock.
- Fixed a repeated `position of null` warning in the media position ticker.

## 0.5.3 — 2026-12-01

- Fixed a lockout where a correct password or face match never released the
  session. The unlock fade referenced the lock view through an id outside its
  component scope, so the request threw before the release ran and left the
  unlock guard latched for the rest of the lock. The fade is now requested
  through a property and answered by the view's exit signal, with the safety
  timer still releasing the session if that signal never arrives.

## 0.5.2 — 2026-12-01

- Fixed a blank lock screen when locking with `Super+L`. The session-lock
  surface is opaque again and the crossfade is driven by its secure state, with
  a creation-time fallback, so the lock view cannot stay at zero opacity.

## 0.5.1 — 2026-12-01

- Face scanning now begins the moment the lock surface becomes secure, instead
  of waiting for pointer or keyboard activity. Pointer movement, typing, lid
  resume, and glyph clicks still request a rescan with a short cooldown.
- A successful face match plays the full pixel check-mark and settle animation
  for about 2.4 seconds before the unlock completes.
- The lock surface crossfades in on lock and out on unlock with a subtle scale.
  The session lock stays held until the exit animation finishes, so the desktop
  is never revealed early.

## 0.5.0 — 2026-11-30

- Added optional face unlock through Omafaze's separate `omafaze-lock` PAM
  route. When configured, its pixel glyph takes the pill's left slot and a
  click, key, pointer movement, or lid resume starts a scan.
- Added short scan, attention, and head-turn hints above the pill. The idle
  hint remains exactly `Waiting For you, Master`.
- Face success lets the check mark draw before unlocking through Orbital Lock's
  own success path. Face failure reuses the comet inhale and stays separate
  from the escalating password lockout; Omafaze owns its own face lockout.
- Vendored Omafaze's MIT-licensed `FaceGlyph.qml` with attribution in `NOTICE`.
  Its settings, enrollment, SDDM, sudo, polkit, and password routing are not
  imported.

## 0.4.12 — 2026-11-29

- Added an escalating lock-screen lockout for wrong passwords. Five failures
  block input for five minutes; every further group of five failures adds five
  minutes to the lockout.
- During lockout the pill shows a live countdown and both password and
  fingerprint submission are blocked. The counter and countdown reset on unlock.
- This is lock-screen only; system PAM configuration is untouched.

## 0.4.11 — 2026-11-29

- A wrong password no longer coasts the rings around the orbit. The auth ramp
  is cancelled on failure and `authPhase` stays fixed.
- Instead, the comet's halo contracts back into it over 420 ms while the comet
  brightens, then the glow fades over 700 ms. The pill shake and error border
  remain; a successful authentication still gets the usual coast.

## 0.4.10 — 2026-11-27

- Made the full presentation set permanent: glass sheen, focus glow, pill
  rebound, caret bloom, sheen sweep, submit ring, auth ramp, and the comet's
  simultaneous glow-and-emit no longer consult `reducedMotion`.
- `reducedMotion` is still parsed for existing configs but is now a legacy key
  with no visual effect.

## 0.4.9 — 2026-11-27

- Removed all positional motion from the orbital keystroke feedback. The comet
  now stays on its exact time position and simply glows while emitting an
  expanding halo at the same instant the pill pulses. Failed keys use the same
  simultaneous glow-and-emit feedback.

## 0.4.8 — 2026-11-27

- Corrected the orbital pulse: every keystroke — including backspace — and a
  failed key now surge in the same forward direction. The motion follows the
  pill's exact 120 / 260 / 320 ms rhythm and never crosses back through zero.

## 0.4.7 — 2026-11-27

- Replaced the per-keystroke border ring with a slow, springy pill rebound: a
  quick compress, an overshoot, then a long elastic settle. Inserted characters
  also bloom softly at the caret and lift the glass sheen briefly.
- Submit now sweeps a narrow highlight across the pill. The orbit answers each
  keystroke with a decaying comet nudge, a detent tick, and a short trail boost.
- Authentication is now a ramp that coasts to a stop instead of an endless spin;
  a failed key gives the orbit a brief reverse kick. `reducedMotion` collapses
  every input animation to a quiet fade.

## 0.4.6 — 2026-11-27

- Removed the auth-method badge row permanently, including its `showAuthMethods`
  setting. Password peek, the glass pill, and focus glow remain.

## 0.4.5 — 2026-11-27

- Aligned the auth-method badge row's start with the "SESSION LOCKED" status
  line instead of the column's right edge.

## 0.4.4 — 2026-11-27

- Restored right-edge alignment of the auth-method badge row with the
  right-aligned machine name.

## 0.4.3 — 2026-11-27

- Nudged the auth-method badge row slightly left so it sits more comfortably
  below the identity label.

## 0.4.2 — 2026-11-27

- Relabelled the password auth-method badge from "KEY" to "ACCESS".

## 0.4.1 — 2026-11-26

- Reverted the failure sound and orbit ripple, desktop crossfade, rim pulse and
  parallax, and the settings window. Only the glass pill and auth affordances
  from 0.4.0 remain.
- Changed the idle password-pill hint from "WAITING FOR KEY" to the requested
  "Waiting For you, Master".

## 0.4.0 — 2026-11-26

- Added a restrained glass sheen on the password pill with three corner
  presets and an optional focus glow.
- Added an auth-method row and a password peek button; `Ctrl+E` toggles the
  reveal while the input is live.
- Added an opt-in wrong-password sound via `pw-play` and a one-shot orbit ripple.
- Added an opt-in desktop crossfade with a hard fallback to the instant wallpaper.
- Added an accent rim pulse and slow wallpaper parallax.
- Added a settings window with a live preview and atomic saves.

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
