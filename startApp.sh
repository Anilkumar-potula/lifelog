#!/usr/bin/env bash
# Start LifeLog: runs the local server (SQLite database + attachments) and opens the app in your browser.
#   ./startApp.sh                    start on http://localhost:8765
#   LIFELOG_PORT=9000 ./startApp.sh  use another port
#   LIFELOG_DATA=~/LifeLogData ./startApp.sh  keep the database somewhere else
#   NO_BROWSER=1 ./startApp.sh       don't open the browser
# Press Ctrl+C to stop the server.
set -euo pipefail

OLDPWD_START="$PWD"
cd "$(dirname "$0")"
PORT="${LIFELOG_PORT:-8765}"
URL="http://localhost:$PORT"

open_browser() {
  [[ -n "${NO_BROWSER:-}" ]] && return
  if command -v open >/dev/null; then open "$URL"
  elif command -v xdg-open >/dev/null; then xdg-open "$URL" >/dev/null 2>&1
  fi
}

is_lifelog() { curl -fs --max-time 2 "$URL/api/health" 2>/dev/null | grep -q '"app":"lifelog"'; }

# Already running? Just open it.
if is_lifelog; then
  echo "LifeLog is already running at $URL"
  open_browser
  exit 0
fi

# Something else on the port?
if lsof -nP -iTCP:"$PORT" -sTCP:LISTEN >/dev/null 2>&1; then
  echo "Port $PORT is in use by another program. Try: LIFELOG_PORT=8766 $0" >&2
  exit 1
fi

if ! command -v uv >/dev/null; then
  echo "LifeLog's server needs uv (it installs Python and the server's packages)." >&2
  echo "Install it with:  brew install uv   or see https://docs.astral.sh/uv/" >&2
  exit 1
fi

# Open the browser once the server answers (the first run takes longer while uv installs packages).
(
  for _ in $(seq 1 120); do
    if is_lifelog; then open_browser; exit 0; fi
    sleep 0.5
  done
  echo "The server didn't start within a minute; see the messages above." >&2
) &

# A relative LIFELOG_DATA means relative to where you ran this script, not the server folder
if [[ -n "${LIFELOG_DATA:-}" && "$LIFELOG_DATA" != /* && "$LIFELOG_DATA" != "~"* ]]; then
  export LIFELOG_DATA="$OLDPWD_START/$LIFELOG_DATA"
fi
cd server
export LIFELOG_PORT="$PORT"
exec uv run app.py
