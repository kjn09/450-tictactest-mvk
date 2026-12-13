#!/bin/bash
# Uebertraegt die OpenTofu-Outputs einer Umgebung als Variablen ins GitHub Environment gleichen Namens.
# Aufruf aus dem Repository-Ordner nach jedem tofu apply:  bash infra/update-github-env.sh staging
# Setzt nur Variablen (keine Secrets). Voraussetzung: gh ist angemeldet.
set -euo pipefail

ENVIRONMENT="${1:?Aufruf: update-github-env.sh staging|prod}"
case "$ENVIRONMENT" in staging|prod) ;; *) echo "Unbekannte Umgebung: $ENVIRONMENT" >&2; exit 1 ;; esac

DIR="$(cd "$(dirname "$0")" && pwd)/envs/$ENVIRONMENT"
out() { tofu -chdir="$DIR" output -raw "$1"; }

# Environment anlegen (idempotent)
gh api --method PUT "repos/{owner}/{repo}/environments/$ENVIRONMENT" > /dev/null

INSTANCE_ID="$(out instance_id)"
VERSION_URL="$(out version_url)"
FRONTEND_URL="$(out frontend_url)"
FRONTEND_URL="${FRONTEND_URL%/}"

gh variable set INSTANCE_ID  --env "$ENVIRONMENT" --body "$INSTANCE_ID"
gh variable set VERSION_URL  --env "$ENVIRONMENT" --body "$VERSION_URL"
gh variable set FRONTEND_URL --env "$ENVIRONMENT" --body "$FRONTEND_URL"

echo "Variablen von $ENVIRONMENT:"
gh variable list --env "$ENVIRONMENT"
