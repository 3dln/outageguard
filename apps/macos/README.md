# OutageGuard for macOS

Native SwiftUI menu bar app for scheduled power outages.

- Package: SwiftPM, macOS 13+
- UI: `MenuBarExtra`
- Core logic: `OutageGuardCore` (unit tested)
- System adapters: `OutageGuardMacOS`

## Develop

```bash
cd apps/macos
swift test
swift build
swift run OutageGuard
```

CLI:

```bash
swift run OutageGuard --help
swift run OutageGuard --validate-config ../../config.example.json
swift run OutageGuard --run-startup --force
```

## Package

```bash
apps/macos/scripts/package-app.sh
apps/macos/scripts/package-app.sh --dmg
```

The script writes `apps/macos/dist/OutageGuard.app` and ad-hoc signs it.

See the repository [README](../../README.md) and [docs](../../docs/).
