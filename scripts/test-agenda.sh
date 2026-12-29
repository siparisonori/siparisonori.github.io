#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT"

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/test-agenda.XXXXXX")"
trap 'rm -rf "$TMP_DIR"' EXIT

cp -R content "$TMP_DIR/content"
TEST_DIR="$TMP_DIR/content/spettacoli/spettacolo-test-agenda"
mkdir -p "$TEST_DIR"

cat > "$TEST_DIR/locandina.svg" <<'EOF'
<svg xmlns="http://www.w3.org/2000/svg" width="600" height="850" viewBox="0 0 600 850">
  <rect x="15" y="15" width="570" height="820" fill="#f5f0eb" stroke="#da1617" stroke-width="6" stroke-dasharray="18 12"/>
  <text x="300" y="425" text-anchor="middle" font-family="Arial, sans-serif" font-size="30" fill="#1e1e1e">LOCANDINA TEST</text>
</svg>
EOF

cat > "$TEST_DIR/index.it.md" <<'EOF'
---
title: "Spettacolo Test Agenda"
date: 2026-01-01
poster: "locandina.svg"
performers:
  - role: "Protagonista"
    names:
      - "Interprete Test"
performances:
  - date: "2030-06-15"
    venue: "Teatro Test"
pressArchive:
  - label: "Recensione uno"
    url: "https://example.com/recensione-uno"
  - label: "Recensione due"
    url: "https://example.com/recensione-due"
---

Scheda di prova per il test dell'agenda.
EOF

TITLE="Spettacolo Test Agenda"

build_and_check() {
  local label="$1"
  local clock="$2"
  local expected="$3"
  local dest="$TMP_DIR/public-$label"
  local log="$TMP_DIR/build-$label.log"

  ./scripts/build.sh --content-dir "$TMP_DIR/content" --clock "$clock" --destination "$dest" >"$log" 2>&1

  local html="$dest/spettacoli/index.html"
  if [[ ! -f "$html" ]]; then
    echo "Errore: file $html non generato." >&2
    exit 1
  fi

  if [[ "$expected" == "in-programma" ]]; then
    if ! awk '/id="in-programma"/{flag=1} /id="passati"/{flag=0} flag' "$html" | grep -q "$TITLE"; then
      echo "Errore: con clock $clock lo spettacolo non compare in 'In programma'." >&2
      exit 1
    fi
    if awk '/id="passati"/{flag=1} flag' "$html" | grep -q "$TITLE"; then
      echo "Errore: con clock $clock lo spettacolo compare anche in 'Passati'." >&2
      exit 1
    fi
  else
    if ! awk '/id="passati"/{flag=1} flag' "$html" | grep -q "$TITLE"; then
      echo "Errore: con clock $clock lo spettacolo non compare in 'Passati'." >&2
      exit 1
    fi
    if awk '/id="in-programma"/{flag=1} /id="passati"/{flag=0} flag' "$html" | grep -q "$TITLE"; then
      echo "Errore: con clock $clock lo spettacolo compare anche in 'In programma'." >&2
      exit 1
    fi
  fi
  echo "OK ($label, clock $clock): '$TITLE' in $expected"
}

build_and_check "prima" "2030-06-14T12:00:00+02:00" "in-programma"
build_and_check "giorno" "2030-06-15T12:00:00+02:00" "in-programma"
build_and_check "dopo" "2030-06-16T12:00:00+02:00" "passati"

echo "Test agenda superato."
