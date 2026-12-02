#!/bin/bash

set -euo pipefail

LABEL="com.muskxiang.annotator"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
LOG_DIR="$HOME/Library/Logs/annotator"

mkdir -p "$HOME/Library/LaunchAgents" "$LOG_DIR"

cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key>
	<string>$LABEL</string>
	<key>ProgramArguments</key>
	<array>
		<string>/usr/bin/python3</string>
		<string>-m</string>
		<string>http.server</string>
		<string>8765</string>
		<string>--bind</string>
		<string>127.0.0.1</string>
		<string>--directory</string>
		<string>$REPO_DIR</string>
	</array>
	<key>WorkingDirectory</key>
	<string>$REPO_DIR</string>
	<key>RunAtLoad</key>
	<true/>
	<key>KeepAlive</key>
	<true/>
	<key>ThrottleInterval</key>
	<integer>5</integer>
	<key>StandardOutPath</key>
	<string>$LOG_DIR/service.out.log</string>
	<key>StandardErrorPath</key>
	<string>$LOG_DIR/service.err.log</string>
</dict>
</plist>
EOF

plutil -lint "$PLIST"
launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true

for _ in {1..40}; do
  if ! launchctl print "gui/$(id -u)/$LABEL" >/dev/null 2>&1; then
    break
  fi
  sleep 0.25
done

if ! launchctl bootstrap "gui/$(id -u)" "$PLIST"; then
  sleep 1
  launchctl bootstrap "gui/$(id -u)" "$PLIST"
fi
launchctl kickstart -k "gui/$(id -u)/$LABEL"

for _ in {1..40}; do
  if curl -fsS --max-time 2 http://127.0.0.1:8765/index.html >/dev/null; then
    printf 'Annotator is running at http://127.0.0.1:8765/index.html\n'
    exit 0
  fi
  sleep 0.25
done

printf 'Service started but the health check failed. Logs: %s\n' "$LOG_DIR" >&2
exit 1
