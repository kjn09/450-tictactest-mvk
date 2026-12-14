#!/usr/bin/env bash
# Smoke-Test von aussen: Laeuft die Umgebung grundsaetzlich? Liest nur, veraendert nichts.
# Aufruf: smoke-http.sh FRONTEND_URL VERSION_URL ERWARTETE_BACKEND_VERSION ERWARTETE_FRONTEND_VERSION
# Eine leere erwartete Version bedeutet: Es genuegt, dass die Komponente irgendeine Version meldet.
set -uo pipefail

FRONTEND_URL="${1%/}"
VERSION_URL="$2"
EXPECT_BACKEND="${3:-}"
EXPECT_FRONTEND="${4:-}"
CONSOLE_URL="${VERSION_URL%version.txt}"
FAIL=0

get() { curl -fsS --max-time 10 "$1" 2>/dev/null; }

check_version() { # name url erwartet
  local name="$1" url="$2" expect="$3" got=""
  for i in $(seq 1 12); do
    got=$(get "$url" | tr -d '[:space:]' || true)
    if [ -n "$got" ] && { [ -z "$expect" ] || [ "$got" = "$expect" ]; }; then
      echo "OK   $name meldet '$got'"
      return 0
    fi
    sleep 5
  done
  echo "FAIL $name meldet '$got', erwartet '${expect:-irgendeine Version}'"
  FAIL=1
}

if get "$FRONTEND_URL/" | grep -q '<title>TicTacTest'; then
  echo "OK   Frontend ist erreichbar und zeigt TicTacTest"
else
  echo "FAIL Frontend unter $FRONTEND_URL ist nicht erreichbar oder zeigt nicht TicTacTest"
  FAIL=1
fi

if curl -fsS --max-time 10 -o /dev/null "$CONSOLE_URL"; then
  echo "OK   Web-Konsole ist erreichbar"
else
  echo "FAIL Web-Konsole unter $CONSOLE_URL ist nicht erreichbar"
  FAIL=1
fi

check_version "Backend" "$VERSION_URL" "$EXPECT_BACKEND"
check_version "Frontend" "$FRONTEND_URL/frontend-version.txt?t=$(date +%s)" "$EXPECT_FRONTEND"

exit "$FAIL"
