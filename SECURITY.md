# Security Policy

## Supported versions

| Version | Supported          |
| ------- | ------------------ |
| 0.1.x   | :white_check_mark: |
| < 0.1   | :x:                |

macOS v1 is the only supported platform today. Windows and Linux ports are
planned; see [docs/roadmap.md](docs/roadmap.md).

## What OutageGuard does and does not do

OutageGuard is an offline-first local utility:

- It stores configuration on disk under the current user account.
- It never ships telemetry, analytics, or crash reporting.
- It never stores VPN passwords, tokens, or private keys. VPN control uses the
  macOS service name already configured in System Settings.
- Privileged power-schedule changes go through the standard macOS administrator
  prompt.

Please do **not** paste real VPN credentials, public IPs, hostnames from a
private network, or home directory paths that identify you into issues or pull
requests. Use placeholders such as `MyVPN`, `Alice`, `~/...`, and `example.com`.

## Reporting a vulnerability

Please **do not** open a public GitHub issue for a security problem.

Report vulnerabilities privately through
[GitHub Security Advisories](https://github.com/3dln/outageguard/security/advisories/new)
for this repository.

Include:

- A description of the issue and its impact
- Steps to reproduce with sanitized placeholders
- Affected version or commit
- Any suggested fix, if you have one

We will acknowledge the report, investigate, and coordinate a fix and disclosure
timeline. Please give us a reasonable window before any public discussion.

## Scope examples

In scope:

- Command injection in `pmset`, `scutil`, LaunchAgent, or AppleScript helpers
- Unsafe handling of config files or marker-delimited prompt sync
- Privilege prompts that can be triggered with unvalidated input
- Accidental logging of secrets

Out of scope:

- Physical access to an unlocked Mac
- FileVault / auto-login trade-offs that are documented product decisions
- Third-party VPN clients themselves
