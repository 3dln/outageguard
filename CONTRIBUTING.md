# Contributing to OutageGuard

Thank you for helping improve OutageGuard ([برق‌گارد](README.fa.md)).

Canonical repository: [https://github.com/3dln/outageguard](https://github.com/3dln/outageguard)

## Ground rules

- Be kind. Follow the [Code of Conduct](CODE_OF_CONDUCT.md).
- Keep pull requests focused. Prefer small, conventional commits.
- Never commit secrets, real VPN credentials, tokens, private IPs, or personal
  filesystem paths. Use `MyVPN`, `Alice`, `~/...`, and `example.com`.
- macOS v1 lives in `apps/macos`. Windows and Linux directories are roadmap
  placeholders until those ports start; do not add fake implementations.

## Development setup (macOS)

Requirements:

- macOS 13 Ventura or later
- Xcode 15 or later (Swift 5.9+)

```bash
git clone https://github.com/3dln/outageguard.git
cd outageguard/apps/macos
swift test
swift build
```

Run the menu bar app from SwiftPM during development:

```bash
cd apps/macos
swift run OutageGuard
```

Package a local `.app` bundle:

```bash
apps/macos/scripts/package-app.sh
```

## Project layout

| Path | Purpose |
| --- | --- |
| `apps/macos` | Native SwiftUI menu bar app and SwiftPM package |
| `apps/macos/Sources/OutageGuardCore` | Pure, unit-tested logic |
| `apps/macos/Sources/OutageGuardMacOS` | macOS system adapters |
| `apps/macos/Sources/OutageGuardApp` | Menu bar UI, settings, CLI entry |
| `docs/` | Architecture, setup, schema, troubleshooting |
| `config.example.json` | Shared portable config example |

Read [docs/architecture.md](docs/architecture.md) before large changes.

## Commit messages

Use [Conventional Commits](https://www.conventionalcommits.org/):

- `feat(core): add schedule offset calculator`
- `fix(macos): quote VPN service names for scutil`
- `test(core): cover midnight wraparound day-mask rotation`
- `docs: explain FileVault and auto-login trade-off`
- `chore: scaffold repository and MIT license`

## Tests

Core logic must stay free of AppKit and process side effects so it can be unit
tested:

```bash
cd apps/macos
swift test
```

Add or update tests when you change schedule math, parsers, config coding,
prompt rendering, marker sync, or the startup orchestrator.

## Pull requests

1. Fork and create a branch from `main`.
2. Make your change with tests and docs where relevant.
3. Run `swift test` and `swift build` in `apps/macos`.
4. Fill in the pull request template.
5. Link any related issue.

By contributing, you agree that your contributions are licensed under the MIT
License.

## Reporting bugs and requesting features

Use the GitHub issue templates:

- [Bug report](https://github.com/3dln/outageguard/issues/new?template=bug_report.yml)
- [Feature request](https://github.com/3dln/outageguard/issues/new?template=feature_request.yml)

Security issues belong in [SECURITY.md](SECURITY.md), not in public issues.
