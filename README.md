# Orbital Lock

![Orbital Lock screenshot](orbit-lock.png)

A theme-aware Omarchy 4 lock screen with smoothly rotating minute and second
rings, a comet-and-satellite animation that makes the minute orbit visibly
move, an hour readout inside the orbit, and a centered date. It keeps Omarchy's
native PAM, fingerprint, idle, and Wayland session-lock implementation and
replaces only the presentation layer.

When an enrolled fingerprint reader is available, the password pill shows a
fingerprint icon with a scanning halo driven by the live fingerprint PAM state.

With Omafaze installed and enrolled, the pill's left slot instead shows Omafaze's
pixel face glyph. Face unlock is built into Orbital Lock: the plugin speaks to
Omafaze's local broker on `/run/omafaze.sock` directly, with no Omafaze plugin,
PAM route, CLI wrapper, or settings UI in between. A scan starts as soon as the
lock surface is secure; pointer movement, typing, lid resume, or a click on the
glyph can request another scan. Short head-turn and attention hints appear above
the pill while the camera is working, and a match plays the full check-mark
settle for about 2.4 seconds before unlocking. The password field and `Ctrl+E`
are unchanged, and face failures never feed the password lockout — the broker
owns its own face lockout and clears it on a match. If both face and fingerprint
are configured, face takes the glyph slot and the fingerprint affordance stays
in the hint text.

Typing gives the pill a slow spring rebound and a soft caret bloom. At the same
instant the comet glows and emits an expanding halo without ever leaving its
exact time position. Submitting sweeps the glass and ramps the rings until
authentication settles. A wrong password keeps the pill shake and error border,
but the rings hold still: the comet's halo contracts back into it while the
comet brightens, then fades. These effects are always on; `reducedMotion`
remains a legacy config key but no longer changes the presentation. The lock
surface itself fades and scales in on lock and out on unlock; the session lock
stays held until the exit fade completes.

Five wrong passwords trigger a five-minute lockout that blocks password and
fingerprint input. Every further group of five wrong attempts adds five minutes
to the lockout: 5 failures = 5 minutes, 10 = 10 minutes, 15 = 15 minutes, and so
on. The counter and countdown reset on unlock. This is lock-screen only; system
PAM is unchanged.

While an MPRIS player reports a track, a now-playing card sits under the date
with title, artist, a progress line, and previous/play-pause/next controls. The
controls go live once the session is securely locked; the preview shows an inert
sample card when nothing is playing.

The composition is visually inspired by qylock's GPL-3.0 Clockwork/Orbital skin
by Darkkal44. Orbital Lock is an original QML implementation and includes none
of qylock's code, fonts, or assets.

## Install

```bash
omarchy plugin add https://github.com/habdelrahman510-tech/omarchy-orbital-lock.git --enable
```

Enabling this plugin disables `omarchy.lock`. Disabling or removing it restores
the stock lock screen automatically:

```bash
omarchy plugin disable dumidu.orbital-lock
omarchy plugin remove dumidu.orbital-lock
```

### Face unlock (built in)

Orbital Lock contains the face client. Install Omafaze's signed Arch package and
enrol once:

```bash
omafaze enroll
```

That is the only Omafaze command the lock needs. The plugin reads enrolled
appearances and requests scans over the local broker socket, so there is nothing
to toggle and no PAM stack to keep in sync.

Do **not** run `omafaze setup`, `omafaze sync`, or enable
`io.github.palprateek.omafaze`. Those install Omafaze's rival lock plugin and its
post-update doctor, which re-enables `omarchy.lock` and disables Orbital Lock.
If a future package update does that, the guarded
`~/.config/omarchy/hooks/post-update.d/omafaze` hook reports it instead of
running the destructive doctor.

## Preview

Preview while the desktop is unlocked:

```bash
omarchy-shell lock preview
```

Click anywhere to close the preview; it fades out with the same crossfade as the
real lock surface. The preview simulates the fingerprint scan animation and shows
the face glyph when Omafaze is configured, but authentication, face scans,
password submission, and power actions remain disabled. Do not edit or update
lock-plugin QML while the session is actually locked.

## Settings

Settings live inline with the plugin entry in `~/.config/omarchy/shell.json`:

```json
{
  "id": "dumidu.orbital-lock",
  "backgroundMode": "wallpaper",
  "dimOpacity": 0.48,
  "screenBlankSeconds": 300,
  "hourFormat": "24",
  "showSecondsRing": true,
  "showMinuteMotion": true,
  "showPowerActions": true,
  "showMediaControls": true,
  "identityLabel": "",
  "glassPill": true,
  "pillStyle": "pill",
  "pillOpacity": 0.28,
  "focusGlow": true,
  "showPeekPassword": true,
  "reducedMotion": false
}
```

- `backgroundMode`: `wallpaper` or `solid`
- `dimOpacity`: `0` through `0.85`
- `screenBlankSeconds`: seconds after locking before displays power off; `5` through `3600` (default: `300`)
- `hourFormat`: `24` or `12`
- `showSecondsRing`: show the outer seconds ring
- `showMinuteMotion`: show the moving minute comet, its fading trail, and the counter-sweeping satellite
- `showPowerActions`: show reboot and shutdown actions
- `showMediaControls`: show the now-playing card and playback controls while locked
- `identityLabel`: custom lower-right label; empty uses the current username
- `glassPill`: restrained translucent sheen inside the password pill
- `pillStyle`: `pill`, `rounded`, or `square`
- `pillOpacity`: `0.05` through `0.85`
- `focusGlow`: brighten the pill border while the input has focus
- `showPeekPassword`: show the reveal button and enable `Ctrl+E`
- `reducedMotion`: legacy key, retained for existing configs but no longer used

Reboot and shutdown require two clicks within five seconds and are available
only after Wayland confirms that the session is securely covered.

## Development

```bash
scripts/test.sh
omarchy-shell lock preview
```

The upstream lock service is security-sensitive. `scripts/check-upstream.sh`
alerts maintainers when the installed Omarchy service no longer matches the
reviewed baseline documented in `UPSTREAM.md`.

## License

MIT. Omarchy portions retain their upstream MIT terms. The vendored Omafaze
`FaceGlyph.qml` carries its own MIT attribution. See `LICENSE`, `NOTICE`, and
`UPSTREAM.md`.
