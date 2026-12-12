<p align="center"><img src="docs/icon.png" width="128" alt="AgentBar"></p>

<h1 align="center">AgentBar</h1>

<p align="center">
  <b>Mac で動いているコーディングエージェントを、メニューバーで一目で把握する。</b><br>
  Claude Code や Codex の各セッションが実行中か、待機中か、承認待ちで止まっているかを表示し、<br>
  クリック一つでそのターミナルのタブへ移動できます。
</p>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/hero-dark.png">
  <img src="docs/hero-light.png" alt="AgentBar のポップオーバー">
</picture>

<p align="center"><a href="https://karamage.github.io/agent-bar/ja/"><b>Webサイト</b></a> · <a href="https://github.com/karamage/agent-bar/releases/latest">ダウンロード</a> · <a href="README.md">English</a></p>

---

worktree を3つ切ってエージェントを3つ走らせたら、そのうち1つが `Allow Bash(pnpm db:migrate)?` で10分止まっていた。
しかもどのタブかわからない。AgentBar はこの問題を解決します。

メニューバーにはエージェント1つにつき細いバーが1本表示されます。

| 表示 | 意味 |
| --- | --- |
| 長いバー | **実行中**。考えている、出力している、ツールを実行している |
| 琥珀色で点滅 | **承認待ち**。パーミッションの確認で止まっている |
| 短く薄いバー | **待機中**。ターンを終えて次のプロンプトを待っている |

クリックするか、どこからでも <kbd>⌃⌥A</kbd> を押すと一覧が開きます。各セッションのリポジトリ、ブランチ、
**git worktree**、現在の状態になってからの経過時間、セッション全体の時間が並びます。
<kbd>⌘1</kbd>〜<kbd>⌘9</kbd> か <kbd>↩</kbd> でそのエージェントのターミナルに切り替わります。

## 機能

- Claude Code と Codex CLI の **実行中・待機中・承認待ち** を判定。Gemini CLI も検出します（実験的）
- **worktree 対応**。linked worktree にはバッジが付くので、同じリポジトリの別ブランチを取り違えません
- 状態の経過時間とセッションの稼働時間をリアルタイムに表示
- **ワンクリック切り替え**。Ghostty、iTerm2、Terminal、Warp、kitty、WezTerm、cmux、VS Code、Cursor、Zed などに対応。Terminal.app と iTerm2 では該当タブまで選択します
- **通知**。承認待ちになったとき、20秒以上かかったターンが終わったときに通知。通知をクリックするとそのセッションへ移動します
- **設定不要**。起動するだけで動きます。任意の「Precise mode」を有効にすると Claude Code の hooks を使って承認待ちを正確かつ即座に検出します

## 軽さへのこだわり

| | AgentBar |
| --- | --- |
| アプリサイズ | **1.3 MB**（Apple silicon）、universal で 2.1 MB。Electron も WebView も外部依存もなし |
| メモリ（アイドル時） | **約 11 MB** |
| CPU（アイドル時） | **約 0.1%**（3秒ごとに更新） |
| 1回の更新処理 | **約 0.3 ms**（M シリーズ Mac、570 プロセス） |
| フックの処理時間 | **約 15 ms**（Foundation のみのヘルパーバイナリ） |

プロセス一覧は `sysctl(KERN_PROC_ALL)` の1回の呼び出しで取得し、端末を持っていてエージェントらしいプロセスだけを `proc_pidinfo` で詳しく調べます。
git の情報は `git` コマンドを使わず `.git/HEAD` を直接読みます。トランスクリプトの末尾は mtime とサイズでキャッシュします。
`AgentBar --bench` を実行すると手元の Mac で計測できます。

## インストール

[最新リリース](https://github.com/karamage/agent-bar/releases/latest) から `AgentBar.zip` をダウンロードし、`/Applications` に移動して開いてください。

> [!NOTE]
> リリース版はまだ公証（notarization）していないため、初回起動は macOS にブロックされます。**システム設定 → プライバシーとセキュリティ** で「このまま開く」を押すか、`xattr -dr com.apple.quarantine /Applications/AgentBar.app` を実行してください。ソースからビルドした場合はこの手順は不要です。

ソースからビルドする場合は Command Line Tools だけで足ります（Xcode は不要）。

```sh
git clone https://github.com/karamage/agent-bar && cd agent-bar
make install
```

## プライバシー

AgentBar はすべてローカルで動きます。ネットワーク通信も解析データの収集もしません。
読むのはプロセス情報、状態判定のためのトランスクリプト末尾、`.git/HEAD` だけです。

## ライセンス

MIT © karamage
