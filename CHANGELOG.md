# Changelog

All notable changes to OutageGuard are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project aims to follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added

- macOS v1 menu bar app (`apps/macos`) for scheduled power outages.
- Shared JSON config schema intended for future Windows and Linux ports.
- Power schedule planner with the macOS `pmset` 10-minute warning offset.
- VPN-first startup gate using `scutil --nc` (no paid On Demand feature required).
- Gated startup apps manager with Login Items duplicate warnings.
- AI pause/resume prompt templates and marker-delimited file sync.
- System readiness checks, LaunchAgent install, and local startup logs.
- English and Persian localization.
- Documentation, CI, and honest Windows/Linux roadmap placeholders.

## [0.1.0] - 2026-12-23

### Added

- Initial public macOS v1 sources and documentation.
