# Contributing to AgentBar

Thanks for helping! A few principles keep AgentBar what it is:

1. **Light by default.** Every refresh runs every few seconds, all day. Measure with
   `AgentBar --bench` before and after your change. Avoid subprocesses, `FileManager` in hot paths
   (prefer `stat`), and perpetual animations.
2. **Never get in the agent's way.** `agentbar-hook` must print nothing and exit 0 in every case.
3. **Pure core, tested.** Detection and state inference live in `AgentBarCore` (Foundation only) as
   pure functions. Add a test in `Tests/AgentBarCoreTests` for every new signal or agent.
4. **Native look.** System fonts, vibrancy, SF Symbols. Check both light and dark (`make snapshot`).

## Adding an agent

1. Teach `AgentClassifier.classify` to recognise its process.
2. If it writes a transcript, add a parser that returns a `TranscriptActivity` and a locator in
   `SessionMonitor.locateTranscript`.
3. Add a monogram and tint in `AgentKind` / `Theme`.

## Workflow

```sh
make test       # unit tests
make run        # build the .app and launch it
```

Please keep PRs focused, and include a screenshot for UI changes.
