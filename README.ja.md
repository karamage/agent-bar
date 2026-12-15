<h1 align="center">NekoBar</h1>

<p align="center"><b>Claude Code や Codex CLI が動くと、メニューバーのネコも動く。</b><br>
macOS 14 以降 · Apple silicon / Intel · Swift · MIT</p>

<p align="center">
  <img src="docs/mochi.gif" alt="作業中はタイピング、承認待ちは前足を上げてお知らせ、終わったらお昼寝するネコのもち" width="648">
</p>

<p align="center"><a href="https://github.com/karamage/agent-bar/releases/latest/download/NekoBar.dmg"><b>NekoBar.dmg をダウンロード</b></a> · <a href="https://karamage.github.io/agent-bar/ja/">動きを試す</a> · <a href="#インストール">インストール</a> · <a href="README.md">English</a></p>

ターミナルを3つ開いて、別々の作業を並行中。そのうちの1つがマイグレーションの実行許可を求めると、メニューバーで**ネコの「もち」が前足を上げます**。クリックしてリポジトリやブランチ、コマンドを確認し、セッションを選ぶと作業中のターミナルに戻れます。

| もちの様子 | エージェントの状態 |
| --- | --- |
| 紫のパソコンでタイピング | 1件以上が作業中 |
| 前足を上げて赤い「！」 | 承認待ち。他のエージェントが作業中でも優先して表示 |
| 「Z」を浮かべてお昼寝 | すべてのセッションが次の入力を待っている |
| 「Z」なしでひと休み | セッションなし。クリックすると各ポーズを試せます |

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/hero-dark.png">
  <img src="docs/hero-light.png" alt="NekoBar のセッション一覧。承認待ち1件、作業中2件、待機中1件">
</picture>

## インストール

**[NekoBar.dmg](https://github.com/karamage/agent-bar/releases/latest/download/NekoBar.dmg)**（または[リリース一覧](https://github.com/karamage/agent-bar/releases)）をダウンロードし、開いて **NekoBar** を「アプリケーション」にドラッグ＆ドロップして起動します。

ソースから試すには、Swift 6 と macOS の Command Line Tools を用意して実行します。

```sh
git clone https://github.com/karamage/agent-bar
cd agent-bar
make run
```

インストールする場合は `make install` を使います。旧版から移行する場合は、先に AgentBar を終了してください。設定とフックのパスは引き継がれます。

> [!NOTE]
> リリース版は Developer ID で署名し、Apple の公証（Notarization）を通過しています。ソースからローカルビルドすることもできます。

ターミナルで `claude` または `codex` を起動すると、自動で検出します。Gemini CLI は試験対応です。デスクトップアプリ内の会話は対象外です。

## 使い方

- **一覧を開く**　もちをクリックするか <kbd>⌃⌥A</kbd> を押します。矢印キーか <kbd>j</kbd> <kbd>k</kbd> で移動し、<kbd>↩</kbd> または <kbd>⌘1</kbd>〜<kbd>⌘9</kbd> で切り替えます。
- **作業場所を確認する**　ブランチ、パス、状態の経過時間、セッションの稼働時間を表示します。四角が重なった印はリンクされた Git worktree です。行を右クリックするとパスのコピーや Finder での表示ができます。
- **ターミナルに戻る**　Terminal.app と iTerm2 はオートメーションの許可があれば該当タブまで選択します。Ghostty、Warp、kitty、WezTerm、cmux、VS Code、Cursor、Zed などはアプリを前面に出します。
- **通知を受け取る**　承認待ちになったときや、別のアプリを見ている間に20秒以上かかったターンが終わったときに通知します。
- **動きを止める**　もちを右クリックし「Animate Mochi」をオフにします。macOS の「視差効果を減らす」にも対応しています。
- **なでる**　一覧の上にいる大きなもちをクリックしてみてください。

## 判定方法とプライバシー

NekoBar は外部への通信や利用状況の収集を行いません。プロセス情報、会話ログの末尾、Git の情報、任意のフックから届くイベントを Mac 内で扱います。通常は約3秒ごとに確認し、セッションがなければアニメーション用タイマーを停止します。

承認待ちの推定には誤差があります。Claude Code で「Enable precise mode」を選ぶと、既存の設定をバックアップしてから `~/.claude/settings.json` にフックを追加し、権限リクエストを直接受け取ります。設定メニューから解除できます。

[開発・フックの詳細](README.md) · [コントリビューション](CONTRIBUTING.md) · [MIT](LICENSE) © karamage
