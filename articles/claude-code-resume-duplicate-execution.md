---
title: "Claude Codeで--resumeしたら二重実行になった"
emoji: "🧑‍💻"
type: "tech"
topics: ["claudecode", "ai"]
published: false
---

- Claude Codeで--resumeしたら二重実行になった。
- pgrep -ax claudeをresumeまで実行しプロセスID特定
- kill -9 PIDで強制終了。15番だと終わってくれない。
  - https://github.com/anthropics/claude-code/issues/24688
- その後、resume => continue
- resumeの弱点みたい。公式にもIssueが上がってる。
  - https://github.com/anthropics/claude-code/issues/69364
- 裏取りメモ（2026-12-11確認）
  - #69364はopen。--continue / --resumeが ~/.claude/sessions/<PID>.json のライブセッション登録を確認せず、同じセッションIDを再利用して同じjsonlに追記するのが原因とされている
  - 回避策として --fork-session（セッションIDを再利用しない）が挙がっている
  - #24688はフリーズ時にSIGINTが効かず kill -9 でしか終了できない件で、closed（not_planned）。二重実行そのものではなく、強制終了の裏付け
- 後日談
  - 重複コミット・重複のファイル生成が起きて、Claude Codeがまずいと思って作業を止めた
  - でもgoalが満たされてないので、止まったまま「◯ Goal not yet met… continuing」を繰り返した
  - 「PID 17304 のセッションはまだ動いています。このセッション (PID 100528) では作業しないので、この画面で /exit を打つか、kill 17304 を実行してからこちらに『続けて』と送ってください。」が何度も出た
- Windowsアップデートでセッションが切れたこともあった
- スリープ無効化設定も書いておく
  - 以下で実施
    - `powercfg /requestsoverride process Claude.exe execution`
  - 以下で確認
    - `powercfg /requests`
