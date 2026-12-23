# OutageGuard

<p align="center">
  <strong>برق‌گارد</strong> — a macOS menu bar utility for scheduled power outages
</p>

<p align="center">
  <a href="https://github.com/3dln/outageguard/actions/workflows/ci.yml"><img src="https://github.com/3dln/outageguard/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="https://github.com/3dln/outageguard/blob/main/LICENSE"><img src="https://img.shields.io/badge/License-MIT-yellow.svg" alt="License: MIT"></a>
  <img src="https://img.shields.io/badge/platform-macOS%2013%2B-blue" alt="macOS 13+">
  <img src="https://img.shields.io/badge/telemetry-none-success" alt="No telemetry">
</p>

<p align="center">
  <a href="README.fa.md">نسخهٔ فارسی</a>
  ·
  <a href="docs/macos-setup.md">macOS setup</a>
  ·
  <a href="docs/architecture.md">Architecture</a>
  ·
  <a href="https://github.com/3dln/outageguard">github.com/3dln/outageguard</a>
</p>

OutageGuard helps people who live with **scheduled daily power outages** shut a
Mac down cleanly, boot it again afterwards, bring the VPN up **before** other
startup apps, and keep AI coding assistants such as Claude Code and Freebuff
aware of the pause/resume window.

The first release is **macOS only**. Windows and Linux are planned; those
directories are honest placeholders, not unfinished apps.

## Why this exists

A typical outage day looks like this:

1. Power is scheduled to drop, for example `09:00`–`11:00`.
2. The Mac should shut down a few minutes earlier so disks and editors close cleanly.
3. After power returns, the Mac should wake, log in if you chose auto-login, and
   connect the VPN **before** browsers, editors, and agents start.
4. Coding agents should stop risky writes before the shutdown warning and resume
   from a checkpoint afterwards.

macOS already has the pieces (`pmset`, `scutil --nc`, LaunchAgents), but they
are easy to misconfigure. `pmset repeat shutdown` also shows a **10-minute
countdown**, so a naive `08:55` schedule actually powers off around `09:05`.

## Features

- **Power schedule** with desired shutdown, power-on, weekday mask, and the
  macOS warning-lead offset, including midnight wraparound
- **VPN-first startup gate** using `scutil --nc` — no paid On Demand feature
- Optional background launch of a VPN `.app` when the tunnel needs its GUI
- **Gated startup apps** with hidden launch, ordering, and Login Items warnings
- **AI pause/resume prompt** with template variables, clipboard copy, and
  marker-delimited sync into `~/.claude/CLAUDE.md` or other Markdown files
- **Doctor** checks for FileVault, live `pmset` mismatch, VPN state, LaunchAgent,
  and duplicate Login Items
- English and Persian UI, offline-first, **zero telemetry**, no stored VPN secrets

## Architecture

```mermaid
flowchart LR
  UI[Menu bar + Settings] --> Mac[macOS adapters]
  CLI[LaunchAgent CLI] --> Mac
  Mac --> Core[OutageGuardCore]
  Core --> Config[Shared JSON config]
```

```mermaid
sequenceDiagram
  participant App as OutageGuard
  participant Mac as macOS
  participant VPN as VPN
  participant Apps as Gated apps

  App->>Mac: pmset shutdown early by the warning lead
  Mac->>Mac: Countdown, power off, later power on
  Mac->>App: LaunchAgent --run-startup
  App->>App: Wait for default route
  App->>VPN: scutil start, retry, optional fallback app
  VPN-->>App: Connected
  App->>Apps: Launch in order
```

More detail: [docs/architecture.md](docs/architecture.md).

## macOS quickstart

Requirements: macOS 13+, Xcode 15+ / Swift 5.9+.

```bash
git clone https://github.com/3dln/outageguard.git
cd outageguard/apps/macos
swift test
swift build
swift run OutageGuard
```

Then:

1. Open the menu bar icon → **Open Settings**.
2. Set the outage window and **Apply Schedule** (administrator prompt).
3. Pick the VPN service name from `scutil --nc list`.
4. Add gated apps and remove them from macOS Login Items.
5. Install the LaunchAgent.
6. Copy or sync the AI prompt.

Package a local app bundle:

```bash
apps/macos/scripts/package-app.sh
# optional disk image
apps/macos/scripts/package-app.sh --dmg
```

The bundle is written to `apps/macos/dist/OutageGuard.app` and ad-hoc signed.

## FileVault and auto-login

| Choice | Result after a scheduled power-on |
| --- | --- |
| FileVault Off + auto-login On | Unattended desktop; the VPN gate can run |
| FileVault On | Stops at the unlock screen; auto-login is unavailable |
| UPS | Can keep the Mac awake through a short outage and avoid shutdown |

FileVault protects a stolen disk. Auto-login is convenient and weaker. A UPS
avoids the trade-off if you can buy one. Doctor warns when FileVault is On.
Details: [docs/macos-setup.md](docs/macos-setup.md).

## Build and test

```bash
cd apps/macos
swift build
swift test
swift run OutageGuard --validate-config ../../config.example.json
bash -n scripts/package-app.sh
```

CI runs the same checks on `macos-latest`.

## Roadmap

| Platform | Status |
| --- | --- |
| macOS | v1 — implemented in [`apps/macos`](apps/macos) |
| Windows | Planned — [`apps/windows`](apps/windows/README.md) |
| Linux | Planned — [`apps/linux`](apps/linux/README.md) |

See [docs/roadmap.md](docs/roadmap.md) and
[docs/platform-adapters.md](docs/platform-adapters.md).

## Documentation

- [Architecture](docs/architecture.md)
- [macOS setup](docs/macos-setup.md)
- [Config schema](docs/config-schema.md)
- [Platform adapters](docs/platform-adapters.md)
- [AI pause/resume](docs/ai-pause-resume.md)
- [Troubleshooting](docs/troubleshooting.md)
- [Roadmap](docs/roadmap.md)
- [Contributing](CONTRIBUTING.md)
- [Security](SECURITY.md)

## Privacy

OutageGuard is offline-first. It does not send telemetry. It stores a VPN
**service name**, never a password, token, or private key. Please keep issues
free of real credentials and personal paths; use `MyVPN`, `Alice`, `~/...`, and
`example.com`.

## Contributing

Contributions are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) and the
[Code of Conduct](CODE_OF_CONDUCT.md). Use conventional commits and keep
Windows/Linux directories as placeholders until those ports start.

## License

[MIT](LICENSE) © 2026 OutageGuard contributors.
