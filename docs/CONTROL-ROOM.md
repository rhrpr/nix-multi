# AI Control Room

One screen holds every coding agent: Claude Code, Codex, Gemini, Hermes and
plain shells, tiled in panes and grouped by project. It arranges your desktop
apps around it, and it comes back after a reboot without you doing anything.
Dictation into any pane is handled separately by typewhispr, not by this
module.

```
┌──────────────────────── AeroSpace workspace 1AI (main display) ────────────────────────┐
│ Ghostty "Control Room" window → Herdr                                                   │
│ ┌ sidebar ────────┐ ┌ nix ─────────────────────────┬──────────────────────────────────┐ │
│ │ hq              │ │ nix-claude   ● working       │ nix-codex    ○ idle              │ │
│ │ nix        ●    │ │                              │                                  │ │
│ │ terrashift ▲    │ ├──────────────────────────────┼──────────────────────────────────┤ │
│ │ meridian   ✔    │ │ nix-gemini   ✔ done          │ nix-shell                        │ │
│ │ agents…         │ │                              │                                  │ │
│ └─────────────────┘ └──────────────────────────────┴──────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────────────────────────────────┘
  alt-2 Code · alt-5 Chrome · alt-8 Mail …  apps go to their own workspaces automatically
  alt-shift-a reopen window · alt-shift-u control-room up --revive
```

## Existing tools, and why this setup is built on Herdr

Multiplexers built for AI agents already exist. This setup does not replace
them: it uses the one this repo already standardised on and adds the parts
none of them cover (desktop apps, login bring-up, Nix).

| Tool | Kind | Agents | Survives reboot | Notes |
|---|---|---|---|---|
| **Herdr** (in use) | TUI multiplexer, Rust | ~25 kinds incl. Claude, Codex, Gemini, Hermes, agy | Layout plus native agent resume | Agent state detection, CLI and socket API, worktrees, remote machines |
| Agent Deck (installed) | TUI fleet manager | Claude, Codex, Gemini… | Session DB | Cost dashboard, conductors; never give it the same session as Herdr |
| Claude Squad | tmux TUI | Claude, Codex, Gemini, Aider | tmux sessions | Worktree per task |
| dmux / workmux / ittybitty | tmux scripts | mostly Claude | tmux | Lightweight worktree + pane spawners |
| amux | tmux + web dashboard | Claude, Codex, Gemini, OpenCode | Watchdog restarts | Self-hosted web UI |
| NTM | tmux orchestrator | Claude, Codex, Gemini | tmux | Broadcast prompts to many panes |
| cmux, Superset/Paradev, Nimbalyst (ex-Crystal), Conductor, T3 Code, Vibe Kanban | Desktop GUI apps | various | app-dependent | Good for diff review; they own the terminals, so they don't sit inside Nix/Herdr |

The rule from `AI-AGENT-WORKFLOW.md` still applies: **each live session has
exactly one terminal owner, and that owner is Herdr.**

## What each layer does

| Layer | Tool | Responsibility | Defined in |
|---|---|---|---|
| Terminal runtime | Herdr | Panes, agent status, native resume after restart, notifications | `home/macos/herdr.nix` |
| Glue | `control-room` | Declarative projects → Herdr panes, revive, HQ dashboard, desks | `home/macos/control-room/` |
| Window manager | AeroSpace | Workspaces; app → workspace rules generated from the same app table | `home/macos/aerospace.nix`, `home/aerospace/aerospace.toml` |
| Dictation | typewhispr | Push-to-talk speech-to-text into the focused window | `modules/shared/homebrew-nix-apps.nix` |
| Login bring-up | launchd agent | Runs `control-room boot` | `home/macos/control-room/default.nix` |
| System | nix-darwin | Casks, "reopen windows" defaults | `modules/darwin/control-room.nix` |

## First run

```bash
darwin-rebuild switch --flake ~/.config/nix-multi#Ryans-MacBook-Pro

herdr-agent-setup          # native resume hooks for claude/codex/copilot/hermes/agy
control-room doctor        # every check should say [ok]
control-room up            # builds the hq + project workspaces
control-room attach-window # opens the Ghostty "Control Room" window (or alt-shift-a)
```

macOS will ask for these permissions once. Nix cannot grant them.

- **Accessibility:** AeroSpace (and typewhispr, separately).
- **Automation:** allow control-room to control "System Events" if asked (used for quitting apps).

Sign each agent CLI in once (`claude`, `codex`, `gemini`). The control room
never touches credentials.

## Projects and panes

Edit `home/macos/control-room/config.nix`:

```nix
programs.controlRoom.projects.myapp = {
  path = "~/projects/myapp";
  aliases = [ "my app" ];          # spoken names
  # panes default to: claude | codex / gemini | shell (an even grid)
  panes = [
    { name = "claude"; kind = "claude"; }
    { name = "codex";  kind = "codex"; args = [ "--model" "gpt-5-codex" ]; }
    { name = "server"; command = "npm run dev"; }
    { name = "shell"; }
  ];
};
```

Rebuild, then run `control-room up`. Up is idempotent: it only creates
workspaces that are missing. Each pane is labelled `<project>-<pane>` (for
example `nix-claude`), and that label persists across restarts.

## Reboot behaviour

1. At login, launchd runs `control-room boot`.
2. Boot opens AeroSpace. It then opens the Ghostty "Control
   Room" window (`--window-save-state=never`, title-pinned to `1AI`). That
   window runs `herdr`.
3. Attaching starts the Herdr server. Herdr restores every workspace, tab,
   pane, directory and label. It resumes Claude, Codex, Copilot, Hermes and
   Antigravity from their recorded session ids.
4. Gemini has no official Herdr integration. The `cr-gemini` wrapper reports
   its own resume command (`cr-gemini --resume` → `gemini --resume latest`),
   so Herdr resumes Gemini too.
5. After `settleSeconds`, `control-room up --revive` checks for panes that
   came back as bare shells. For each one that still has its shell in the
   foreground, it relaunches the pane's agent with continue flags
   (`claude --continue`, `codex resume --last`, …). It also re-runs commands
   such as dev servers.
6. macOS reopens your other apps because "Reopen windows when logging back in"
   is turned on. AeroSpace rules put each app in its workspace, and a
   notification gives the fleet summary.

Running processes (builds, tests) cannot survive a reboot. Herdr detach
keeps them alive for everything short of that. Put tests and builds under an
agent, or write `.ai/HANDOFF.md`.

## Command routing

`focus`, `desk` and `parse` share a small deterministic text grammar (go to
X, desk X, open X, quit X…). It is typed, not spoken — dictate a command into
a shell with typewhispr and it still gets picked up as regular text.

Run `control-room parse "go to nix"` to see how a phrase would be routed
without side effects. Misheard or awkward names are fixed by adding
`aliases` to the relevant project/app/space/desk.

## Keys

| Keys | Action |
|---|---|
| alt-a / alt-1 | Control room workspace |
| alt-shift-a | Reopen the control-room window if closed |
| alt-shift-u | `control-room up --revive` |
| Ctrl-b then w / v / - / z / q | Herdr: workspaces, split right, split down, zoom, detach |

## CLI

```text
control-room up [--revive]    status [--speak|--json]    dash
control-room focus <target>   desk <name|reset>          boot | attach-window
control-room parse "<text>"   doctor
```

Aliases: `cr`, `crs` (status), `cru` (up).
Logs are in `~/.local/state/control-room/`: `control-room.log` and the
`boot.*.log` files.

## Troubleshooting

- **Nothing happens at login:** check `launchctl print gui/$(id -u)/org.nix-community.home.control-room`
  and `~/.local/state/control-room/boot.err.log`. To rerun boot by hand, use
  `control-room boot`.
- **An agent came back as a shell:** run `herdr integration status`. Reinstall
  outdated hooks (`herdr-agent-setup`), then press alt-shift-u.
- **Dictation isn't working:** that's typewhispr, not control-room — check its
  Microphone/Accessibility permissions separately.
- **Windows land in the wrong place:** run `aerospace list-apps` to get the
  bundle id, then add or fix the entry in `programs.controlRoom.apps`.
- **Rectangle and AeroSpace both installed:** use AeroSpace for tiling. Leave
  Rectangle's shortcuts unused or remove the cask.
- **A home-manager switch reruns boot:** this is expected. Boot is idempotent,
  so it only opens what is missing.
