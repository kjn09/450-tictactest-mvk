#!/usr/bin/env bash
# Gate fuer prod: Gibt es ein Abnahmeprotokoll auf main, und ist die Version freigegeben?
# Aufruf: check-approval.sh VERSION MODE
#   MODE = detect (Promotion: Abnahme darf hoechstens MAX_AGE_DAYS Tage alt sein) oder manual (Rollback, kein Altersgrenze)
# Das Protokoll liegt in docs/abnahme/<version>.md und enthaelt die Zeilen
#   Datum: JJJJ-MM-TT
#   Freigabeentscheid: freigegeben | freigegeben mit Auflagen | abgelehnt
set -euo pipefail

VERSION="${1#v}"
MODE="${2:-detect}"
MAX_AGE_DAYS="${MAX_AGE_DAYS:-5}"
FILE="docs/abnahme/$VERSION.md"

if ! CONTENT=$(git show "origin/main:$FILE" 2>/dev/null); then
  echo "::error::Kein Abnahmeprotokoll fuer Version $VERSION auf main ($FILE). Ohne Abnahme gibt es keine Freigabe fuer prod."
  exit 1
fi

DECISION=$(grep -m1 -E '^Freigabeentscheid:' <<<"$CONTENT" | sed 's/^Freigabeentscheid:[[:space:]]*//' | tr '[:upper:]' '[:lower:]' || true)
case "$DECISION" in
  freigegeben*) echo "Abnahmeprotokoll $FILE: '$DECISION'" ;;
  abgelehnt*)
    echo "::error::Version $VERSION wurde bei der Abnahme abgelehnt ($FILE). Sie darf nicht nach prod, auch nicht manuell."
    exit 1 ;;
  *)
    echo "::error::Im Protokoll $FILE fehlt eine gueltige Zeile 'Freigabeentscheid:' (freigegeben, freigegeben mit Auflagen oder abgelehnt)."
    exit 1 ;;
esac

if [ "$MODE" = "detect" ]; then
  DATE=$(grep -m1 -E '^Datum:' <<<"$CONTENT" | sed 's/^Datum:[[:space:]]*//' || true)
  if ! [[ "$DATE" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]; then
    echo "::error::Im Protokoll $FILE fehlt eine Zeile 'Datum: JJJJ-MM-TT'."
    exit 1
  fi
  AGE=$(( ( $(date -u +%s) - $(date -u -d "$DATE" +%s) ) / 86400 ))
  echo "Abnahme vom $DATE ist $AGE Tage alt (erlaubt: $MAX_AGE_DAYS)."
  if [ "$AGE" -gt "$MAX_AGE_DAYS" ]; then
    echo "::error::Die Abnahme ist aelter als $MAX_AGE_DAYS Tage. Abnahme wiederholen."
    exit 1
  fi
fi

if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  {
    echo "### Abnahmeprotokoll Version $VERSION"
    echo
    echo "Entscheid: **$DECISION**"
    echo
    echo "Protokoll: [$FILE](https://github.com/${GITHUB_REPOSITORY:-}/blob/main/$FILE)"
    echo
    echo '```'
    echo "$CONTENT"
    echo '```'
  } >> "$GITHUB_STEP_SUMMARY"
fi
