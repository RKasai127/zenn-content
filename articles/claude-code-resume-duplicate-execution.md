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
