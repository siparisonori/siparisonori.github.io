#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT"

usage() {
  cat <<'EOF'
Uso: scripts/build.sh [opzioni]

Opzioni:
  --base-url <url>           URL base del sito (passato a hugo --baseURL)
  --minify                   Minifica l'output HTML/XML/JSON
  --clock <data/ora>         Data simulata per la build (es. 2030-06-15T12:00:00+02:00)
  --content-dir <dir>        Directory dei contenuti alternativa
  --destination <dir>        Directory di output (default: public)
  --allow-version-mismatch   Permette una versione di Hugo diversa da .hugo-version
  -h, --help                 Mostra questo aiuto
EOF
}

BASE_URL=""
MINIFY=0
CLOCK=""
CONTENT_DIR=""
DESTINATION="public"
ALLOW_VERSION_MISMATCH=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --base-url)
      BASE_URL="${2:?manca il valore per --base-url}"
      shift 2
      ;;
    --base-url=*)
      BASE_URL="${1#*=}"
      shift
      ;;
    --minify)
      MINIFY=1
      shift
      ;;
    --clock)
      CLOCK="${2:?manca il valore per --clock}"
      shift 2
      ;;
    --clock=*)
      CLOCK="${1#*=}"
      shift
      ;;
    --content-dir)
      CONTENT_DIR="${2:?manca il valore per --content-dir}"
      shift 2
      ;;
    --content-dir=*)
      CONTENT_DIR="${1#*=}"
      shift
      ;;
    --destination)
      DESTINATION="${2:?manca il valore per --destination}"
      shift 2
      ;;
    --destination=*)
      DESTINATION="${1#*=}"
      shift
      ;;
    --allow-version-mismatch)
      ALLOW_VERSION_MISMATCH=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Errore: opzione sconosciuta: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

if ! command -v hugo >/dev/null 2>&1; then
  echo "Errore: comando 'hugo' non trovato. Installa Hugo nella versione indicata in .hugo-version." >&2
  exit 1
fi

EXPECTED_VERSION="$(tr -d '[:space:]' < .hugo-version)"
HUGO_VERSION_OUTPUT="$(hugo version)"
ACTUAL_VERSION="$(printf '%s\n' "$HUGO_VERSION_OUTPUT" | sed -E 's/^hugo v?([0-9]+\.[0-9]+\.[0-9]+).*/\1/')"

if [[ "$ACTUAL_VERSION" != "$EXPECTED_VERSION" ]]; then
  if [[ "$ALLOW_VERSION_MISMATCH" -eq 1 ]]; then
    echo "Avviso: versione di Hugo $ACTUAL_VERSION diversa da quella attesa $EXPECTED_VERSION (override consentito)." >&2
  else
    echo "Errore: versione di Hugo $ACTUAL_VERSION diversa da quella attesa $EXPECTED_VERSION (vedi .hugo-version). Usa --allow-version-mismatch per forzare." >&2
    exit 1
  fi
fi

if [[ ! -f themes/blowfish/theme.toml ]]; then
  echo "Errore: submodule del tema Blowfish mancante in themes/blowfish. Esegui: git submodule update --init --recursive" >&2
  exit 1
fi

HUGO_ARGS=(build --gc --destination "$DESTINATION")
if [[ -n "$BASE_URL" ]]; then
  HUGO_ARGS+=(--baseURL "$BASE_URL")
fi
if [[ "$MINIFY" -eq 1 ]]; then
  HUGO_ARGS+=(--minify)
fi
if [[ -n "$CLOCK" ]]; then
  HUGO_ARGS+=(--clock "$CLOCK")
fi
if [[ -n "$CONTENT_DIR" ]]; then
  HUGO_ARGS+=(--contentDir "$CONTENT_DIR")
fi

if [[ -z "$BASE_URL" ]]; then
  # Build locale "portabile": URL relativi e senza attributi SRI, così
  # public/index.html si apre correttamente anche con file:// nel browser.
  # La build di pubblicazione passa sempre --base-url e mantiene URL assoluti e SRI.
  HUGO_RELATIVEURLS=true hugo "${HUGO_ARGS[@]}"
  find "$DESTINATION" -type f -name '*.html' \
    -exec perl -pi -e 's/\s+integrity=(["\x27])[^"\x27]*\1//g' {} +
else
  hugo "${HUGO_ARGS[@]}"
fi
