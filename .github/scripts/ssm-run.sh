#!/usr/bin/env bash
# Fuehrt einen Befehl auf der Instanz per AWS SSM aus und wartet auf das Ergebnis.
set -euo pipefail
CMD="$1"

ID=$(aws ssm send-command \
  --instance-ids "$INSTANCE_ID" \
  --document-name AWS-RunShellScript \
  --parameters "commands=$CMD" \
  --comment "tictactest deploy" \
  --query Command.CommandId --output text)
echo "SSM-Command: $ID"
sleep 3

if ! aws ssm wait command-executed --command-id "$ID" --instance-id "$INSTANCE_ID"; then
  echo "Befehl auf der Instanz fehlgeschlagen:"
  aws ssm get-command-invocation --command-id "$ID" --instance-id "$INSTANCE_ID" \
    --query '[Status,StandardOutputContent,StandardErrorContent]' --output text || true
  exit 1
fi

aws ssm get-command-invocation --command-id "$ID" --instance-id "$INSTANCE_ID" \
  --query StandardOutputContent --output text
