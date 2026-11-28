# ARKEN – Personal Digital Vault (Flutter)

## What this app is
A local-only, zero-knowledge vault for passwords, cards, IDs, documents,
certificates, medical info and custom categories.
Platforms: Android, iOS, Windows, macOS. Version 1 has NO server and NO cloud.

## Architecture
- Feature-first clean architecture: lib/core (crypto, security, theme, router)
  and lib/features/<feature>/{data,domain,presentation}
- State: flutter_riverpod. Routing: go_router.
- Local DB: drift + SQLCipher. Attachments: encrypted files in app support dir.
- Crypto: libsodium via `sodium` (successor of the deprecated sodium_libs; use the
  sumo API — `package:sodium/sodium_sumo.dart` — which provides pwhash). Argon2id for key derivation,
  XChaCha20-Poly1305 for items, secretstream for backups.
- Key hierarchy: Master password -> Argon2id -> Master Key -> wraps random Vault Key.
  Vault Key encrypts all items. Recovery key also wraps Vault Key.
- Backup: single .arken file, header + secretstream-encrypted body (see docs/backup.md).

## Security rules (never break these)
- Never invent crypto. Only use libsodium primitives (package:sodium).
- Never write plaintext secrets to disk, logs, print(), or crash reports.
- Never store the master password; only derived/wrapped keys.
- Android: android:allowBackup="false", FLAG_SECURE on sensitive screens.
- Clipboard auto-clears after 30s. Vault auto-locks on inactivity/background.
- Every crypto function must have unit tests.

## Design
Dark theme. Colors: Deep Black #0B0F14 (bg), Midnight Blue #111827 (cards),
Electric Blue #2563EB (primary), Light blue text #60A5FA, Cloud White #F8FAFC (text),
Muted text #94A3B8. Fonts: Space Grotesk (headings), Inter (body).
Mobile: bottom nav. Desktop (>800px wide): NavigationRail/sidebar + list + detail.

## Workflow
- Explain the plan before large changes.
- After each change: run `flutter analyze` and `flutter test`, fix all issues.
- Keep widgets small; one screen per file.