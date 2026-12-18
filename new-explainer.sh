#!/usr/bin/env bash
# 解説・学びの共有系の記事テンプレートを作成する
# 使い方: ./new-explainer.sh [タイトル] [slug] [publication_name]
#   slug を省略すると zenn-cli がランダムに付与する
#   publication_name を省略すると、front matter にコメントアウトした欄だけを入れる
set -euo pipefail

title="${1:-}"
slug="${2:-}"
publication="${3:-}"

# zenn-cli は実行ディレクトリ配下の articles/ に作成するため、リポジトリ直下へ移動する
cd "$(dirname "$0")"

args=(--machine-readable --emoji "📘" --type tech)
[ -n "$title" ] && args+=(--title "$title")
[ -n "$slug" ] && args+=(--slug "$slug")
[ -n "$publication" ] && args+=(--publication-name "$publication")

# --machine-readable で "articles/<slug>.md" だけが出力される
file="$(npx zenn new:article "${args[@]}")"

if [ ! -f "$file" ]; then
  echo "エラー: 記事の作成に失敗しました: $file" >&2
  exit 1
fi

# publication_name を指定しなかったときは、後から書き込めるようにコメントアウトした欄を入れる
if [ -z "$publication" ]; then
  tmp="$(mktemp)"
  awk '{ print } !done && /^published:/ { print "# publication_name: \"\" # Publication に紐付けるときだけ、先頭の # を外して指定する"; done = 1 }' "$file" >"$tmp"
  mv "$tmp" "$file"
fi

cat >> "$file" <<'EOF'

## 概要

<!-- 背景 -->


## この記事で分かること


## 説明

:::message alert
<!-- よくあるハマりどころ -->
:::

:::details "aaaaa"
<!-- よくあるハマりどころ -->
:::

| 観点 | A | B |
| --- | --- | --- |
|  |  |  |


## まとめ

-
-
-

## 参考文献

EOF

echo "作成しました: $file"
