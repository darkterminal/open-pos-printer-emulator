#!/usr/bin/env bash
set -euo pipefail

# Open POS Printer Emulator - development installer
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/darkterminal/open-pos-printer-emulator/main/scripts/install.sh | bash
#
# Environment variables:
#   OPPE_DIR       Install directory (default: ./open-pos-printer-emulator)
#   OPPE_ENGINE    Container engine: kiri or docker (default: auto-detect, prefers kiri)
#   OPPE_BRANCH    Git branch/tag to checkout (default: main)
#   OPPE_REPO      Git repository URL (default: https://github.com/darkterminal/open-pos-printer-emulator.git)
#   OPPE_SOURCE    release pulls published images, build compiles locally (default: release)
#   OPPE_IMAGE_TAG Image tag to pull when OPPE_SOURCE=release (default: same as OPPE_BRANCH)
#   OPPE_WEB_IMAGE / OPPE_SIDECAR_IMAGE  Override the image repositories
#   OPPE_NO_START  Set to 1 to clone/prepare only, skip container startup

REPO_URL="${OPPE_REPO:-https://github.com/darkterminal/open-pos-printer-emulator.git}"
BRANCH="${OPPE_BRANCH:-main}"
INSTALL_DIR="${OPPE_DIR:-open-pos-printer-emulator}"
NO_START="${OPPE_NO_START:-0}"
SOURCE="${OPPE_SOURCE:-release}"

bold() { printf '\033[1m%s\033[0m\n' "$*"; }
info() { printf '\033[36m[oppe]\033[0m %s\n' "$*"; }
warn() { printf '\033[33m[oppe]\033[0m %s\n' "$*"; }
err() { printf '\033[31m[oppe]\033[0m %s\n' "$*" >&2; }
die() { err "$*"; exit 1; }

need_cmd() {
  command -v "$1" >/dev/null 2>&1 || die "Missing required command: $1"
}

detect_engine() {
  if [ -n "${OPPE_ENGINE:-}" ]; then
    case "$OPPE_ENGINE" in
      kiri|docker) echo "$OPPE_ENGINE"; return 0 ;;
      *) die "Invalid OPPE_ENGINE='$OPPE_ENGINE' (expected kiri or docker)" ;;
    esac
  fi
  if command -v kiri >/dev/null 2>&1; then
    echo "kiri"
  elif command -v docker >/dev/null 2>&1; then
    echo "docker"
  else
    die "Neither 'kiri' nor 'docker' was found. Install one of them first."
  fi
}

compose_cmd() {
  local engine="$1"
  if [ "$engine" = "docker" ]; then
    echo "docker compose"
  else
    echo "kiri compose"
  fi
}

bold "Open POS Printer Emulator installer"
info "Development tool only - not recommended for production deployment."

case "$SOURCE" in
  release|build) ;;
  *) die "Invalid OPPE_SOURCE='$SOURCE' (expected release or build)" ;;
esac

need_cmd git
need_cmd curl

ENGINE="$(detect_engine)"
COMPOSE="$(compose_cmd "$ENGINE")"
info "Using container engine: $ENGINE"

if [ -d "$INSTALL_DIR/.git" ]; then
  info "Existing repository found at '$INSTALL_DIR', updating..."
  git -C "$INSTALL_DIR" fetch --depth 1 origin "$BRANCH" </dev/null
  git -C "$INSTALL_DIR" checkout "$BRANCH" </dev/null
  git -C "$INSTALL_DIR" pull --ff-only origin "$BRANCH" </dev/null || warn "Could not fast-forward; leaving current local state."
else
  info "Cloning $REPO_URL ($BRANCH) into '$INSTALL_DIR'..."
  git clone --depth 1 --branch "$BRANCH" "$REPO_URL" "$INSTALL_DIR" </dev/null
fi

cd "$INSTALL_DIR"

[ -f apps/web/.env ] || cp apps/web/.env.example apps/web/.env
[ -f apps/sidecar/.env ] || cp apps/sidecar/.env.example apps/sidecar/.env

if [ "$SOURCE" = "release" ]; then
  IMAGE_TAG="${OPPE_IMAGE_TAG:-$BRANCH}"
  export OPPE_IMAGE_TAG="$IMAGE_TAG"
  [ -f compose.release.yaml ] || die "compose.release.yaml is missing from '$INSTALL_DIR'. Use OPPE_SOURCE=build for source builds."
  COMPOSE="$COMPOSE -f compose.release.yaml"
fi

if [ "$NO_START" = "1" ]; then
  info "OPPE_NO_START=1 set; skipping container startup."
  if [ "$SOURCE" = "release" ]; then
    info "Next steps: cd '$INSTALL_DIR' && OPPE_IMAGE_TAG=$IMAGE_TAG make release      (or: OPPE_IMAGE_TAG=$IMAGE_TAG make release ENGINE=$ENGINE)"
  else
    info "Next steps: cd '$INSTALL_DIR' && make up      (or: make up ENGINE=$ENGINE)"
  fi
  exit 0
fi

if [ "$SOURCE" = "release" ]; then
  info "Pulling published images (tag: $IMAGE_TAG)..."
  # shellcheck disable=SC2086
  if ! $COMPOSE pull </dev/null; then
    warn "Could not pull published images for tag '$IMAGE_TAG' (package may be private or not published yet)."
    warn "Falling back to a local source build. Set OPPE_SOURCE=build to skip the pull attempt, or make the GHCR package public."
    SOURCE="build"
    COMPOSE="$(compose_cmd "$ENGINE")"
  fi
fi

if [ "$SOURCE" = "release" ]; then
  if ! grep -q '^APP_KEY=base64:' apps/web/.env; then
    info "Generating application key..."
    # The release stack has no bind mount, so the key is generated with the
    # image itself and written into the host .env file that compose reads.
    # shellcheck disable=SC2086
    APP_KEY_VALUE="$($COMPOSE run --rm --no-deps web php -r 'echo "base64:".base64_encode(random_bytes(32));' </dev/null | tr -d '\r' | tail -n 1)"
    case "$APP_KEY_VALUE" in
      base64:?*)
        sed -i.bak "s|^APP_KEY=.*|APP_KEY=$APP_KEY_VALUE|" apps/web/.env
        rm -f apps/web/.env.bak
        ;;
      *)
        die "Could not generate an application key. Run '$COMPOSE pull' manually to inspect the error."
        ;;
    esac
  fi

  info "Starting the stack with $ENGINE (no build)..."
  # shellcheck disable=SC2086
  if ! $COMPOSE up -d </dev/null; then
    err "The stack failed to start."
    err "Inspect logs with: make logs ENGINE=$ENGINE"
    exit 1
  fi
else
  info "Building and starting the stack with $ENGINE (first run can take several minutes)..."
  # shellcheck disable=SC2086
  if ! $COMPOSE up -d --build </dev/null; then
    err "The stack failed to build or start."
    if [ "$ENGINE" = "kiri" ]; then
      warn "If the log shows a registry mirror timeout (for example 172.17.0.1:47391), the engine's builder cannot reach its mirror."
      warn "Create a host-network builder: kiri buildx create --name local-hostnet --driver docker-container --driver-opt network=host"
      warn "Then re-run with BUILDX_BUILDER=local-hostnet in the environment."
    fi
    err "Troubleshooting: https://darkterminal.github.io/open-pos-printer-emulator/user-manual/troubleshooting/#build-fails-resolving-base-image-metadata"
    exit 1
  fi
fi

wait_for_web() {
  local ready=0
  for _ in $(seq 1 150); do
    # shellcheck disable=SC2086
    if $COMPOSE exec -T web php artisan --version </dev/null >/dev/null 2>&1; then
      ready=1
      break
    fi
    sleep 2
  done
  [ "$ready" = "1" ]
}

info "Waiting for the web container to become ready..."
wait_for_web || die "The web container did not become ready. Inspect logs with: make logs ENGINE=$ENGINE"

if [ "$SOURCE" = "build" ]; then
  info "Installing PHP dependencies..."
  # shellcheck disable=SC2086
  $COMPOSE exec -T web composer install --no-interaction --prefer-dist --no-progress </dev/null

  KEY_GENERATED=0
  if grep -q '^APP_KEY=base64:' apps/web/.env; then
    info "Application key already present; keeping it."
  else
    info "Generating application key..."
    # shellcheck disable=SC2086
    $COMPOSE exec -T web php artisan key:generate --force --no-interaction </dev/null
    KEY_GENERATED=1
  fi

  if [ "$KEY_GENERATED" = "1" ]; then
    info "Recreating web and reverb so they pick up the application key..."
    # shellcheck disable=SC2086
    $COMPOSE up -d --force-recreate web reverb </dev/null
    wait_for_web || die "The web container did not become ready after applying the application key. Inspect logs with: make logs ENGINE=$ENGINE"
  fi
fi

info "Running migrations and seeders..."
# shellcheck disable=SC2086
$COMPOSE exec -T web php artisan migrate --seed --force --no-interaction </dev/null

if [ "$SOURCE" = "build" ]; then
  info "Building frontend assets..."
  # shellcheck disable=SC2086
  $COMPOSE exec -T web sh -lc 'if [ ! -d node_modules ] || [ -z "$(ls -A node_modules 2>/dev/null)" ]; then npm ci --no-audit --no-fund; fi; npm run build' </dev/null
fi

info "Waiting for the web UI to respond..."
UI_READY=0
for _ in $(seq 1 60); do
  if curl -fsS -o /dev/null "http://localhost:8080/login"; then
    UI_READY=1
    break
  fi
  sleep 2
done
[ "$UI_READY" = "1" ] || warn "The web UI is not responding yet. Check logs with: make logs ENGINE=$ENGINE"

info "Waiting for the sidecar to become healthy..."
SIDECAR_READY=0
for _ in $(seq 1 150); do
  if curl -fsS -o /dev/null "http://localhost:3001/health"; then
    SIDECAR_READY=1
    break
  fi
  sleep 2
done

if [ "$SIDECAR_READY" = "1" ]; then
  info "Syncing listeners with the sidecar..."
  # shellcheck disable=SC2086
  $COMPOSE exec -T web php artisan sidecar:sync-listeners </dev/null >/dev/null || warn "Listener sync failed; the app retries this on startup and on schedule."
else
  warn "The sidecar is not healthy yet; listeners will sync once it is ready."
fi

bold "Installation complete"

if [ "$SOURCE" = "release" ]; then
  info "Installed from published images (tag: $IMAGE_TAG)."
else
  info "Installed from a local source build."
fi

printf '%s\n' \
  '' \
  'Web UI:          http://localhost:8080' \
  'Jobs:            http://localhost:8080/jobs' \
  'Reverb:          ws://localhost:8081' \
  'TCP listener:    localhost:9100' \
  'Sidecar health:  http://localhost:3001/health' \
  '' \
  'Default local login:' \
  '  Email:    admin@example.com' \
  '  Password: password' \
  '' \
  'Quick test:' \
  '  printf "\x1B\x40Hello ESC/POS\n\x1D\x56\x00" | nc 127.0.0.1 9100' \
  '' \
  "Useful commands (from $INSTALL_DIR):" \
  "  make ps ENGINE=$ENGINE" \
  "  make logs ENGINE=$ENGINE" \
  "  make down ENGINE=$ENGINE" \
  "  make release ENGINE=$ENGINE     # pull and restart published images" \
  ''