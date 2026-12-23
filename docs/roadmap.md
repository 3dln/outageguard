# Roadmap

OutageGuard is macOS-first. Later platforms should reuse the shared config
schema and the same startup policy.

## Phase 1 — macOS v1 (now)

- Menu bar app with English and Persian UI
- Power schedule with the `pmset` 10-minute warning offset
- VPN-first startup gate via `scutil --nc`
- Gated startup apps and Login Items warnings
- AI pause/resume prompt copy and marker sync
- Doctor checks, LaunchAgent, local logs
- Unit-tested core and GitHub Actions CI

## Phase 2 — polish and packaging

- Notarized builds and a Homebrew cask
- Richer schedule calendar UI
- Optional login-item helper for the menu bar app itself
- More localization coverage
- Signed release artifacts on GitHub Releases

## Phase 3 — Windows

- Real implementation under `apps/windows` (today this is a placeholder)
- Task Scheduler mapping described in [platform-adapters.md](platform-adapters.md)
- Honest hardware limits for wake-from-off

## Phase 4 — Linux

- Real implementation under `apps/linux` (today this is a placeholder)
- `systemd`, NetworkManager, and `rtcwake` mapping
- Distro packaging notes

## Status

| Platform | Status |
| --- | --- |
| macOS | v1 in progress / available in `apps/macos` |
| Windows | Planned |
| Linux | Planned |

Contributions that start a real port should update this table and replace the
placeholder README with actual build instructions.
