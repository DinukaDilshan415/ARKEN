<p align="center">
  <img src="assets/branding/app_icon.png" alt="ARKEN logo" width="112">
</p>

<h1 align="center">ARKEN</h1>

<p align="center">
  <b>Your personal digital vault - passwords, cards, IDs, documents and more.</b><br>
  Local-only. Zero-knowledge. No account, no cloud, no tracking.
</p>

<p align="center">
  <a href="https://github.com/DinukaDilshan415/ARKEN/releases/latest">Download</a> ·
  <a href="#features">Features</a> ·
  <a href="#how-your-data-is-protected">Security</a> ·
  <a href="#build-from-source">Build from source</a>
</p>

---

ARKEN keeps the things you can't afford to lose in one encrypted vault on
your own device: logins, bank cards, passport and ID details, certificates,
medical information, Wi-Fi keys, notes and scanned documents. Everything is
encrypted with a key derived from your master password, which ARKEN never
stores and never sends anywhere - there is no server to send it to.

## Download

Version **1.0.0** - get it from the
[Releases page](https://github.com/DinukaDilshan415/ARKEN/releases/latest).

| Platform | File | Requirements |
|---|---|---|
| Android | `ARKEN-1.0.0.apk` | Android 9 or newer |
| Windows | `ARKEN-Setup-1.0.0.exe` | Windows 10 / 11, 64-bit |

**Android:** open the APK and allow your browser or file manager to
*install unknown apps* when asked.

**Windows:** the installer is not code-signed yet, so SmartScreen may say
*"Windows protected your PC"*. Click **More info → Run anyway**. It installs
for your user only (no admin rights needed).

**Check your download:** each release lists SHA-256 checksums in
`SHA256SUMS.txt`. On Windows: `Get-FileHash .\ARKEN-1.0.0.apk`.

> iOS and macOS are supported by the code but no builds are published yet.

## Features

**Everything in one place**
- Ready-made item types: Login, Card, Bank, ID / Passport, Document,
  Certificate, Vehicle, Medical, Wi-Fi and Note
- **Your own categories** - pick a name, an icon and the fields you need
  (text, password, PIN, date, phone, website…). Hide built-in categories you
  don't use
- **Attachments** - add PDFs and photos (passport scans, policies,
  certificates). Preview them before saving; they are encrypted on the device
- Save a copy or share an attachment when you need it (with a clear warning
  that the copy leaves the vault)
- **Version history** - the last 3 versions of every item are kept, so an
  accidental edit can be undone
- Fast search across all your items, favourites and sorting

**Stay on top of things**
- Dashboard with item counts per category
- **Password health** - finds weak and reused passwords
- **Expiry reminders** - cards, passports and documents that expire soon
- Strong password generator

**Safe by default**
- Auto-lock after inactivity and when the app goes to the background
- Unlock with fingerprint / face where the device supports it
- Copied passwords are cleared from the clipboard after 30 seconds
- Screenshots and screen recording blocked on Android
- **Recovery Kit** - a one-time recovery key (save as PDF or print) that
  lets you reset a forgotten master password without losing anything
- **Encrypted backups** - export the whole vault, attachments included, to a
  single `.arken` file and restore it on another device

**Looks good everywhere**
- Light, dark or system theme, with two colour palettes
- Phone layout with bottom navigation; sidebar + list + detail on desktop

## How your data is protected

ARKEN never invents its own cryptography. Everything uses
[libsodium](https://libsodium.gitbook.io/) through the
[`sodium`](https://pub.dev/packages/sodium) package.

```
master password ──Argon2id──▶ master key ──wraps──▶ vault key ──encrypts──▶ items & files
recovery key ───────────────────────────────wraps──▶ vault key
```

| What | How |
|---|---|
| Master password | Never stored. Argon2id (256 MiB, 3 passes) derives the master key |
| Vault key | Random 256-bit key, stored only wrapped (encrypted) by the master key and by the recovery key |
| Items & history | XChaCha20-Poly1305, each record bound to its id |
| Attachments | Per-file key, encrypted in chunks with `secretstream` |
| Database | SQLite encrypted with SQLCipher on top of the item encryption |
| Backups | `.arken` file: Argon2id-derived key + `secretstream`; tampering or truncation is detected ([format](docs/backup.md)) |

- **Zero-knowledge:** without your master password or recovery key, nobody -
  including the developer - can open your vault. If you lose both, the data
  cannot be recovered. Keep your Recovery Kit somewhere safe.
- **Local-only:** ARKEN has no server, no account and no analytics. Your data
  only leaves the device when you export a backup or share a file yourself.
- Decrypted data lives in memory only while the vault is unlocked, and is
  wiped when it locks. Android system backups are disabled so the vault is
  never copied to Google's cloud.

Found a security problem? Please report it privately via
[GitHub security advisories](https://github.com/DinukaDilshan415/ARKEN/security/advisories/new)
instead of opening a public issue.

## Build from source

**Requirements:** Flutter 3.50+ (Dart 3.14+). For Android on Windows, the
libsodium build also needs Git Bash and GNU make on `PATH` - see
[docs/release.md](docs/release.md).

```bash
git clone https://github.com/DinukaDilshan415/ARKEN.git
cd ARKEN
flutter pub get
flutter run                 # debug build on a connected device or desktop
```

```bash
flutter analyze             # static checks
flutter test                # unit, widget and crypto tests
```

Release builds (signed APK, Windows installer, screenshot builds) are
described step by step in **[docs/release.md](docs/release.md)**.

### Project structure

```
lib/
├── core/            crypto, database, security (auto-lock, clipboard),
│                    theme, router, shared widgets
└── features/
    ├── auth/        create / unlock / recover, Recovery Kit, biometrics
    ├── items/       items, categories, attachments, history, search
    ├── dashboard/   overview, category tiles, expiry banner
    ├── security/    password health
    ├── backup/      .arken export and restore
    └── settings/
```

Feature-first clean architecture (`data` / `domain` / `presentation` per
feature), [Riverpod](https://riverpod.dev) for state,
[go_router](https://pub.dev/packages/go_router) for navigation and
[drift](https://drift.simonbinder.eu) + SQLCipher for storage.

## Roadmap

- iOS and macOS releases
- Code-signed Windows installer
- Two-factor (TOTP) code generation

## License

No license has been chosen yet, so all rights are reserved by the author.
