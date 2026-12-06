#!/usr/bin/env bash
# Start the LifeLog server automatically when you log in to your Mac (a launchd user agent),
# so the installed LifeLog app always has its server running.
#   ./autostart.sh install     start at login, and start it now
#   ./autostart.sh uninstall   stop it and don't start at login any more
#   ./autostart.sh status      is it set up and running?
# LIFELOG_PORT and LIFELOG_DATA are remembered when you install (run install again to change them).
set -euo pipefail

LABEL="com.lifelog.server"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
LOG="$HOME/Library/Logs/LifeLog.log"
DOMAIN="gui/$(id -u)"
APP_DIR="$(cd "$(dirname "$0")" && pwd)"
PORT="${LIFELOG_PORT:-8765}"
URL="http://localhost:$PORT"

[[ "$(uname)" == Darwin ]] || { echo "autostart.sh is for macOS (launchd)." >&2; exit 1; }

xml() { local s=${1//&/&amp;}; s=${s//</&lt;}; s=${s//>/&gt;}; printf '%s' "$s"; }
is_lifelog() { curl -fs --max-time 2 "$URL/api/health" 2>/dev/null | grep -q '"app":"lifelog"'; }
loaded() { launchctl print "$DOMAIN/$LABEL" >/dev/null 2>&1; }

install() {
  local uv
  uv="$(command -v uv)" || { echo "LifeLog's server needs uv. Install it with:  brew install uv" >&2; exit 1; }
  if ! loaded && is_lifelog; then
    echo "LifeLog is already running at $URL (probably from ./startApp.sh)." >&2
    echo "Stop it with Ctrl+C in its window, then run this again." >&2
    exit 1
  fi
  local data_env=""
  if [[ -n "${LIFELOG_DATA:-}" ]]; then
    local data="$LIFELOG_DATA"
    [[ "$data" == "~"* ]] && data="$HOME${data:1}"
    [[ "$data" != /* ]] && data="$PWD/$data"
    data_env="    <key>LIFELOG_DATA</key><string>$(xml "$data")</string>"
  fi
  mkdir -p "$(dirname "$PLIST")" "$(dirname "$LOG")"
  cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key>
  <array><string>$(xml "$uv")</string><string>run</string><string>app.py</string></array>
  <key>WorkingDirectory</key><string>$(xml "$APP_DIR/server")</string>
  <key>EnvironmentVariables</key>
  <dict>
    <key>LIFELOG_PORT</key><string>$PORT</string>
$data_env
    <key>PATH</key><string>$(xml "$(dirname "$uv")"):/usr/bin:/bin:/usr/sbin:/sbin</string>
  </dict>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><dict><key>SuccessfulExit</key><false/></dict>
  <key>ThrottleInterval</key><integer>10</integer>
  <key>ProcessType</key><string>Background</string>
  <key>StandardOutPath</key><string>$(xml "$LOG")</string>
  <key>StandardErrorPath</key><string>$(xml "$LOG")</string>
</dict>
</plist>
EOF
  plutil -lint -s "$PLIST"
  loaded && launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null || true
  launchctl bootstrap "$DOMAIN" "$PLIST"
  echo -n "Starting LifeLog"
  for _ in $(seq 1 120); do
    if is_lifelog; then
      echo; echo "LifeLog now starts when you log in. It's running at $URL"
      echo "Log: $LOG"
      return
    fi
    echo -n "."; sleep 0.5
  done
  echo; echo "It's set up, but the server didn't answer within a minute. See $LOG" >&2
  exit 1
}

uninstall() {
  loaded && launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null || true
  rm -f "$PLIST"
  echo "LifeLog no longer starts at login, and its background server is stopped."
  echo "You can still start it by hand with ./startApp.sh"
}

status() {
  if [[ -f "$PLIST" ]]; then echo "Starts at login: yes ($PLIST)"; else echo "Starts at login: no"; fi
  if is_lifelog; then echo "Running: yes, at $URL"; else echo "Running: no (nothing answering at $URL)"; fi
  echo "Log: $LOG"
}

case "${1:-}" in
  install) install ;;
  uninstall) uninstall ;;
  status) status ;;
  *) sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
