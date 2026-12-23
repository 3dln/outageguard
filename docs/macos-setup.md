# macOS setup

This guide covers the macOS v1 app in [`apps/macos`](../apps/macos).

## Requirements

- macOS 13 Ventura or later
- A VPN already configured in **System Settings → Network / VPN** so it appears
  in `scutil --nc list`
- Administrator approval when applying or cancelling the power schedule

## FileVault, auto-login, and UPS

Scheduled `pmset` wake/power-on can boot the Mac, but login still depends on
disk encryption:

| Setup | What happens after a scheduled power-on |
| --- | --- |
| FileVault **Off** + auto-login **On** | The Mac can reach the desktop unattended. OutageGuard's LaunchAgent can connect the VPN and start gated apps. |
| FileVault **On** | The Mac stops at the unlock screen. Auto-login is unavailable. Nobody is logged in, so the VPN gate cannot run until someone unlocks the disk. |
| UPS | A UPS can keep the Mac awake through a short outage so you never shut down. This avoids the FileVault trade-off, at the cost of hardware. |

OutageGuard's Doctor warns when FileVault is On. Choose the trade-off that
matches your threat model:

- Prefer FileVault if disk theft matters more than unattended boot.
- Prefer auto-login only on a physically trusted machine.
- Prefer a UPS if you need both encryption and continuity.

## The `pmset` 10-minute warning

`pmset repeat shutdown` does not power off at the scheduled instant. macOS shows
a countdown, typically **10 minutes**, then shuts down.

If you want the Mac to actually power off at `08:55`, OutageGuard schedules the
`pmset` trigger at `08:45`.

Midnight wraparound is handled:

- Desired shutdown `00:05` with a 10-minute lead → trigger `23:55` on the
  **previous** day
- The day mask rotates backward when that wrap happens (Monday → Sunday)

Preview the exact command in Settings → Schedule before applying it. Applying
the schedule asks for an administrator password.

Useful checks:

```bash
pmset -g sched
```

## VPN-first startup without paid On Demand

Many VPN clients sell an "On Demand" or always-on feature. OutageGuard does not
need that. After login it:

1. Waits for a default network route (`route -n get default`)
2. Reads `scutil --nc status "MyVPN"`
3. Starts the service with `scutil --nc start "MyVPN"` and retries
4. Optionally opens a fallback `.app` in the background if the tunnel stays down
5. Waits for `Connected`, then a short settle delay
6. Launches gated apps in order

This works with clients that register a macOS VPN service, including V2Box,
Hiddify, v2RayTun, Happ, WireGuard, and similar tools. Some of them, especially
V2Box, occasionally need their GUI app open before the extension will connect.
Set **Fallback VPN app** for that case.

OutageGuard stores only the **service name**, never a password or token.

## Login Items deduplication

If an app is both a gated OutageGuard app and a macOS Login Item, it can start
**before** the VPN. Doctor and the Apps tab warn about duplicates. You can
remove the Login Item after confirmation.

Also disable **Reopen windows when logging back in** if restored apps race the
VPN gate. See [troubleshooting](troubleshooting.md).

## LaunchAgent

Settings → Readiness & Logs can install:

`~/Library/LaunchAgents/io.outageguard.startup.plist`

The agent runs `OutageGuard --run-startup` at login. Installing it writes the
boot guard first so the current session does not relaunch apps.

## First-run checklist

1. Build or install `OutageGuard.app`.
2. Open Settings → Schedule, set the outage window, apply the schedule.
3. Open Settings → VPN & Startup, pick the `scutil` service name.
4. Add gated apps and remove them from Login Items.
5. Install the LaunchAgent.
6. Copy or sync the AI pause/resume prompt.
7. Run Doctor and fix any warnings.
