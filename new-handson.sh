#!/usr/bin/env bash
# やってみた・作ってみた系の記事テンプレートを作成する
# 使い方: ./new-handson.sh [タイトル] [slug] [publication_name]
#   slug を省略すると zenn-cli がランダムに付与する
#   publication_name を省略すると、front matter にコメントアウトした欄だけを入れる
set -euo pipefail

title="${1:-}"
slug="${2:-}"
publication="${3:-}"

# zenn-cli は実行ディレクトリ配下の articles/ に作成するため、リポジトリ直下へ移動する
cd "$(dirname "$0")"

args=(--machine-readable --emoji "🛠" --type tech)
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

<!-- 何を作った・試したかと、その結果を2〜3文で -->

## 背景

<!-- なぜ取り組んだのか。きっかけや前提となる状況 -->

## 解決しようとする課題

<!-- 既存の方法では何が困るのか。具体的に -->

## 解決手段

<!-- 採用した技術・手法の構成。図があると分かりやすい -->

## 効果

<!-- 課題は解決できたか。数値や before/after で示す -->

## 実施形態

<!-- 実際のサンプルコード。動作確認していない場合はその旨を明記 -->

```ts:src/index.ts

```
EOF

echo "作成しました: $file"
