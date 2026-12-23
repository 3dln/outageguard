# Architecture

OutageGuard is split so that schedule math, parsers, config, prompt sync, and
startup policy can be unit tested without touching macOS.

Canonical repository: [https://github.com/3dln/outageguard](https://github.com/3dln/outageguard)

## Layers

```mermaid
flowchart TB
  subgraph ui [apps/macos UI]
    MenuBar[MenuBarExtra popover]
    Settings[Tabbed Settings]
    CLI[CLI --run-startup]
  end

  subgraph adapters [OutageGuardMacOS]
    Pmset[pmset + admin prompt]
    Scutil[scutil --nc]
    Launchd[LaunchAgent]
    Doctor[Doctor checks]
    Logs[Local logs]
  end

  subgraph core [OutageGuardCore]
    Config[Shared JSON config]
    Schedule[Offset calculator]
    Parsers[pmset / scutil parsers]
    Prompt[Template + marker sync]
    Gate[Startup orchestrator]
  end

  MenuBar --> adapters
  Settings --> adapters
  CLI --> adapters
  adapters --> core
  Gate --> Config
```

| Target | Responsibility |
| --- | --- |
| `OutageGuardCore` | Pure logic: config, time math, parsers, shell validation, prompt rendering, marker sync, startup policy |
| `OutageGuardMacOS` | Side effects: `pmset`, `scutil`, `route`, `open`, LaunchAgents, Login Items, FileVault, notifications, logs |
| `OutageGuardApp` | SwiftUI menu bar app, settings, localization, CLI entry |

Windows and Linux ports should reuse the same config schema and, where practical,
the same core policy. Platform adapters stay behind the protocols in
`StartupOrchestrator`.

## Boot and shutdown flow

```mermaid
sequenceDiagram
  participant User
  participant App as OutageGuard
  participant Pmset as pmset
  participant Mac as macOS
  participant Agent as LaunchAgent
  participant VPN as VPN service
  participant Apps as Gated apps

  User->>App: Save outage window and desired shutdown
  App->>App: Subtract warning lead (default 10 minutes)
  App->>Pmset: repeat shutdown / wakeorpoweron
  Pmset->>Mac: Show countdown, then power off
  Mac->>Mac: Power on at scheduled wake time
  Mac->>Agent: RunAtLoad --run-startup
  Agent->>Agent: Wait for default route
  Agent->>VPN: scutil --nc start + retry
  VPN-->>Agent: Connected
  Agent->>Agent: Settle delay
  Agent->>Apps: Launch enabled apps in order
```

## Config and state

- Config: `~/Library/Application Support/OutageGuard/config.json`
- Startup log: `~/Library/Logs/OutageGuard/startup.log`
- LaunchAgent: `~/Library/LaunchAgents/io.outageguard.startup.plist`
- Boot-session guard: `/tmp/outageguard-startup.done`

The boot guard stops a mid-session LaunchAgent reload from launching apps again.
`/tmp` is cleared across reboot, so the next boot runs the gate. `--force`
overrides the guard.

## Safety

- Privileged `pmset` commands are allow-listed before the administrator prompt.
- VPN service names are passed as process arguments, not interpolated into a shell.
- No VPN passwords, tokens, or telemetry are stored or sent.
- Marker sync refuses unmatched or duplicate `outageguard` blocks.

## Related docs

- [macOS setup](macos-setup.md)
- [Config schema](config-schema.md)
- [Platform adapters](platform-adapters.md)
- [AI pause/resume](ai-pause-resume.md)
- [Troubleshooting](troubleshooting.md)
- [Roadmap](roadmap.md)
