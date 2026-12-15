<h1 align="center">NekoBar</h1>

<p align="center"><b>A menu bar cat for Claude Code and Codex CLI.</b><br>
Native Swift · macOS 14+ · Apple silicon &amp; Intel · MIT</p>

<p align="center">
  <img src="docs/mochi.gif" alt="Mochi types while agents run, raises a paw for permission and naps when they're done." width="648">
</p>

<p align="center">
  <a href="https://github.com/karamage/agent-bar/releases/latest/download/NekoBar.dmg"><b>Download NekoBar.dmg</b></a> ·
  <a href="https://karamage.github.io/agent-bar/">Try the animation</a> ·
  <a href="#install">Install</a> ·
  <a href="README.ja.md">日本語</a>
</p>

You have three terminals open. One agent is waiting for permission to run a migration.
**Mochi raises a paw.** Click the cat to see the command, repository and worktree, then pick the session to go back to its terminal.

| In the menu bar | What's happening |
| --- | --- |
| Typing on a purple laptop | At least one agent is working. |
| Paw up, red **!** | A session needs approval. This takes priority over typing. |
| Sleeping with a **Z** | All sessions are waiting for your next prompt. |
| Resting without a **Z** | No terminal agents detected. Click Mochi to preview the poses. |

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/hero-dark.png">
  <img src="docs/hero-light.png" alt="NekoBar with a Claude Code approval request, two running sessions and an idle session">
</picture>

## Install

Download **[NekoBar.dmg](https://github.com/karamage/agent-bar/releases/latest/download/NekoBar.dmg)** (or choose a build from [Releases](https://github.com/karamage/agent-bar/releases)), open the disk image, drag **NekoBar** to Applications and launch it.

To run this checkout with Swift 6 and the macOS Command Line Tools:

```sh
git clone https://github.com/karamage/agent-bar
cd agent-bar
make run
```

`make install` builds and copies the app to Applications. Quit the old AgentBar first if upgrading. NekoBar keeps the original bundle identifier, preferences and hook paths.

> [!NOTE]
> Release builds are signed with a Developer ID certificate and notarized by Apple. You can also build locally from source.

Start `claude` or `codex` in a terminal. NekoBar watches interactive CLI sessions. Gemini CLI detection is experimental. Desktop app chats are outside its scope.

## Get back to work

- Press <kbd>⌃⌥A</kbd> to open the list. Move with <kbd>↑</kbd> <kbd>↓</kbd> or <kbd>j</kbd> <kbd>k</kbd>. Jump with <kbd>↩</kbd> or <kbd>⌘1</kbd>–<kbd>⌘9</kbd>. Close with <kbd>Esc</kbd>.
- Each row shows the repo, branch, path, time in the current state and session age. Stacked squares mark a linked Git worktree. Right-click a row to copy the path or reveal it in Finder.
- Terminal.app and iTerm2 can select the exact tab with Automation permission. For apps like Ghostty, Warp, kitty, WezTerm, cmux, VS Code, Cursor and Zed, NekoBar brings the host app forward.
- Click an approval or completion notification to switch back. Completion alerts are for turns of at least 20 seconds while you're looking elsewhere.
- Right-click Mochi for notifications, sound, launch at login and **Animate Mochi**. macOS Reduce Motion also stops the animation. Each pose is readable as a still.
- Click the big cat in the panel to give Mochi a pat.

## Local by design

The app has no network requests, accounts, analytics or third-party dependencies. It reads local process information, Git metadata, the tail of transcript files, and optional hook events. It polls every three seconds in the background and more often with the panel open. The animation reuses cached frames and stops when there are no sessions.

NekoBar estimates activity from process CPU time, tool subprocesses and recent Claude Code or Codex transcript entries. Inferred approvals can be wrong. Hover over a row to check the source of the state.

### Claude Code hooks

Choose **Enable precise mode** in the panel for direct permission events. The app maintains a shim at `~/.agentbar/bin/agentbar-hook`. Precise mode adds hooks for `SessionStart`, `UserPromptSubmit`, `PermissionRequest`, `Notification`, `Stop` and `SessionEnd` to `~/.claude/settings.json`. Existing hooks are preserved and a backup is saved as `settings.json.agentbar-backup`. Disable precise mode in Settings to remove NekoBar's entries.

### Codex notifications

If you don't already use Codex's `notify` program, you can add this to `~/.codex/config.toml` for turn-complete events. Replace `YOU` with your home directory name.

```toml
notify = ["/Users/YOU/.agentbar/bin/agentbar-hook", "codex"]
```

## Development

```sh
make test       # Swift Testing
make snapshot   # regenerate site sprites, GIF and screenshots from demo sessions
make icon       # render the cat icon
make dmg        # universal build/NekoBar.dmg
make zip        # universal build/NekoBar.zip
make release    # universal signed + notarized DMG and ZIP

# The executable retains its original name.
/Applications/NekoBar.app/Contents/MacOS/AgentBar --list
/Applications/NekoBar.app/Contents/MacOS/AgentBar --bench
```

See [CONTRIBUTING.md](CONTRIBUTING.md) to add another agent or work on the pixel art.
If Mochi caught a permission prompt you would have missed, a GitHub star helps other developers find NekoBar.

[MIT](LICENSE) © karamage
