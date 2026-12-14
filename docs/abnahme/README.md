# Abnahmeprotokolle

Pro Release, der nach prod soll, gibt es ein Protokoll `docs/abnahme/<version>.md` **auf main**. Die Pipeline liest es (Skript `scripts/check-approval.sh`):

- Ohne Protokoll gibt es keine Freigabe für prod.
- Die Zeile `Freigabeentscheid:` muss mit `freigegeben` beginnen (`freigegeben` oder `freigegeben mit Auflagen`). Bei `abgelehnt` bricht das Deployment nach prod ab, auch bei einem manuellen Deployment.
- Die Zeile `Datum:` darf bei einer Promotion höchstens 5 Tage alt sein. Bei einem Rollback entfällt diese Grenze.

Die Abnahme-Testsuite (AT-01 bis AT-09) und die Regeln stehen im Testkonzept (`TESTKONZEPT.md`, Abschnitt 16).
