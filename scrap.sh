#!/usr/bin/env bash
# リポジトリで管理しているスクラップを Zenn に投稿する
#
# 使い方:
#   ./scrap.sh new <name> <タイトル>   scraps/<name>/ を作り、001.md を用意する
#   ./scrap.sh add <name>              次の番号のコメントファイルを作る
#   ./scrap.sh status [name]           投稿済み・未投稿のファイルを表示する
#   ./scrap.sh push <name> [-y]        未投稿のファイルを番号順に投稿する
#
# ディレクトリ構成:
#   scraps/<name>/scrap.json   タイトル・公開設定と、投稿済みファイルの記録
#   scraps/<name>/001.md       初回コメント（create 時の本文）
#   scraps/<name>/002.md ...   追記コメント
#
# 環境変数 ZENN_API_KEY が必要（direnv で .envrc から読み込む）
set -euo pipefail

cd "$(dirname "$0")"

SCRAPS_DIR="scraps"

die() {
  echo "エラー: $*" >&2
  exit 1
}

usage() {
  sed -n '2,/^set /p' "$0" | grep '^#' | sed 's/^# \{0,1\}//'
  exit 1
}

require_name() {
  local name="${1:-}"
  [ -n "$name" ] || usage
  [[ "$name" =~ ^[a-z0-9_-]+$ ]] || die "name は半角英小文字・数字・ハイフン・アンダースコアで指定してください: $name"
}

meta_path() {
  echo "$SCRAPS_DIR/$1/scrap.json"
}

require_scrap() {
  require_name "$1"
  [ -f "$(meta_path "$1")" ] || die "スクラップがありません: $SCRAPS_DIR/$1（先に ./scrap.sh new を実行してください）"
}

# 番号付きのコメントファイルを番号順に列挙する
comment_files() {
  find "$SCRAPS_DIR/$1" -maxdepth 1 -type f -regex '.*/[0-9][0-9][0-9]\.md' -printf '%f\n' | sort
}

# zenn-cli を実行し、出力から URL の行だけを返す
# （更新通知などが混ざっても URL を取り出せるようにする）
#   終了コード 1: 投稿に失敗した
#   終了コード 2: 投稿は成功したが URL を読み取れなかった
run_zenn() {
  local out url
  out="$(npx zenn "$@")" || return 1
  url="$(grep -E '^https?://' <<<"$out" | tail -n 1)" || true
  if [ -z "$url" ]; then
    echo "$out" >&2
    return 2
  fi
  echo "$url"
}

# run_zenn の失敗を終了コードに応じたメッセージで終了する
die_zenn() {
  local code="$1" f="$2"
  if [ "$code" -eq 2 ]; then
    die "$f は投稿されましたが、URL を読み取れませんでした。Zenn で確認し、scrap.json を手で直してください"
  fi
  die "投稿に失敗しました: $f"
}

file_hash() {
  sha256sum "$1" | cut -d' ' -f1
}

# meta の値を jq で書き換える（書き込み途中で壊れないよう一時ファイル経由）
update_meta() {
  local meta="$1"
  shift
  local tmp
  tmp="$(mktemp)"
  jq "$@" "$meta" >"$tmp"
  mv "$tmp" "$meta"
}

cmd_new() {
  local name="${1:-}" title="${2:-}"
  require_name "$name"
  [ -n "$title" ] || die "タイトルを指定してください: ./scrap.sh new <name> <タイトル>"

  local dir="$SCRAPS_DIR/$name"
  [ -e "$dir" ] && die "すでに存在します: $dir"
  mkdir -p "$dir"

  jq -n --arg title "$title" '{
    title: $title,
    topics: [],
    unlisted: true,
    allow_others_post: false,
    url: null,
    posted: {}
  }' >"$(meta_path "$name")"

  touch "$dir/001.md"

  echo "作成しました: $dir"
  echo "  設定:       $(meta_path "$name")（topics・公開範囲は投稿前にここで変更）"
  echo "  初回コメント: $dir/001.md"
}

cmd_add() {
  local name="${1:-}"
  require_scrap "$name"

  local last next
  last="$(comment_files "$name" | tail -n 1)"
  last="${last%.md}"
  next="$(printf '%03d' $((10#${last:-0} + 1)))"

  local file="$SCRAPS_DIR/$name/$next.md"
  touch "$file"
  echo "$file"
}

# 1つのスクラップの状態を表示する
show_status() {
  local name="$1" meta
  meta="$(meta_path "$name")"

  local title url
  title="$(jq -r '.title' "$meta")"
  url="$(jq -r '.url // "（未作成）"' "$meta")"
  echo "$name: $title"
  echo "  URL: $url"

  local f recorded
  while read -r f; do
    [ -n "$f" ] || continue
    recorded="$(jq -r --arg f "$f" '.posted[$f].sha256 // empty' "$meta")"
    if [ -z "$recorded" ]; then
      echo "  未投稿  $f"
    elif [ "$recorded" != "$(file_hash "$SCRAPS_DIR/$name/$f")" ]; then
      echo "  変更あり $f（投稿後に編集されています。Zenn には反映されません）"
    else
      echo "  投稿済み $f"
    fi
  done < <(comment_files "$name")
}

cmd_status() {
  local name="${1:-}"
  if [ -n "$name" ]; then
    require_scrap "$name"
    show_status "$name"
    return
  fi

  [ -d "$SCRAPS_DIR" ] || die "$SCRAPS_DIR/ がありません"
  local meta
  for meta in "$SCRAPS_DIR"/*/scrap.json; do
    [ -f "$meta" ] || continue
    show_status "$(basename "$(dirname "$meta")")"
    echo
  done
}

cmd_push() {
  local name="${1:-}" yes="${2:-}"
  require_scrap "$name"
  [ -n "${ZENN_API_KEY:-}" ] || die "ZENN_API_KEY が設定されていません（.envrc を確認し、direnv allow を実行してください）"

  local meta dir
  meta="$(meta_path "$name")"
  dir="$SCRAPS_DIR/$name"

  # 未投稿のファイルを集める
  local pending=() f
  while read -r f; do
    [ -n "$f" ] || continue
    if [ "$(jq -r --arg f "$f" '.posted | has($f)' "$meta")" = "false" ]; then
      pending+=("$f")
    fi
  done < <(comment_files "$name")

  if [ ${#pending[@]} -eq 0 ]; then
    echo "未投稿のファイルはありません"
    return
  fi

  for f in "${pending[@]}"; do
    [ -s "$dir/$f" ] || die "空のファイルがあります: $dir/$f"
  done

  local url
  url="$(jq -r '.url // empty' "$meta")"

  echo "スクラップ: $(jq -r '.title' "$meta")"
  if [ -z "$url" ]; then
    echo "  新規作成します（$(jq -r 'if .unlisted then "限定公開" else "公開" end' "$meta")・$(jq -r 'if .allow_others_post then "他者投稿可" else "他者投稿不可" end' "$meta")）"
  else
    echo "  投稿先: $url"
  fi
  echo "  投稿するファイル: ${pending[*]}"

  if [ "$yes" != "-y" ]; then
    read -r -p "投稿しますか? [y/N] " answer
    [ "$answer" = "y" ] || die "中止しました"
  fi

  for f in "${pending[@]}"; do
    local result
    if [ -z "$url" ]; then
      local args=(scrap create --machine-readable --title "$(jq -r '.title' "$meta")" --file "$dir/$f")
      [ "$(jq -r '.unlisted' "$meta")" = "true" ] && args+=(--unlisted)
      [ "$(jq -r '.allow_others_post' "$meta")" = "true" ] || args+=(--disallow-others-post)
      local topics
      topics="$(jq -r '.topics | join(",")' "$meta")"
      [ -n "$topics" ] && args+=(--topics "$topics")

      result="$(run_zenn "${args[@]}")" || die_zenn $? "$f"
      url="$result"
      update_meta "$meta" --arg url "$url" '.url = $url'
    else
      result="$(run_zenn scrap post "$url" --machine-readable --file "$dir/$f")" || die_zenn $? "$f"
    fi

    # 1件ごとに記録し、途中で失敗しても再実行で続きから投稿できるようにする
    update_meta "$meta" --arg f "$f" --arg url "$result" --arg hash "$(file_hash "$dir/$f")" \
      '.posted[$f] = {url: $url, sha256: $hash}'
    echo "投稿しました: $f → $result"
  done

  echo "完了: $url"
}

case "${1:-}" in
  new) shift; cmd_new "$@" ;;
  add) shift; cmd_add "$@" ;;
  status) shift; cmd_status "$@" ;;
  push) shift; cmd_push "$@" ;;
  *) usage ;;
esac
