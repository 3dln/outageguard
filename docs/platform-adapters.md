# Platform adapters

The shared spec is the JSON config plus the startup policy in `OutageGuardCore`.
Each OS maps that spec onto native tools.

macOS v1 is implemented. Windows and Linux rows below are design notes only.

## Shared policy

1. Compute shutdown and wake times from the outage schedule.
2. Install a repeating power action with the OS scheduler.
3. After login, wait for the network.
4. Bring the VPN up **before** other startup apps.
5. Launch gated apps in order.
6. Keep AI tools informed with a rendered pause/resume prompt.

## Mapping

| Concern | Shared config | macOS (implemented) | Windows (planned) | Linux (planned) |
| --- | --- | --- | --- | --- |
| Repeating shutdown | `desiredShutdown`, `daysOfWeek` | `pmset repeat shutdown` after subtracting `macosWarningLeadMinutes` | Task Scheduler shutdown task | `systemd` timer + `shutdown` |
| Repeating power-on | `powerOn` | `pmset repeat wakeorpoweron` | Firmware/RTC wake if the hardware supports it; otherwise document the limitation | `rtcwake` where the firmware supports it |
| VPN list/status | `vpn.serviceName` | `scutil --nc list` / `status` | RAS/VPN cmdlets or vendor CLI | `nmcli connection` |
| VPN start | `vpn.serviceName` | `scutil --nc start` | `rasdial` or vendor CLI | `nmcli connection up` |
| Fallback GUI | `vpn.fallbackAppPath` | `open -g -a` | Start the vendor `.exe` | Desktop entry / vendor binary |
| Login gate | Launch after VPN | LaunchAgent `io.outageguard.startup` | Task Scheduler at logon | `systemd --user` unit |
| Duplicate autostart | gated apps | macOS Login Items | Startup folder / Run keys | `~/.config/autostart` |
| Prompt sync | `aiPrompt.syncTargets` | Marker-delimited Markdown | Same files under the user profile | Same files under `$HOME` |

## macOS details

- Power changes require the administrator prompt.
- `pmset` day letters are `M T W R F S U`.
- VPN control uses the system service name, not a vendor SDK.
- The menu bar app is `LSUIElement` and does not appear in the Dock.

## Windows notes (not implemented)

A future port should:

- Keep `OutageGuardCore` policy if a Swift or shared runtime is practical;
  otherwise reimplement the same tested rules.
- Use Task Scheduler for shutdown and logon.
- Treat wake-from-off as hardware-dependent and say so in the UI.
- Avoid storing VPN secrets; call the OS or vendor CLI.

See [`apps/windows/README.md`](../apps/windows/README.md).

## Linux notes (not implemented)

A future port should:

- Use a user systemd unit for the VPN-first gate.
- Use NetworkManager (`nmcli`) when available.
- Treat `rtcwake` as firmware-dependent.
- Keep the same marker-delimited prompt files.

See [`apps/linux/README.md`](../apps/linux/README.md).
