#!/bin/bash
# Install the Intel updater as a per-user LaunchAgent on the Intel Mac.
#
#   ./install-launchagent.sh --feed https://github.com/keji501618950-a11y/dsh-inter-releases/releases/latest/download --variant inter-x64-macos13 --target "$HOME/Applications/DeepSeek Harness inter (Intel).app"
#   ./install-launchagent.sh --uninstall
#
# Options: --feed <dir|url>  --variant inter-x64-macos12|inter-x64-macos13  --interval <hours>
#          --target <app>    --uninstall                 --test
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
UPDATER="$HERE/dsh-intel-updater.sh"
LABEL="com.deepseek.dsh.intel-updater"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
CONF="$HOME/.config/dsh-intel-updater.conf"

FEED=""
VARIANT="macos12"
INTERVAL=6
TARGET="/Applications/DeepSeek Harness.app"
UNINSTALL=0
TEST=1
DRYRUN=0

log() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
die() { printf '\033[1;31m[x]\033[0m %s\n' "$*" >&2; exit 1; }

while [ $# -gt 0 ]; do
  case "$1" in
    --feed) shift; FEED="${1:?}" ;;
    --variant) shift; VARIANT="${1:?}" ;;
    --interval) shift; INTERVAL="${1:?}" ;;
    --target) shift; TARGET="${1:?}" ;;
    --uninstall) UNINSTALL=1 ;;
    --no-test) TEST=0 ;;
    --dry-run) DRYRUN=1 ;;
    --help|-h) sed -n '2,12p' "$0"; exit 0 ;;
    *) die "unknown argument: $1" ;;
  esac
  shift
done

[ -x "$UPDATER" ] || die "找不到更新器：$UPDATER"

if [ "$UNINSTALL" = 1 ]; then
  launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
  rm -f "$PLIST"
  log "已卸载 LaunchAgent（配置文件保留：$CONF）"
  exit 0
fi

[ -n "$FEED" ] || die "需要 --feed <目录或 http(s) URL>"
case "$FEED" in
  http://*|https://*|/*) : ;;
  *) die "--feed 需要绝对路径或 http(s) URL" ;;
esac

mkdir -p "$HOME/Library/LaunchAgents" "$(dirname "$CONF")" "$HOME/Library/Logs"
cat > "$CONF" <<EOF
# DeepSeek Harness Intel 版更新器配置（由 install-launchagent.sh 生成）
FEED="$FEED"
VARIANT="$VARIANT"
TARGET="$TARGET"
LOG="$HOME/Library/Logs/dsh-intel-updater.log"
RESIGN=0
EOF
chmod 600 "$CONF"
log "写入配置：$CONF"

cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key>
  <array>
    <string>/bin/bash</string>
    <string>$UPDATER</string>
    <string>apply</string>
    <string>--quiet</string>
  </array>
  <key>EnvironmentVariables</key>
  <dict>
    <key>DSH_UPDATER_CONF</key><string>$CONF</string>
  </dict>
  <key>StartInterval</key><integer>$((INTERVAL * 3600))</integer>
  <key>RunAtLoad</key><true/>
  <key>ProcessType</key><string>Background</string>
  <key>StandardOutPath</key><string>$HOME/Library/Logs/dsh-intel-updater.stdout.log</string>
  <key>StandardErrorPath</key><string>$HOME/Library/Logs/dsh-intel-updater.stderr.log</string>
</dict>
</plist>
EOF
plutil -lint "$PLIST" >/dev/null || die "plist 生成失败"
log "写入 LaunchAgent：$PLIST（每 $INTERVAL 小时检查一次）"

if [ "$DRYRUN" = 1 ]; then
  log "--dry-run：已生成配置与 plist，未加载 LaunchAgent"
else
  launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
  launchctl bootstrap "gui/$(id -u)" "$PLIST" || die "launchctl bootstrap 失败"
  log "已加载。查看状态：launchctl print gui/$(id -u)/$LABEL | head -20"
fi

if [ "$TEST" = 1 ]; then
  log "试运行一次 check（不安装）"
  DSH_UPDATER_CONF="$CONF" "$UPDATER" check || true
fi

cat <<EOF

提示：
  - 若目标应用在 /Applications，普通用户没有写权限，自动更新会跳过并记日志。
    想让它全自动，建议把应用装到 ~/Applications/DeepSeek Harness inter (Intel).app 并改 --target。
  - 手动立即更新：  $UPDATER apply
  - 手动检查：      $UPDATER check
  - 日志：          $HOME/Library/Logs/dsh-intel-updater.log
EOF
