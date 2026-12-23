# Config schema

OutageGuard uses one JSON document so macOS, and later Windows and Linux, can
share the same settings. The example file is
[`config.example.json`](../config.example.json).

On macOS the live file is:

`~/Library/Application Support/OutageGuard/config.json`

Validate a file with:

```bash
cd apps/macos
swift run OutageGuard --validate-config ../../config.example.json
```

## Top level

| Field | Type | Notes |
| --- | --- | --- |
| `schemaVersion` | integer | Current version is `1` |
| `schedule` | object | Outage window and power times |
| `vpn` | object | VPN-first startup gate |
| `startupApps` | array | Apps launched after the VPN connects |
| `aiPrompt` | object | Template and marker-sync targets |
| `general` | object | Language and inter-app delay |

## `schedule`

| Field | Type | Default | Notes |
| --- | --- | --- | --- |
| `enabled` | bool | `true` | Apply repeating shutdown/wake |
| `outageStart` | `HH:MM` | `09:00` | Informational; used in AI prompts |
| `outageEnd` | `HH:MM` | `11:00` | Informational; used in AI prompts |
| `desiredShutdown` | `HH:MM` | `08:55` | When the Mac should actually power off |
| `powerOn` | `HH:MM` | `11:15` | `pmset` wake/power-on time |
| `daysOfWeek` | string | `MTWRFSU` | `pmset` letters: Mon Tue Wed Thu Fri Sat Sun |
| `macosWarningLeadMinutes` | int | `10` | Subtracted from `desiredShutdown` on macOS |
| `preStopMinutes` | int | `15` | AI prompt lead before the warning |

Times are local wall-clock times in the machine timezone.

## `vpn`

| Field | Type | Default | Notes |
| --- | --- | --- | --- |
| `enabled` | bool | `true` | Run the VPN gate |
| `serviceName` | string | `MyVPN` | Name shown by `scutil --nc list` |
| `fallbackAppPath` | string | empty | Optional `.app` opened in the background |
| `networkWaitTimeoutSeconds` | int | `60` | Wait for a default route |
| `vpnWaitTimeoutSeconds` | int | `90` | Wait for `Connected` |
| `settleDelaySeconds` | int | `3` | Pause after `Connected` |
| `retryIntervalSeconds` | int | `5` | Retry interval for start/status |
| `fallbackLaunchAfterSeconds` | int | `8` | When to open the fallback app |
| `timeoutBehavior` | string | `openAppsAnyway` | `openAppsAnyway` or `keepWaiting` |

`openAppsAnyway` is fail-open: gated apps still launch if the VPN times out, so
remote-access tools are less likely to be stranded. `keepWaiting` is fail-closed:
apps stay closed.

Never put passwords, tokens, or server addresses in this file.

## `startupApps[]`

| Field | Type | Notes |
| --- | --- | --- |
| `id` | string | Stable identifier |
| `name` | string | Display name |
| `bundlePath` | string | Path to the `.app` |
| `enabled` | bool | Include in the gate |
| `launchHidden` | bool | Launch with `open -g -a` |

## `aiPrompt`

| Field | Type | Notes |
| --- | --- | --- |
| `template` | string | Supports `{{VARIABLE}}` placeholders |
| `syncTargets` | string array | Markdown files to update, e.g. `~/.claude/CLAUDE.md` |

See [ai-pause-resume.md](ai-pause-resume.md).

## `general`

| Field | Type | Default | Notes |
| --- | --- | --- | --- |
| `language` | string | `system` | `system`, `en`, or `fa` |
| `interAppLaunchDelaySeconds` | int | `2` | Delay between gated app launches |

## Portability

Windows and Linux ports should read the same schema. Platform-specific fields
can be added later under namespaced objects without breaking `schemaVersion` 1
readers that ignore unknown keys. macOS-only behavior such as the 10-minute
warning lead stays in `macosWarningLeadMinutes`.
