# Changelog

All notable changes to **Lionia Mobile (Android)** will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html) (`MAJOR.MINOR.PATCH`).

## [1.1.8] - 2026-12-28

### Fixed
- **Focus Pomodoro**: minute controls now step by 1 minute (`-1`/`+1` buttons and 1-minute slider) and play a subtle alarm sound (`NotificationService.playFocusAlertSound` + `SystemSound` + haptic) when a cycle completes, controlled by a "Som de alarme sutil" toggle (enabled by default).
- **Store**: replaced overflowing header `Row` with a responsive `Wrap` and compact `+ Nova Recompensa` button so narrow Android screens never clip.
- **Android Notifications**: created explicit high-importance notification channel (`lionia_reminders`), added `VIBRATE` and `RECEIVE_BOOT_COMPLETED` permissions in CI, requested `POST_NOTIFICATIONS` runtime permission on startup (`HomeShell`) and on-demand in `showNow`, added interval selector (`15`/`30`/`60`/`120` min) with in-app timer + `periodicallyShow`, and added SnackBar feedback in Settings.

## [1.1.7] - 2026-12-28

### Added
- Added `nextResetAt` (`next_reset_at`) field parity on `StoreItem` for timed store reset synchronization.
- Updated `_mergeCloudBundle` to propagate newer `lastCompletedAt`, `streakCount`, `deadlineAt`, `scheduledDate`, and `latePenaltyPending` from cloud tasks into matching local tasks.

## [1.1.6] - 2026-12-28

### Fixed
- Synchronized `points_balance` inside `settings` (`main`) across push and pull, using the synced `points_balance` directly when present instead of overwriting it with ledger recomputation.

## [1.1.5] - 2026-12-28

### Changed
- Configured persistent PKCS12 release APK signing in `.github/workflows/android-release.yml` using GitHub Secrets (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASS`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASS`) for seamless in-app Android updates.

## [1.1.4] - 2026-12-28

### Fixed
- Excluded completed and expired tasks from `LioniaState.activeTasks` (and Tasks Active tab + Dashboard active KPI), matching Lionia Desktop behavior.
- Updated `isTaskExpiredCurrentPeriod` for recurring vs non-recurring tasks and remapped `taskId` for synced `completions` and `expirations` in `_mergeCloudBundle`.

## [1.1.3] - 2026-12-28

### Added
- Automatic background update check on startup in `HomeShell` with prominent update banner.
- In-app APK download with streaming progress, SHA-256 verification (`UpdaterService.downloadAndVerifyApk`), and Android installer launch (`UpdaterService.installApk` via `open_filex`).
- Automated `version.json` generation with real APK `sha256` in GitHub Releases CI workflow and `REQUEST_INSTALL_PACKAGES` permission.

## [1.1.2] - 2026-12-28

### Added
- Automatic cloud sync on app startup (`LioniaState.init`) when "Remember my login" is active, restoring session + derived E2E cipher without storing plaintext passwords.
- `WidgetsBindingObserver` lifecycle sync in `LioniaMobileApp`: throttled pull+push on `resumed` (15s cooldown) and immediate background push on `paused` / `detached`.

## [1.1.1] - 2026-12-28

### Changed
- Unified Login & Create Account with Lionia Desktop (`Usuário` + `Senha` + `Nome de exibição`, deterministic `lionia.<sha256_24>@lionia.app` cloud mapping, single password for Auth and E2E encryption).
- Updated Settings to display `@username` and prompt for account password on sync if session cipher is not in memory.

## [1.1.0] - 2026-12-28

### Added
- Full Login & Create Account flow with Supabase Auth, Remember Me, and automatic cloud E2E fetch on login.
- Bidirectional E2E encrypted cloud sync (`task`, `subtask`, `store_item`, `focus_session`, `settings`, `completion`, `expiration`, `purchase`).
- Full Tasks feature parity: Active/Completed/Expired/Subtasks tabs, search bar, frequency & category filters, specific weekdays (`Mon`..`Sun`), streaks (`🔥`), mandatory subtasks enforcement, and Task Editor with General/Penalties/Subtasks tabs.
- Dashboard with KPIs (Active, Completed, Expired, Completion Rate, Points Balance, Earned, Penalized, Spent, Focus Time & Sessions) and Frequency/Category breakdowns.
- Focus / Pomodoro timer with Focus/Short Break/Long Break modes, persisted custom minutes & points, task linker, Auto-cycle, haptic/sound alert, Stop Early (no points), and Compact/Fullscreen mode.
- Schedule / Agenda with clean monthly calendar grid and per-day historical task status.
- Store with custom rewards, limited quantity, timed reset, and collapsible redemption history.
- Settings with PT-BR/ENG language, Dark/Light (Black/Gold/Blue & White/Gold/Blue) themes, Android local notifications (`flutter_local_notifications`), manual deduct points, portable encrypted `.lionia-backup` (`LIONIA_BK1`) export/import, Cloud Sync, Update Checker, and Logout.

## [1.0.0] - 2026-12-28

### Added
- Initial Android (Flutter) project structure with Material 3 Black/Gold/Blue theme.
- E2E encryption (`PBKDF2-HMAC-SHA256` + `AES-256-GCM` `enc2$` with AAD) 100% compatible with Lionia Desktop.
- Supabase Auth + encrypted task sync (`pullTasks`).
- HTTPS + SHA-256 online update checker (`updates/prod/version.json`).
