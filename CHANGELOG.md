# Changelog

All notable changes to **Lionia Mobile (Android)** will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html) (`MAJOR.MINOR.PATCH`).

## [1.0.0] - 2026-12-28

### Added
- Initial Android (Flutter) project structure with Material 3 Black/Gold/Blue theme.
- E2E encryption (`PBKDF2-HMAC-SHA256` + `AES-256-GCM` `enc2$` with AAD) 100% compatible with Lionia Desktop.
- Supabase Auth + encrypted task sync (`pullTasks`).
- HTTPS + SHA-256 online update checker (`updates/prod/version.json`).
