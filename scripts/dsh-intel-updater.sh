#!/bin/bash
# DeepSeek Harness · Intel 版更新器（在 Intel Mac 上运行）
#
#   ./dsh-intel-updater.sh status            # 看配置与当前版本
#   ./dsh-intel-updater.sh check             # 对比更新源，不安装
#   ./dsh-intel-updater.sh apply             # 有新版就安装（会在写权限不足时报错）
#   ./dsh-intel-updater.sh apply --force     # 应用正在运行时也强制替换（会先退出应用）
#
# 更新源可以是目录（NAS/共享盘/本地）也可以是 http(s)：
#   FEED=https://github.com/keji501618950-a11y/dsh-inter-releases/releases/latest/download   # 本仓库 GitHub Releases（扁平资源）
#
# 配置：~/.config/dsh-intel-updater.conf（KEY=VALUE）或环境变量。
set -uo pipefail

CONF="${DSH_UPDATER_CONF:-$HOME/.config/dsh-intel-updater.conf}"
# shellcheck disable=SC1090
[ -f "$CONF" ] && . "$CONF"

FEED="${FEED:-}"
VARIANT="${VARIANT:-macos12}"
TARGET="${TARGET:-/Applications/DeepSeek Harness.app}"
LOG="${LOG:-$HOME/Library/Logs/dsh-intel-updater.log}"
RESIGN="${RESIGN:-0}"

CMD="${1:-status}"
shift || true
FORCE=0
QUIET=0
RELAUNCH=1
while [ $# -gt 0 ]; do
  case "$1" in
    --force) FORCE=1 ;;
    --quiet) QUIET=1 ;;
    --no-relaunch) RELAUNCH=0 ;;
    --feed) shift; FEED="${1:-}" ;;
    --variant) shift; VARIANT="${1:-}" ;;
    --target) shift; TARGET="${1:-}" ;;
    --feed=*) FEED="${1#--feed=}" ;;
    --variant=*) VARIANT="${1#--variant=}" ;;
    --target=*) TARGET="${1#--target=}" ;;
    *) ;;
  esac
  shift
done

mkdir -p "$(dirname "$LOG")"

log() {
  local line
  line="$(date '+%Y-%m-%d %H:%M:%S')  $*"
  printf '%s\n' "$line" >> "$LOG"
  [ "$QUIET" = 1 ] || printf '%s\n' "$line"
}
die() { log "ERROR: $*"; exit 1; }

plist() { /usr/libexec/PlistBuddy -c "Print :$2" "$1" 2>/dev/null; }

installed_version() { [ -d "$TARGET" ] && plist "$TARGET/Contents/Info.plist" CFBundleShortVersionString; }

ver_gt() { # 1 when $1 > $2
  awk -v a="$1" -v b="$2" 'BEGIN{
    n = split(a, x, /[^0-9]+/); m = split(b, y, /[^0-9]+/);
    k = (n > m) ? n : m;
    for (i = 1; i <= k; i++) {
      xi = (i <= n) ? x[i] + 0 : 0; yi = (i <= m) ? y[i] + 0 : 0;
      if (xi > yi) { print 1; exit }
      if (xi < yi) { print 0; exit }
    }
    print 0
  }'
}

is_url() { case "$1" in http://*|https://*) return 0 ;; *) return 1 ;; esac; }

# GitHub Releases 源：https://github.com/keji501618950-a11y/dsh-inter-releases/releases/latest/download
#（这类 URL 的资源是扁平的：latest-<variant>.json + <zip 原名>）
is_github_release() { case "${FEED:-}" in https://github.com/*/releases/*) return 0 ;; *) return 1 ;; esac; }

fetch() { # <relpath> <outfile>
  local rel="$1" out="$2"
  if is_url "$FEED"; then
    curl -fsSL --max-time 900 -o "$out" "${FEED%/}/$rel" || return 1
  else
    [ -f "$FEED/$rel" ] || return 1
    cp -f "$FEED/$rel" "$out" || return 1
  fi
}

read_manifest() { # <outfile>
  if is_github_release; then
    fetch "latest-$VARIANT.json" "$1"
  else
    fetch "$VARIANT/latest.json" "$1"
  fi
}

# TARGET 里可能有括号/空格（如 "DeepSeek Harness inter (M芯片).app"），给 pgrep 用要转义
TARGET_RE=$(perl -e 'print quotemeta(shift)' "$TARGET" 2>/dev/null || printf '%s' "$TARGET")

app_running() {
  pgrep -f "$TARGET_RE/Contents/MacOS/DeepSeek Harness" >/dev/null 2>&1
}

write_conf_hint() {
  cat <<EOF
配置示例（写到 $CONF）：
  FEED=https://github.com/keji501618950-a11y/dsh-inter-releases/releases/latest/download
  VARIANT=inter-x64-macos13       # macOS 12 改 inter-x64-macos12
  TARGET=$HOME/Applications/DeepSeek Harness inter (Intel).app
EOF
}

show_status() {
  local cur=""
  cur=$(installed_version || true)
  echo "更新源   : ${FEED:-（未配置）}"
  echo "变体     : $VARIANT"
  echo "目标应用 : $TARGET"
  [ -d "$TARGET" ] && echo "已安装版本: ${cur:-未知}" || echo "已安装版本: （目标不存在）"
  echo "日志     : $LOG"
  [ -n "$FEED" ] || write_conf_hint
}

case "$CMD" in
  status) show_status; exit 0 ;;
  check) ;;
  apply) ;;
  *) echo "用法: $0 {status|check|apply} [--feed <dir|url>] [--variant macos12|macos13] [--target <app>] [--force] [--quiet] [--no-relaunch]"; exit 2 ;;
esac

[ -n "$FEED" ] || { echo "没有配置 FEED（更新源）" >&2; write_conf_hint; exit 2; }
CUR=$(installed_version || true)
[ -n "$CUR" ] || die "目标应用不存在或读不到版本：$TARGET"

TMP=$(mktemp -d "${TMPDIR:-/tmp}/dsh-update.XXXXXX") || die "mktemp 失败"
trap 'rm -rf "$TMP"' EXIT

MANIFEST="$TMP/latest.json"
if ! read_manifest "$MANIFEST"; then
  if is_github_release; then log "拉取更新源失败：$FEED/latest-$VARIANT.json"; else log "拉取更新源失败：$FEED/$VARIANT/latest.json"; fi
  exit 1
fi

NEW_VER=$(plutil -extract appVersion raw -o - "$MANIFEST" 2>/dev/null || true)
FILE=$(plutil -extract file raw -o - "$MANIFEST" 2>/dev/null || true)
SHA=$(plutil -extract sha256 raw -o - "$MANIFEST" 2>/dev/null || true)
SIZE=$(plutil -extract size raw -o - "$MANIFEST" 2>/dev/null || echo 0)
MINOS=$(plutil -extract minMacOS raw -o - "$MANIFEST" 2>/dev/null || true)
[ -n "${NEW_VER:-}" ] && [ -n "${FILE:-}" ] || die "更新源清单解析失败"

log "本地 $CUR / 更新源 $NEW_VER（$VARIANT，最低 macOS ${MINOS:-?}）"

if [ "$NEW_VER" = "$CUR" ]; then
  log "已是最新版本"
  exit 0
fi
if [ "$(ver_gt "$NEW_VER" "$CUR")" = "0" ] && [ "$FORCE" = 0 ]; then
  log "更新源版本不比本地新，跳过（--force 可强制）"
  exit 0
fi

if [ "$CMD" = "check" ]; then
  log "发现新版本 $NEW_VER，运行 apply 安装"
  exit 0
fi

# ---- 安装 ---------------------------------------------------------------
if app_running; then
  if [ "$FORCE" = 1 ]; then
    log "应用正在运行，先退出"
    APP_NAME="$(basename "$TARGET" .app)"
    osascript -e "tell application \"$APP_NAME\" to quit" >/dev/null 2>&1 || true
    sleep 3
    pkill -f "$TARGET_RE/Contents/MacOS/DeepSeek Harness" 2>/dev/null || true
    sleep 1
  else
    log "应用正在运行，跳过本次更新（关闭应用后会自动重试）"
    exit 0
  fi
fi

ZIP="$TMP/$FILE"
log "下载 $FILE"
if is_github_release; then DL_REL="$FILE"; else DL_REL="$VARIANT/$FILE"; fi
if ! fetch "$DL_REL" "$ZIP"; then
  die "下载失败：$FEED/$DL_REL"
fi

ACTUAL=$(shasum -a 256 "$ZIP" | awk '{print $1}')
[ "$ACTUAL" = "$SHA" ] || die "校验和不匹配（期望 $SHA，实际 $ACTUAL）"

log "解压"
unzip -q "$ZIP" -d "$TMP/unpacked" || die "解压失败"
# ditto 打的 zip 带 AppleDouble 的 ._* 文件，unzip 会把它们当普通文件解出来 -> 破坏 ad-hoc 签名
find "$TMP/unpacked" -name '._*' -type f -delete 2>/dev/null || true
find "$TMP/unpacked" -name '.DS_Store' -type f -delete 2>/dev/null || true
NEW_APP="$TMP/unpacked/DeepSeek Harness.app"
if [ ! -d "$NEW_APP" ]; then
  # inter 改名版 zip 里的 app 名字不一样（含 "inter"），取解压出来的那个 .app
  for cand in "$TMP/unpacked"/*.app; do
    [ -d "$cand" ] && NEW_APP="$cand" && break
  done
fi
[ -d "$NEW_APP" ] || die "压缩包里没有 .app"

if [ "$RESIGN" = 1 ]; then
  log "重新 ad-hoc 签名"
  codesign --force --deep --sign - "$NEW_APP" >/dev/null 2>&1 || log "重签失败（继续）"
fi
xattr -dr com.apple.quarantine "$NEW_APP" 2>/dev/null || true

PARENT=$(dirname "$TARGET")
[ -w "$PARENT" ] || die "没有 $PARENT 的写权限；请用有权限的账号运行，或把应用装在可写目录"

BACKUP="$PARENT/.DeepSeek Harness.backup-$(date +%s).app"
log "替换：$TARGET"
mv "$TARGET" "$BACKUP" || die "无法移走旧版本"
if ! mv "$NEW_APP" "$TARGET"; then
  mv "$BACKUP" "$TARGET" 2>/dev/null || true
  die "替换失败，已回滚"
fi
log "已更新到 $NEW_VER（旧版本备份：$BACKUP）"

if [ "$RELAUNCH" = 1 ]; then
  sleep 1
  open "$TARGET" >/dev/null 2>&1 && log "已重新启动"
fi

osascript -e "display notification \"DeepSeek Harness 已更新到 $NEW_VER\" with title \"DeepSeek Harness 更新完成\"" >/dev/null 2>&1 || true
exit 0
