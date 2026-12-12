---
title: Getting started
description: Run Open POS Printer Emulator locally and send your first test print.
section: Guide
eyebrow: First run
---

This page helps you get the emulator running on your machine. If you only want to learn how to use the web UI, go directly to the **[User guide](user-guide.md)**.

> **Development only:** Open POS Printer Emulator is for local development, QA, and integration testing. It is not recommended for production deployment.

## Option A: Installer Script (Recommended)

```bash
curl -fsSL https://raw.githubusercontent.com/darkterminal/open-pos-printer-emulator/main/scripts/install.sh | bash
```

By default the script pulls **published container images** from GitHub Container Registry (`OPPE_SOURCE=release`), so no local build is required. It clones the repo, prepares `.env` files, pulls the images, generates the app key, starts the stack, and runs migrations/seeders.

Useful options:

```bash
# Use Docker and a specific release tag
OPPE_ENGINE=docker OPPE_IMAGE_TAG=v0.1.2 \
  curl -fsSL https://raw.githubusercontent.com/darkterminal/open-pos-printer-emulator/main/scripts/install.sh | bash

# Build from source instead of pulling images
OPPE_SOURCE=build \
  curl -fsSL https://raw.githubusercontent.com/darkterminal/open-pos-printer-emulator/main/scripts/install.sh | bash
```

> If pulling images fails with "denied" or "unauthorized", the GitHub package may still be private. Set the package visibility to **Public** in GitHub Packages, or authenticate once (`docker login ghcr.io` / `kiri login ghcr.io`). As a fallback, use `OPPE_SOURCE=build`.

## Option B: Run Published Images (No Build)

## Requirements

- **[Kiri](https://runkiri.com/)** (default) or **[Docker Compose](https://docs.docker.com/compose/)**
- Ports available: `8080` (web), `8081` ([Reverb](https://reverb.laravel.com/)), `9100` (TCP listener), `3001` (sidecar), `5432` ([PostgreSQL](https://www.postgresql.org/))
- `nc` (netcat) for the quick TCP smoke test (optional)

```bash
git clone https://github.com/darkterminal/open-pos-printer-emulator.git
cd open-pos-printer-emulator
cp apps/web/.env.example apps/web/.env
cp apps/sidecar/.env.example apps/sidecar/.env
```

Generate an app key and write it into `apps/web/.env` before starting (the release stack has no source bind mount, so the key must be in the env file):

```bash
# Kiri (pulls the image if needed, then prints a key)
KEY=$(kiri compose -f compose.release.yaml run --rm --no-deps web php -r 'echo "base64:".base64_encode(random_bytes(32));' | tail -n1)
sed -i.bak "s|^APP_KEY=.*|APP_KEY=$KEY|" apps/web/.env && rm -f apps/web/.env.bak
```

Start the stack and run migrations:

```bash
make release               # or: make release ENGINE=docker
kiri compose -f compose.release.yaml exec web php artisan migrate --seed --force
# Docker: docker compose -f compose.release.yaml ...
```

Use `OPPE_IMAGE_TAG=vX.Y.Z make release` to pin a release. For the fully automated path, use the installer (Option A).

## Option C: Build from Source

### 1. Prepare Environment Files

```bash
cp apps/web/.env.example apps/web/.env
cp apps/sidecar/.env.example apps/sidecar/.env
```

### 2. Start the Stack

**Kiri (default):**

```bash
make up
```

**Docker Compose:**

```bash
make up ENGINE=docker
```

Wait until services are up. You can check with:

```bash
make ps
# or: make ps ENGINE=docker
```

### 3. Initialize the Laravel App

Run these commands using the same engine you started with.

**Kiri:**

```bash
kiri compose exec web composer install
kiri compose exec web php artisan key:generate
kiri compose exec web php artisan migrate --seed
```

**Docker Compose:**

```bash
docker compose exec web composer install
docker compose exec web php artisan key:generate
docker compose exec web php artisan migrate --seed
```

## Open the Web UI

Open `http://localhost:8080/login` in your browser.

**Default local credentials:**

- **Email:** `admin@example.com`
- **Password:** `password`

![Login page](../../images/screenshots/guide-login.png)

## Send Your First Test Print

Send a simple ESC/POS payload to the default TCP listener on port `9100`:

```bash
printf "\x1B\x40Hello ESC/POS\n\x1D\x56\x00" | nc 127.0.0.1 9100
```

Then open the **Jobs** page (`http://localhost:8080/jobs`). You should see a new job in the left panel and the receipt in the center preview.

<div class="mermaid">
flowchart LR
    A["Your terminal / POS"] -->|"TCP 9100"| B["Sidecar listener"]
    B --> C["Laravel ingest + parse"]
    C --> D["Jobs UI<br/>Receipt Preview"]
</div>

![Jobs workspace with receipt preview](../../images/screenshots/guide-jobs-workspace.png)

## Where to Go Next

- **[User guide](user-guide.md)** — step-by-step walkthrough of Jobs, Listeners, and Printer Profiles.
- **[Integration with ESC/POS Printer Server](integration-escpos-printer-server.md)** — send real POS-style receipts through EPS into OPPE.
- **[Troubleshooting](troubleshooting.md)** — common issues and fixes.

## Useful Commands

```bash
make up          # Start stack (Kiri default)
make ps          # Check service status
make logs        # Follow logs
make test        # Run tests
make lint        # Run lint/format checks
make down        # Stop stack
```

For Docker Compose, append `ENGINE=docker` to make commands, e.g. `make up ENGINE=docker`.