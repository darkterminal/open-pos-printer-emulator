# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project aims to follow [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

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
