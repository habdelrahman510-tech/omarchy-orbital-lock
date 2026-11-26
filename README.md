# Orbital Lock

![Orbital Lock screenshot](orbit-lock.png)

A theme-aware Omarchy 4 lock screen with smoothly rotating minute and second
rings, a comet-and-satellite animation that makes the minute orbit visibly
move, an hour readout inside the orbit, and a centered date. It keeps Omarchy's
native PAM, fingerprint, idle, and Wayland session-lock implementation and
replaces only the presentation layer.

When an enrolled fingerprint reader is available, the password pill shows a
fingerprint icon with a scanning halo driven by the live fingerprint PAM state.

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

## Preview

Preview while the desktop is unlocked:

```bash
omarchy-shell lock preview
```

Click anywhere to close the preview. The preview simulates the fingerprint scan
animation, but authentication, password submission, and power actions remain
disabled. Do not edit or update lock-plugin QML while the session is actually
locked.

## Settings window

```bash
omarchy-shell lock settings
```

Opens a panel with a real live lock preview and every presentation toggle.
Changes show in the preview immediately. Save rewrites only this plugin's entry
in `~/.config/omarchy/shell.json` through a temp file and rename, keeping one
timestamped backup per save. The command is refused while the session is locked;
run it again to close the panel. Restart the shell for saved settings to affect
the real lock surface.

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
  "showAuthMethods": true,
  "showPeekPassword": true,
  "failureSound": false,
  "failureSoundPath": "",
  "failurePulse": true,
  "crossfade": false,
  "liveRim": true,
  "parallax": true,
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
- `showAuthMethods`: show the configured PAM routes beside the identity
- `showPeekPassword`: show the reveal button and enable `Ctrl+E`
- `failureSound`: play a sound on a bad key; off by default
- `failureSoundPath`: custom sound file; empty uses the freedesktop warning
- `failurePulse`: one-shot expanding ripple on a bad key
- `crossfade`: 180 ms desktop-to-lock dissolve; off by default
- `liveRim`: slow accent-coloured pulse on the orbit rim
- `parallax`: slow overscanned wallpaper drift behind the blur
- `reducedMotion`: turns off minute motion, rim pulse, parallax, and crossfade

The failure sound uses `pw-play` if present and never changes notification or
crash settings. The crossfade captures a desktop still before locking and falls
back to the immediate blurred wallpaper if capture or handoff fails.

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

MIT. Omarchy portions retain their upstream MIT terms. See `LICENSE` and
`UPSTREAM.md`.
