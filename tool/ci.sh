#!/usr/bin/env bash
# Runs every analysis and test of the repository on this computer.
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: tool/ci.sh [DIR] [--no-db]

Checks the working tree, or the checkout in DIR.

  --no-db    skip the database tests, which need Docker
  -h, --help show help
EOF
}

die() { echo "Error: $*" >&2; exit 1; }

db=true
root="$(dirname "${BASH_SOURCE[0]}")/.."
while (($#)); do
  case "$1" in
    --no-db) db=false; shift ;;
    -h | --help) usage; exit 0 ;;
    -*) usage >&2; die "unknown option $1" ;;
    *) root="$1"; shift ;;
  esac
done
cd "$root"
for tool in flutter dart python3; do
  command -v "$tool" >/dev/null || die "$tool is required"
done
if $db; then docker info >/dev/null 2>&1 || die "the database tests need Docker; skip them with --no-db"; fi

logs="$(mktemp -d)"
database=
cleanup() {
  if [[ -n "$database" ]]; then docker rm -f "$database" >/dev/null 2>&1 || true; fi
  rm -rf "$logs"
}
trap cleanup EXIT

names=()
pids=()
start() { # NAME DIR COMMAND...
  local name="$1" dir="$2"
  shift 2
  (cd "$dir" && "$@") > "$logs/$name" 2>&1 &
  names+=("$name")
  pids+=($!)
}

failed=()
finish() {
  local i count
  for i in "${!pids[@]}"; do
    if wait "${pids[$i]}"; then
      # Dart ends with "+passed ~skipped", so that skipped tests stay visible.
      count="$(tr '\r' '\n' < "$logs/${names[$i]}" | grep -oE '\+[0-9]+( ~[0-9]+)?: All tests passed' | tail -n1 || true)"
      echo "  ok      ${names[$i]}${count:+  ${count%%:*}}"
    else
      echo "  FAILED  ${names[$i]}"
      failed+=("${names[$i]}")
    fi
  done
  names=()
  pids=()
}

echo "Using $(flutter --version 2>/dev/null | head -n1)"
flutter pub get > "$logs/pub" 2>&1 || { cat "$logs/pub" >&2; die "flutter pub get failed"; }

echo "Analyzing"
for package in core cli coordinator telegram_bot; do
  start "analyze-$package" "packages/$package" dart analyze --no-fatal-warnings
done
start analyze-app packages/app flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings
finish

echo "Testing"
export TERMS_OF_USAGE_NADDR=naddr1dummy_test_value_for_ci
# A developer's .env overrides the process environment, database included.
export BITBLIK_ENV_FILE=/dev/null
for package in core cli coordinator telegram_bot; do
  start "test-$package" "packages/$package" dart test
done
start test-app-scripts . python3 -B -m unittest discover -s packages/app/tool -p 'test_*.py'
# Builds the test assets. Parallel runs that all build them can leave a broken
# shader behind, which then fails tests at random.
rm -rf packages/app/build/unit_test_assets
start build-app-test-assets packages/app flutter test --no-pub test/src/theme/app_theme_test.dart
if [[ -d tool ]]; then start test-scripts . python3 -B -m unittest discover -s tool -p 'test_*.py'; fi
finish

if $db; then
  database="bitblik-ci-$$"
  docker run -q -d --rm --name "$database" -e POSTGRES_USER=bitblik_test \
    -e POSTGRES_HOST_AUTH_METHOD=trust -e POSTGRES_DB=payment_safety_test \
    -p 127.0.0.1::5432 postgres:15-alpine >/dev/null
  # The server restarts once while it sets itself up; only then does TCP work.
  for _ in {1..60}; do
    docker exec "$database" pg_isready -q -h 127.0.0.1 -U bitblik_test && break
    sleep 1
  done
  docker exec "$database" createdb -U bitblik_test twint_shop_test
  port="$(docker port "$database" 5432/tcp | head -n1)"
  port="${port##*:}"
  test_database() { # NAME DATABASE TEST...
    local name="$1" database_name="$2"
    shift 2
    start "$name" packages/coordinator env DB_HOST=127.0.0.1 DB_PORT="$port" DB="$database_name" \
      DB_USER=bitblik_test DB_PASSWORD=unused BITBLIK_TEST_PG_PORT="$port" \
      PAYMENT_SAFETY_DB_TEST=1 TWINT_QR_DB_TEST=1 \
      SIMPLEX_CHAT_EXEC= SIGNAL_CLI_EXEC= TELEGRAM_BOT_TOKEN= MATRIX_USER= dart test -j 1 "$@"
  }
  (cd packages/coordinator && ls test_integration/*_test.dart test/*_database_test.dart) > "$logs/files"
  mapfile -t tests < <(grep -v twint_shop "$logs/files")
  test_database test-database payment_safety_test "${tests[@]}"
  test_database test-database-twint twint_shop_test test_integration/twint_shop_database_test.dart
fi
for shard in 0 1 2; do
  start "test-app-$shard" packages/app flutter test --no-pub -j 4 --total-shards 3 --shard-index "$shard"
done
finish

for name in "${failed[@]}"; do
  printf '\n===== %s\n' "$name"
  tr '\r' '\n' < "$logs/$name" | grep -v '^[[:space:]]*$' | tail -n 40
done
((${#failed[@]} == 0)) || die "${#failed[@]} failed: ${failed[*]}"
echo "All checks passed"
