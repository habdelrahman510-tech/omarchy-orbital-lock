# Upstream lock-service baseline

`Service.qml` began as the MIT-licensed Omarchy 4.0.1 lock service:

- Source: `/usr/share/omarchy/shell/plugins/lock/Service.qml`
- SHA-256: `cf9da581ab749194d44d5f7f73dc028704373f59dd6b131a90b9c07419fed7c9`
- Retrieved: 2026-11-26 (baseline refreshed for the fork release)

The fork adds plugin settings, view properties, wallpaper preloading, confirmed
power-action plumbing, and the animated minute orbit. PAM, fingerprint, Wayland
session-lock, idle blanking, wake, preview, and stranded-lock recovery remain
the fork's own implementation of the original 4.0.1 baseline.

Omarchy 4.5.0 has since changed fingerprint retry and sleep handling. Those
changes are **not merged** into this fork; the refreshed hash records the
installed upstream state so drift is still detected, not an endorsement of the
divergence. Review and port those authentication changes before a future release.

Run `scripts/check-upstream.sh` after every Omarchy update. If it reports drift,
review the complete upstream diff before releasing another plugin version.
