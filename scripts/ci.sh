#!/usr/bin/env bash
# Start ios.yml op de huidige branch, wacht op het resultaat en haal de schermafbeeldingen op.
# Gebruik: bash scripts/ci.sh   (exit 0 = groen, 1 = rood of niet gelukt)
set -euo pipefail

REPO="dirkiee2/darts-ios"
cd "$(dirname "$0")/.."
BRANCH="$(git branch --show-current)"
[ -n "$BRANCH" ] || { echo "Geen branch gevonden (losse HEAD?)." >&2; exit 1; }

# De run bouwt wat op GitHub staat: dat moet precies jouw laatste commit zijn.
LOKAAL="$(git rev-parse HEAD)"
REMOTE="$(gh api "repos/$REPO/branches/$BRANCH" --jq .commit.sha 2>/dev/null || true)"
if [ "$LOKAAL" != "$REMOTE" ]; then
  echo "Eerst pushen: lokaal ${LOKAAL:0:7}, op GitHub ${REMOTE:0:7}. Doe: git push" >&2
  exit 1
fi

# Tijd vlak voor het starten (UTC), met een paar seconden marge voor klokverschil.
START_EPOCH=$(( $(date -u +%s) - 10 ))
gh api -X POST "repos/$REPO/actions/workflows/ios.yml/dispatches" -f ref="$BRANCH" >/dev/null
echo "Run gestart op $BRANCH"

# Zoek de nieuwe run (max. 2 minuten).
RUN_ID=""
for _ in $(seq 1 24); do
  sleep 5
  RUN_ID="$(gh api "repos/$REPO/actions/workflows/ios.yml/runs?branch=$BRANCH&event=workflow_dispatch&per_page=5" \
    --jq "[.workflow_runs[] | select((.created_at | fromdateiso8601) >= $START_EPOCH)] | sort_by(.created_at) | last | .id // empty" || true)"
  [ -n "$RUN_ID" ] && break
done
if [ -z "$RUN_ID" ]; then
  echo "Geen nieuwe run gevonden." >&2
  exit 1
fi
echo "Run $RUN_ID: https://github.com/$REPO/actions/runs/$RUN_ID"
RUN_SHA="$(gh api "repos/$REPO/actions/runs/$RUN_ID" --jq .head_sha || true)"
if [ "$RUN_SHA" != "$LOKAAL" ]; then
  echo "De run bouwt ${RUN_SHA:0:7} in plaats van ${LOKAAL:0:7}." >&2
  exit 1
fi

# Wacht tot de run klaar is (max. 120 minuten).
STATUS=""
for _ in $(seq 1 240); do
  STATUS="$(gh api "repos/$REPO/actions/runs/$RUN_ID" --jq .status || true)"
  [ "$STATUS" = "completed" ] && break
  echo "  status: ${STATUS:-onbekend}"
  sleep 30
done
if [ "$STATUS" != "completed" ]; then
  echo "Run is na 120 minuten nog niet klaar." >&2
  exit 1
fi
CONCLUSIE=""
for _ in 1 2 3 4 5; do
  CONCLUSIE="$(gh api "repos/$REPO/actions/runs/$RUN_ID" --jq .conclusion || true)"
  [ -n "$CONCLUSIE" ] && break
  sleep 5
done

# Per job de conclusie; bij een fout de belangrijkste logregels.
JOBS="$(gh api "repos/$REPO/actions/runs/$RUN_ID/jobs?per_page=50" --jq '.jobs[] | [.id, .conclusion, .name] | @tsv' || true)"
while IFS=$'\t' read -r JOB_ID JOB_CONCL JOB_NAAM; do
  [ -z "$JOB_ID" ] && continue
  echo "Job '$JOB_NAAM': $JOB_CONCL"
  if [ "$JOB_CONCL" != "success" ] && [ "$JOB_CONCL" != "skipped" ]; then
    gh api "repos/$REPO/actions/jobs/$JOB_ID/logs" 2>/dev/null \
      | grep -E 'error:|✘|failed|recorded an issue|FOUT:' | head -80 || true
  fi
done <<< "$JOBS"

# Schermafbeeldingen ophalen.
ART_ID="$(gh api "repos/$REPO/actions/runs/$RUN_ID/artifacts?per_page=50" \
  --jq '[.artifacts[] | select(.name == "Schermafbeeldingen")] | first | .id // empty' || true)"
rm -rf shots
mkdir -p shots
if [ -n "$ART_ID" ]; then
  ZIP="$(mktemp)"
  if ! { gh api "repos/$REPO/actions/artifacts/$ART_ID/zip" > "$ZIP" && unzip -q -o "$ZIP" -d shots; }; then
    echo "Artefact downloaden mislukt."
  fi
  rm -f "$ZIP"
  echo "Schermafbeeldingen in shots/ ($(ls shots | wc -l) bestanden)"
else
  echo "Geen artefact Schermafbeeldingen gevonden."
fi

echo "Uitslag: $CONCLUSIE"
[ "$CONCLUSIE" = "success" ]
