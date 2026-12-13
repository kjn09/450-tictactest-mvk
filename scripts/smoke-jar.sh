#!/usr/bin/env bash
# Smoke-Test auf der Instanz: Laesst sich das deployte Jar ueberhaupt starten?
# Wird per SSM ausgefuehrt. Meldet einen Fehler, wenn Java das Jar oder die Hauptklasse nicht laden kann.
set -u
JAR=/opt/tictactest/current.jar
if [ ! -e "$JAR" ]; then echo "JAR_DEFEKT: $JAR fehlt"; exit 1; fi
OUT=$(echo "" | timeout 20 java -jar "$JAR" 2>&1 || true)
echo "$OUT" | head -n 15
if echo "$OUT" | grep -qE 'Invalid or corrupt jarfile|Could not find or load main class|no main manifest attribute|UnsupportedClassVersionError|NoClassDefFoundError|ClassNotFoundException'; then
  echo "JAR_DEFEKT: Das Jar laesst sich nicht starten."
  exit 1
fi
echo "Smoke-Test ok: Das Jar startet."
