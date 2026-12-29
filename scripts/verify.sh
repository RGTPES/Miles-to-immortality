#!/usr/bin/env bash
set -euo pipefail

CODE_ONLY=false
for arg in "$@"; do
  case "$arg" in
    --code-only)
      CODE_ONLY=true
      ;;
    *)
      echo "Usage: $0 [--code-only]" >&2
      exit 1
      ;;
  esac
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$REPO_ROOT"

echo "==> [1/3] Running flutter analyze..."
flutter analyze

echo "==> [2/3] Scanning lib/ and test/ for forbidden // TODO..."
TODO_MATCHES=""
for dir in lib test; do
  if [ -d "$dir" ]; then
    MATCHES="$(grep -rnEi --include='*.dart' '//[[:space:]]*TODO\b' "$dir" || true)"
    if [ -n "$MATCHES" ]; then
      TODO_MATCHES+="${MATCHES}"$'\n'
    fi
  fi
done

if [ -n "$TODO_MATCHES" ]; then
  echo "Forbidden // TODO comments found:" >&2
  printf '%s' "$TODO_MATCHES" >&2
  exit 1
fi

if [ "$CODE_ONLY" = true ]; then
  echo "==> [3/3] Running flutter test (--code-only mode, skipping test/data_integrity_test.dart)..."
  TEST_FILES=()
  if [ -d test ]; then
    while IFS= read -r file; do
      if [ "$file" != "test/data_integrity_test.dart" ]; then
        TEST_FILES+=("$file")
      fi
    done < <(find test -type f -name '*_test.dart' | sort)
  fi

  if [ ${#TEST_FILES[@]} -eq 0 ]; then
    echo "No test files found to run in --code-only mode." >&2
    exit 1
  fi

  flutter test "${TEST_FILES[@]}"
else
  echo "==> [3/3] Checking 8 JSON data files and running full flutter test..."
  REQUIRED_JSON_FILES=(
    "assets/data/stats_progression.json"
    "assets/data/nodes.json"
    "assets/data/quests.json"
    "assets/data/npcs.json"
    "assets/data/items.json"
    "assets/data/recipes.json"
    "assets/data/enemies.json"
    "assets/data/world_map.json"
  )

  MISSING=0
  for json_file in "${REQUIRED_JSON_FILES[@]}"; do
    if [ ! -f "$json_file" ]; then
      echo "Missing required JSON file: $json_file" >&2
      MISSING=1
    fi
  done

  if [ "$MISSING" -ne 0 ]; then
    exit 1
  fi

  if [ ! -f "test/data_integrity_test.dart" ]; then
    echo "Missing required test/data_integrity_test.dart for full verification." >&2
    exit 1
  fi

  flutter test
fi

echo "Verification passed!"
