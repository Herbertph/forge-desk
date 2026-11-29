#!/usr/bin/env bash
# QA helper: run the Vitest suite inside the Linux container described in
# docs/test-environment.md, without trusting the Windows host (POSIX-permission
# tests cannot pass there).
#
# Usage:
#   bash scripts/qa-container-test.sh              # one full suite run
#   bash scripts/qa-container-test.sh --runs 3     # three runs (flake hunt)
#
# Options:
#   --runs N      number of full suite runs (default 1)
#   --workers N   Vitest maxWorkers (default 2; "auto" uses Vitest's default)
#   --log-dir D   where per-run logs are written (default: OS temp dir)
#   -h, --help    show this help
#
# Environment overrides:
#   FD_TEST_CONTAINER  container name (default fd-test)
#   FD_TEST_IMAGE      image used when the container must be created (default node:22-alpine)
#   FD_TEST_LOG_DIR    same as --log-dir
#   FD_TEST_WORKERS    same as --workers
#
# On this Windows/Docker Desktop host Vitest's default worker count (one per
# CPU) makes the release-heavy tests miss their 5 s budgets: three default runs
# on 2026-11-28 produced 26, 31 and 12 timeout failures, while --maxWorkers=2
# passed 2940/2940 in 87 s. Keep the default at 2 unless you are on CI.
#
# The script only creates/uses its own container. It never stops containers it
# did not start and never touches the demo app on port 8081.

set -uo pipefail

CONTAINER="${FD_TEST_CONTAINER:-fd-test}"
IMAGE="${FD_TEST_IMAGE:-node:22-alpine}"
RUNS=1
WORKERS="${FD_TEST_WORKERS:-2}"
LOG_DIR="${FD_TEST_LOG_DIR:-}"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

usage() {
  sed -n '2,28p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --runs)
      RUNS="${2:-}"
      shift 2
      ;;
    --workers)
      WORKERS="${2:-}"
      shift 2
      ;;
    --log-dir)
      LOG_DIR="${2:-}"
      shift 2
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

case "$RUNS" in
  '' | *[!0-9]* | 0)
    echo "--runs expects a positive whole number, got '$RUNS'" >&2
    exit 2
    ;;
esac

if [ "$WORKERS" != "auto" ]; then
  case "$WORKERS" in
    '' | *[!0-9]* | 0)
      echo "--workers expects a positive whole number or 'auto', got '$WORKERS'" >&2
      exit 2
      ;;
  esac
fi

# Git Bash on Windows rewrites POSIX-looking arguments to docker commands
# (container:/tmp/...), which breaks docker cp/exec paths.
if [ "${OS:-}" = "Windows_NT" ]; then
  export MSYS_NO_PATHCONV=1
fi

if ! command -v docker >/dev/null 2>&1; then
  echo "docker is not installed or not on PATH" >&2
  exit 1
fi
if ! docker info >/dev/null 2>&1; then
  echo "Docker engine is not reachable. Start Docker Desktop and retry." >&2
  exit 1
fi

if [ -z "$LOG_DIR" ]; then
  LOG_DIR="${TMPDIR:-/tmp}/forge-desk-qa"
fi
mkdir -p "$LOG_DIR"

stamp="$(date +%Y%m%d-%H%M%S)"

# Reuse the team's container when it exists; create it only when it is missing.
if docker inspect "$CONTAINER" >/dev/null 2>&1; then
  docker start "$CONTAINER" >/dev/null || {
    echo "Could not start container $CONTAINER" >&2
    exit 1
  }
else
  echo "Creating container $CONTAINER from $IMAGE"
  docker run -d --init --name "$CONTAINER" "$IMAGE" sleep infinity >/dev/null || {
    echo "Could not create container $CONTAINER from $IMAGE" >&2
    exit 1
  }
fi

# Container requirements from docs/test-environment.md: git/ssh for the
# release-checkout tests, util-linux for flock --no-fork.
echo "Installing container packages (git, openssh-client, util-linux)"
if ! docker exec "$CONTAINER" sh -c \
  'apk add --no-cache git openssh-client util-linux >/dev/null 2>&1'; then
  echo "Could not install packages in $CONTAINER (no network?)" >&2
  exit 1
fi

# Stream the archive into the container: a host-side archive path would trip
# over Windows drive-letter/`docker cp` path conversion, and the stream keeps
# the script identical on Linux and Git Bash.
echo "Packing working tree (excluding node_modules, .git, dist)"
if ! tar -czf - -C "$REPO_ROOT" \
  --exclude=./node_modules \
  --exclude=./.git \
  --exclude=./dist \
  --exclude=./web/dist \
  --exclude=./navigation-browser-evidence \
  --exclude=./preferences-browser-evidence \
  --exclude=./refresh-browser-evidence \
  . | docker exec -i "$CONTAINER" sh -c 'cat > /tmp/qa-src.tgz'; then
  echo "Could not pack the working tree" >&2
  exit 1
fi

failed_runs=0
extra=""
if [ "$WORKERS" != "auto" ]; then
  extra="--maxWorkers=$WORKERS"
  echo "Vitest workers: $WORKERS"
fi
for run in $(seq 1 "$RUNS"); do
  log="$LOG_DIR/suite-run-$run-$stamp.log"
  echo
  echo "=== Suite run $run/$RUNS (log: $log) ==="
  docker exec "$CONTAINER" sh -c "
    rm -rf /workspace && mkdir -p /workspace && cd /workspace \
      && tar xzf /tmp/qa-src.tgz \
      && npm ci --no-audit --no-fund \
      && npm test -- $extra
  " >"$log" 2>&1
  status=$?
  # Vitest colorizes its summary; strip ANSI before parsing.
  sed -E 's/\x1b\[[0-9;]*m//g' "$log" |
    grep -E '^ *(Test Files|Tests|Duration|Start at) ' | tail -4
  if [ "$status" -ne 0 ]; then
    failed_runs=$((failed_runs + 1))
    echo "Run $run failed (exit $status). Failing tests:"
    sed -E 's/\x1b\[[0-9;]*m//g' "$log" | grep -E '^ FAIL ' | sort -u | sed 's/^/  /'
  else
    echo "Run $run passed"
  fi
done

echo
if [ "$failed_runs" -eq 0 ]; then
  echo "All $RUNS run(s) passed. Logs in $LOG_DIR"
else
  echo "$failed_runs of $RUNS run(s) failed. Logs in $LOG_DIR" >&2
  exit 1
fi
