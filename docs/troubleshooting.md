# Troubleshooting

## The Mac shut down 10 minutes later than I expected

`pmset repeat shutdown` shows a countdown, usually 10 minutes, before power-off.
OutageGuard subtracts `macosWarningLeadMinutes` (default 10) from
`desiredShutdown`. If you applied a schedule by hand, check:

```bash
pmset -g sched
```

The repeating shutdown time should be **earlier** than the time you want the
machine to actually power off. Re-apply the schedule from Settings.

## The Mac powered on but stayed at the lock screen

FileVault is probably On. Auto-login cannot run, so the LaunchAgent never
starts. Unlock the disk, or read the FileVault / UPS trade-off in
[macos-setup.md](macos-setup.md).

## VPN did not connect after boot

1. Confirm the service name with `scutil --nc list`. It must match Settings.
2. Confirm the Mac has a default route: `route -n get default`.
3. Some clients need their GUI app open. Set a fallback `.app` path.
4. Increase the VPN wait timeout.
5. Read `~/Library/Logs/OutageGuard/startup.log`.

OutageGuard does not store VPN passwords. If the service needs a password prompt,
connect once from the vendor app or System Settings and save the credentials in
the OS keychain.

## Apps launched before the VPN

Those apps are probably still in **System Settings → General → Login Items**.
Remove them there and keep them only in OutageGuard's Apps tab.

Also turn off **Reopen windows when logging back in** if restored apps race the
gate.

## Startup check did nothing

The boot guard `/tmp/outageguard-startup.done` skips a second run in the same
boot session. Use **Run Startup Check** (which passes `--force`) or:

```bash
OutageGuard --run-startup --force
```

## Administrator prompt cancelled

Applying or cancelling `pmset repeat` needs an admin password. If you cancel the
prompt, the live schedule is unchanged. Doctor will report a mismatch until you
apply again.

## "Reopen windows when logging back in"

macOS can restore apps before OutageGuard finishes the VPN gate. Disable that
checkbox on the login or shutdown dialog if you need a strict VPN-first order.

## Timeout behavior

- **Open apps anyway** (default): if the VPN times out, OutageGuard notifies you
  and still launches gated apps. This is safer when you rely on remote access.
- **Keep waiting / do not launch apps**: fail-closed. Apps stay closed after a
  VPN or network timeout.

## Prompt sync refused to edit a file

The target file has unmatched, reversed, or duplicate
`<!-- outageguard:start -->` / `<!-- outageguard:end -->` markers. Fix the
markers by hand, then preview again.

## Doctor says the LaunchAgent is installed but not loaded

Re-install it from Settings, or inspect:

```bash
launchctl print gui/$(id -u)/io.outageguard.startup
```

## Still stuck

Open a [bug report](https://github.com/3dln/outageguard/issues/new?template=bug_report.yml)
with sanitized `pmset -g sched` and `scutil --nc list` output. Do not paste
credentials or personal paths.
