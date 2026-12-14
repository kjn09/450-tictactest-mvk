#!/usr/bin/env bash
# Entscheidet, ob Backend und/oder Frontend in einer Umgebung deployt werden muessen.
# Verglichen wird mit der Version, die in DIESER Umgebung laeuft (nicht mit dem vorherigen Release-Tag).
# Aufruf: detect-changes.sh VERSION MODE LAUFENDE_BACKEND_VERSION LAUFENDE_FRONTEND_VERSION
#   MODE = detect (nur Geaendertes deployen) oder manual (immer beides)
# Ausgabe (stdout): zwei Zeilen "backend=true|false" und "frontend=true|false". Begruendungen gehen nach stderr.
set -euo pipefail

VERSION="${1#v}"
MODE="${2:-detect}"
RUN_BACKEND="${3:-}"
RUN_FRONTEND="${4:-}"
TAG="v$VERSION"

if ! git rev-parse -q --verify "refs/tags/$TAG" >/dev/null; then
  echo "::error::Tag $TAG existiert nicht" >&2
  exit 1
fi

BACKEND_RE='^(src/|build\.gradle$|settings\.gradle$|gradle\.properties$|gradlew|gradle/)'
FRONTEND_RE='^frontend/'

decide() {
  local name="$1" running="${2#v}" re="$3"
  if [ "$MODE" != "detect" ]; then
    echo "$name: manuelles Deployment, wird deployt." >&2
    echo true
    return
  fi
  if [ -z "$running" ] || ! git rev-parse -q --verify "refs/tags/v$running" >/dev/null; then
    echo "$name: laufende Version unbekannt ('$running'), wird deployt." >&2
    echo true
    return
  fi
  if [ "$running" = "$VERSION" ]; then
    echo "$name: laeuft bereits Version $VERSION, nichts zu tun." >&2
    echo false
    return
  fi
  echo "$name: vergleiche v$running..$TAG" >&2
  local files
  files=$(git diff --name-only "v$running" "$TAG")
  if grep -qE "$re" <<<"$files"; then
    echo "$name: geaendert, wird deployt." >&2
    echo true
  else
    echo "$name: unveraendert, wird uebersprungen." >&2
    echo false
  fi
}

echo "backend=$(decide Backend "$RUN_BACKEND" "$BACKEND_RE")"
echo "frontend=$(decide Frontend "$RUN_FRONTEND" "$FRONTEND_RE")"
