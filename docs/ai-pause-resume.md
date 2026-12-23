# AI pause/resume prompts

Scheduled outages interrupt coding agents mid-task. OutageGuard keeps those
tools informed with a rendered prompt and an optional file sync.

## Template variables

| Variable | Meaning |
| --- | --- |
| `{{OUTAGE_START}}` | Outage window start |
| `{{OUTAGE_END}}` | Outage window end |
| `{{SHUTDOWN_WARNING}}` | When the macOS countdown appears (`desiredShutdown` minus the warning lead) |
| `{{SHUTDOWN_AT}}` | Desired actual shutdown time |
| `{{POWER_ON_AT}}` | Scheduled power-on time |
| `{{TIMEZONE}}` | Machine timezone identifier |
| `{{PRE_STOP_MINUTES}}` | How early the agent should stop risky writes |
| `{{VPN_NAME}}` | VPN service name used after boot |

Unknown placeholders are left unchanged so a custom template can be spotted
easily.

## Default prompt

The shipped template asks the agent to:

- Stop risky writes before shutdown (installs, migrations, in-progress commits)
- Write a short WIP checkpoint
- Avoid leaving modal dialogs open
- On resume, check `date` and the checkpoint
- Restart only the dev processes that are needed

Use **Copy AI Prompt** in the menu bar or Settings to put the rendered text on
the clipboard.

## Marker-delimited sync

OutageGuard can insert a managed block into Markdown instruction files:

```markdown
<!-- outageguard:start -->
...rendered prompt...
<!-- outageguard:end -->
```

Default target:

- Claude Code: `~/.claude/CLAUDE.md`

Optional extra targets can be added as a comma-separated list, for example a
project `AGENTS.md` or a Freebuff instructions file.

### Safety rules

- Content outside the markers is never rewritten.
- If the file has no markers, the block is appended.
- If a block already exists, only the inside of the markers is replaced.
- Preview does not write the file.
- Remove deletes the markers and the managed block.
- Unmatched markers, reversed markers, or more than one block cause a refusal.

## Suggested workflow

1. Set the outage schedule so the variables are correct.
2. Copy the prompt into a one-off chat if you do not want file sync.
3. Or preview, then sync, `~/.claude/CLAUDE.md`.
4. After changing times, sync again so agents see the new window.
5. When you stop using OutageGuard, remove the markers.

Do not put secrets in the template. The VPN field is a service name such as
`MyVPN`, not a password.
