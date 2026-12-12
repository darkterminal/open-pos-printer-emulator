---
title: Troubleshooting
description: Common issues when running or integrating Open POS Printer Emulator and how to fix them.
section: Reference
eyebrow: Operations
---

## No Jobs Appear in UI

Check:

- Stack is running: `make ps` (or `make ps ENGINE=docker`).
- TCP listener port is correct (default `9100`).
- Sender is reaching the emulator host/port (not `127.0.0.1` inside another container).
- Sidecar logs: `make logs`.

Quick test:

```bash
printf "\x1B\x40Hello ESC/POS\n\x1D\x56\x00" | nc 127.0.0.1 9100
```

## Realtime Not Updating

- Confirm `reverb` service is up and port `8081` is exposed.
- Verify `VITE_REVERB_*` and `REVERB_*` env values.
- UI should fall back to polling; refresh `/jobs` and check browser console/network.

## Parse Error / Partial Status

- Open job detail and inspect **Warnings** and **Command Inspector**.
- Check **Raw Data Viewer** (hex/base64).
- Some ESC/POS commands are rendered as placeholders or best-effort.

## Sidecar Listener Status Stale

```bash
kiri compose exec web php artisan sidecar:sync-listeners
# Docker: docker compose exec web php artisan sidecar:sync-listeners
```

## Prune / Retention

Dry run:

```bash
kiri compose exec web php artisan jobs:prune --dry-run
```

Configure `PRINT_JOBS_RETENTION_DAYS` in `apps/web/.env`.

## E2E Fails

- Ensure stack is healthy at `localhost:8080`.
- Ports `8080/8081/9100/3001` free.
- Check [Playwright](https://playwright.dev/) traces in `apps/web/test-results`.

## Image Pull Denied (GHCR)

Symptom: `make release` or the installer (`OPPE_SOURCE=release`) fails with `denied`, `unauthorized`, or `not found` while pulling `ghcr.io/darkterminal/open-pos-printer-emulator-*`.

Cause: a newly published GitHub Container Registry package can default to **private**. Private packages cannot be pulled anonymously.

Fix (pick one):

- Make the package public: GitHub → repository (or user) → **Packages** → select the package → **Package settings** → **Change visibility** → Public. Do this once per package (`open-pos-printer-emulator-web` and `open-pos-printer-emulator-sidecar`).
- Authenticate: `docker login ghcr.io` (or `kiri login ghcr.io`) with a token that can read packages, then retry.
- Skip pulling entirely: `OPPE_SOURCE=build` (installer) or `make up` (build from source).

## Docker/Kiri Networking Confusion

If using [Docker Compose](https://docs.docker.com/compose/) or [Kiri](https://runkiri.com/), remember container networking differs from host networking.

- `127.0.0.1` means "this same container/machine". From inside a container, it does not point to your host unless specially mapped.
- For container-to-host access, use the runtime-appropriate host alias (often `host.docker.internal`) or attach services to the same network and use service names.

## Build Fails Resolving Base Image Metadata

Symptom: the stack fails before compiling anything, with lines like:

```text
ERROR [web internal] load metadata for docker.io/library/php:8.4-cli-alpine
failed to resolve source metadata for docker.io/library/php:8.4-cli-alpine:
  ... dial tcp 172.17.0.1:47391: i/o timeout
```

The image tags used by this project are plain public images, so this is the container engine's BuildKit builder, not the project. Kiri points its builder at a local registry mirror (default `172.17.0.1:47391`). If the builder container cannot reach that address, every metadata lookup times out.

A common cause is running Docker and Kiri side by side when both use `172.17.0.0/16` for their bridge network. The builder container gets an address from Kiri's bridge, but the host route for that address can resolve to Docker's (possibly down) bridge, so replies never return:

```bash
ip route | grep 172.17
# 172.17.0.0/16 dev docker0 ... linkdown
# 172.17.0.0/16 dev kiri0 ...
```

Check which builder is current and whether the mirror answers from a container that uses host networking:

```bash
kiri buildx ls

kiri run --rm --network host --entrypoint sh php:8.4-cli-alpine \
  -c 'wget -T 5 -S -O /dev/null http://172.17.0.1:47391/v2/'
```

If the host-network probe connects (any HTTP status) but builds still time out, use a builder that skips the mirror and runs on the host network. `kiri compose` pins Kiri's own `kiri` builder, so pass the new builder explicitly with `BUILDX_BUILDER`; `--use` alone is not enough:

```bash
kiri buildx create --name local-hostnet --driver docker-container \
  --driver-opt network=host

BUILDX_BUILDER=local-hostnet make up
```

The same works for the installer:

```bash
curl -fsSL https://raw.githubusercontent.com/darkterminal/open-pos-printer-emulator/main/scripts/install.sh \
  | BUILDX_BUILDER=local-hostnet bash
```

A builder created this way does not share cache with the default builder.

To remove the underlying collision instead (requires root), stop Docker if you do not use it, or give its bridge a different subnet in `/etc/docker/daemon.json` and restart the daemon:

```json
{
  "bip": "172.18.0.1/16",
  "default-address-pools": [{ "base": "172.19.0.0/16", "size": 24 }]
}
```

Docker Compose users can also create a host-network builder with `docker buildx create ... --use`, or correct the mirror entry in the engine configuration.
