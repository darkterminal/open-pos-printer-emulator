# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project aims to follow [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.1.4] - 2026-12-15

### Added

- Vite HMR service in the Docker Compose development stack for frontend hot reload.

### Fixed

- Receipt preview now prefers the divider width over profile dot width, so 40-column receipts no longer render too wide on wide-dot printer profiles.

## [0.1.3] - 2026-12-14

### Added

- Published container images for `web` and `sidecar` to GitHub Container Registry (`ghcr.io/darkterminal/open-pos-printer-emulator-*`) via GitHub Actions, with multi-arch builds and a smoke-verified install path.
- `compose.release.yaml` for running the published images without building from source.
- Installer `OPPE_SOURCE=release` (default) to pull published images; falls back to a local build if the image pull is unavailable, and `OPPE_SOURCE=build` keeps the source-build path.

### Changed

- Web and sidecar container images now build frontend assets and compiled runtime artifacts during image build, so release installs do not need `composer install` or `npm run build` on the host.

### Fixed

- Receipt preview estimates paper width from dots and content so 80mm receipts no longer wrap in a narrow fixed layout.
- Web image build no longer installs unused `pdo_sqlite` and uses a valid `docker-php-ext-install` command.
- Sidecar image starts the compiled entry at `dist/src/index.js`.

## [0.1.2] - 2026-12-13

### Fixed

- Installer keeps running when piped into `bash` (`curl | bash`): git and container commands now read from `/dev/null` instead of consuming the remaining script from stdin.
- Installer recreates web and reverb after generating `APP_KEY`, so container processes and `php artisan test` see the key instead of a stale empty value from `env_file`.
- Installer explains the registry mirror workaround when a Kiri BuildKit builder fails to resolve base image metadata.
- Troubleshooting guide covers the Docker/Kiri `172.17.0.0/16` bridge collision, the mirror probe, and the host-network builder workaround.

## [0.1.1] - 2026-12-13

### Fixed

- `compose.yaml` builds the web, reverb, and sidecar images from the local Dockerfiles, so a fresh clone no longer tries to pull non-existent registry tags.
- Installer waits for the web container before running Artisan commands, generates the application key only when it is missing, builds the frontend assets, and syncs listeners once the sidecar reports healthy.
- Added `.dockerignore` for both apps, keeping `.env`, `vendor`, `node_modules`, generated assets, and runtime `storage` out of the build context.

## [0.1.0] - 2026-11-28

Initial public open-source release. Open POS Printer Emulator is intended for local development, QA, and ESC/POS integration testing — not for production deployment.

### Added

- TCP ESC/POS listener and Node.js sidecar parser.
- Laravel ingest API with token auth, idempotent `external_id`, and raw payload preservation.
- Realtime Jobs UI with receipt preview, command inspector, raw viewer, and polling fallback.
- Listener management, printer profiles, fault simulation, and job history filters.
- Docker/Kiri local development stack, CI, E2E smoke tests, and user documentation.
- Open-source community files: Code of Conduct, Security Policy, Support guide, and Changelog.
- Development installer script for quick local setup.

### Changed

- Documentation refreshed for public open-source use and clarified development-only scope.
