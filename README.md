<p align="center">
  <img src="docs/icon.png" width="128" alt="AgentBar icon">
</p>

<h1 align="center">AgentBar</h1>

<p align="center">
  <b>Every coding agent on your Mac, one glance away.</b><br>
  See which Claude Code and Codex sessions are running, idle, or stuck on a permission prompt,<br>
  then jump to the right terminal tab in one click.
</p>

<p align="center">
  <a href="https://github.com/karamage/agent-bar/releases/latest"><img src="https://img.shields.io/github/v/release/karamage/agent-bar?style=flat-square&color=3dd68c" alt="Release"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-111?style=flat-square" alt="macOS 14+">
  <img src="https://img.shields.io/badge/100%25-Swift-F05138?style=flat-square" alt="Swift">
  <img src="https://img.shields.io/badge/app-1.3%20MB-111?style=flat-square" alt="1.3 MB">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-111?style=flat-square" alt="MIT"></a>
</p>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/hero-dark.png">
  <img src="docs/hero-light.png" alt="AgentBar popover listing four agent sessions: one needs approval for a database migration, two are running, one is idle">
</picture>

<p align="center"><a href="https://karamage.github.io/agent-bar/"><b>Website</b></a> · <a href="https://github.com/karamage/agent-bar/releases/latest">Download</a> · <a href="README.ja.md">日本語</a></p>

---

You started three agents in three worktrees. One has been sitting on
`Allow Bash(pnpm db:migrate)?` for ten minutes, and you have no idea which tab it's in.

AgentBar fixes that. The menu bar shows one slim bar per agent:

| Glyph | Meaning |
| --- | --- |
| tall bar | **Running**: thinking, streaming or executing a tool |
| <span>amber, blinking</span> | **Needs you**: blocked on a permission prompt |
| short faded bar | **Idle**: finished its turn, waiting for your next prompt |

Click it (or press <kbd>⌃</kbd><kbd>⌥</kbd><kbd>A</kbd> from anywhere) to see every session with its repo,
branch, **git worktree**, time in the current state and total session time.
Press <kbd>⌘1</kbd>–<kbd>⌘9</kbd> or <kbd>↩</kbd> to jump to that agent's terminal.

## Features

- **Running, idle and needs-approval states** for Claude Code and Codex CLI. Gemini CLI is detected too (experimental).
- **Worktree aware.** Linked worktrees get their own badge, so `atlas` on `main` and `atlas` on `fix/refund-race` don't look the same.
- **Timers.** Time in the current state and total session uptime, updating live.
- **One-click switching.** Brings the hosting app to the front: Ghostty, iTerm2, Terminal, Warp, kitty, WezTerm, cmux, VS Code, Cursor, Zed and others. In Terminal.app and iTerm2 it selects the exact tab.
- **Notifications** when an agent needs approval, or when a turn longer than 20 s finishes while you're looking at something else. Clicking the notification takes you to the session.
- **Zero config.** Install, launch, done. Optional *precise mode* adds Claude Code hooks for exact, instant approval detection.
- **Keyboard first.** <kbd>⌃⌥A</kbd> to open, <kbd>↑</kbd><kbd>↓</kbd>/<kbd>j</kbd><kbd>k</kbd> to move, <kbd>↩</kbd> to switch, <kbd>esc</kbd> to close.

## Built to stay out of the way

AgentBar runs all day, so it has to cost close to nothing.

| | AgentBar |
| --- | --- |
| App bundle | **1.3 MB** on Apple silicon, 2.1 MB universal. No Electron, no web views, no dependencies |
| Memory, idle | **~11 MB** physical footprint |
| CPU, idle | **~0.1 %** (one refresh every 3 s) |
| One full refresh | **~0.3 ms** on an M-series Mac, 570 processes |
| Hook latency | **~15 ms**, Foundation-only helper binary |

How: the whole process table comes from a single `sysctl(KERN_PROC_ALL)` call. Only processes that own
a terminal *and* look like an agent get a closer look via `proc_pidinfo`. Git metadata is read straight
from `.git/HEAD` (no `git` subprocess). Transcript tails are cached on mtime and size. Polling uses
`DispatchSourceTimer` with generous leeway so macOS can coalesce wakeups, and the hook folder is watched
with a kqueue source so hook events show up instantly without faster polling. Animations are tied
to a 1 Hz clock instead of running every frame. Run `AgentBar --bench` to measure on your machine.

## Install

**Download:** grab `AgentBar.zip` from the [latest release](https://github.com/karamage/agent-bar/releases/latest), unzip, move to `/Applications`, open.

> [!NOTE]
> Release builds are not notarized yet, so macOS blocks the first launch. Open **System Settings → Privacy & Security** and click **Open Anyway**, or run `xattr -dr com.apple.quarantine /Applications/AgentBar.app`. Building from source avoids this entirely.

**Build from source** (only Command Line Tools needed, no Xcode):

```sh
git clone https://github.com/karamage/agent-bar && cd agent-bar
make install        # builds build/AgentBar.app and copies it to /Applications
```

On first launch, macOS asks whether AgentBar may send notifications. The first time you switch to a
Terminal.app or iTerm2 tab, it asks for Automation permission. That's what lets AgentBar select the exact tab.

## How it works

AgentBar combines several signals and picks the most reliable one available:

1. **Processes.** Agents are found by executable and argv (`claude`, `codex`, node shims), with their
   working directory, TTY and start time. Wrapper processes are folded into the real agent.
2. **Transcripts.** Claude Code writes `~/.claude/projects/<cwd>/<session>.jsonl` and Codex writes
   `~/.codex/sessions/YYYY/MM/DD/rollout-*.jsonl`. The last entries tell whether the model is mid-turn,
   waiting on a tool, or done.
3. **Process activity.** CPU time since the last refresh, plus whether a tool subprocess started after
   the last transcript write. A pending tool call with no subprocess and no activity means the agent is
   waiting for your approval.
4. **Hooks** (*precise mode*, optional). Claude Code fires `PermissionRequest`, `Notification`, `Stop` and
   friends. AgentBar's tiny `agentbar-hook` binary records them, so approvals are exact and instant.

Hover a row to see whether its state was reported by hooks or inferred. The inference rules are pure
functions covered by unit tests (`make test`).

### Precise mode (Claude Code hooks)

Click **Enable precise mode** in the popover footer. AgentBar then:

- writes a 5-line shim to `~/.agentbar/bin/agentbar-hook`, which always exits 0 so it can never block Claude, and
- adds entries for `SessionStart`, `UserPromptSubmit`, `PermissionRequest`, `Notification`, `Stop` and `SessionEnd`
  to `~/.claude/settings.json`. Your existing hooks are kept, and a backup is saved as `settings.json.agentbar-backup`.

Turn it off from the ⚙︎ menu and AgentBar removes exactly its own entries.

### Codex `notify` (optional)

Codex supports a single `notify` program. If you aren't using it for anything else, add this to
`~/.codex/config.toml` for instant turn-complete updates:

```toml
notify = ["/Users/YOU/.agentbar/bin/agentbar-hook", "codex"]
```

## CLI

```sh
/Applications/AgentBar.app/Contents/MacOS/AgentBar --list    # what AgentBar sees right now
/Applications/AgentBar.app/Contents/MacOS/AgentBar --bench   # refresh cost on this machine
```

## Privacy

AgentBar is fully local. It makes no network requests, collects no analytics, and only reads metadata:
process info, the tail of transcript files to determine state, and `.git/HEAD`. It never uploads anything.

## Development

```sh
make run        # build and launch the app
make test       # 30+ unit tests (Swift Testing)
make snapshot   # re-render docs/hero-*.png from demo data
make icon       # re-render the app icon from code
```

The code is split into `AgentBarCore` (Foundation only: discovery, inference, hooks; fully unit tested),
`AgentBar` (AppKit + SwiftUI menu bar app) and `agentbar-hook` (the hook helper).
See [CONTRIBUTING.md](CONTRIBUTING.md). Support for another agent usually means one case in
`AgentClassifier` plus a transcript parser.

## License

MIT © karamage
