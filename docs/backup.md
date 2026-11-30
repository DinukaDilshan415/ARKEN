# ARKEN backup format (`.arken`, version 2)

A backup is a single file that can be restored into **any** ARKEN vault (for
example on a new phone). It is protected by a password the user chooses at
export time: either their master password or a separate backup password.
All cryptography is libsodium.

## File layout

```
┌──────────────────────────── plaintext header (36 bytes) ───────────────────┐
│ 0   8  magic           ASCII "ARKENBAK"                                    │
│ 8   1  format version  2 (1 is still restored)                             │
│ 9   1  password kind   1 = master password, 2 = separate backup password   │
│ 10  1  KDF algorithm   1 = Argon2id v1.3 (crypto_pwhash_ALG_ARGON2ID13)     │
│ 11  1  reserved        0                                                   │
│ 12  4  opsLimit        u32, big-endian                                     │
│ 16  4  memLimit        u32, big-endian, in KiB                             │
│ 20  16 salt            random, crypto_pwhash_SALTBYTES                      │
└────────────────────────────────────────────────────────────────────────────┘
┌──────────────────────────── body: frames until end of file ────────────────┐
│ u32 big-endian length  │ bytes                                             │
│ frame 0: the 24-byte crypto_secretstream_xchacha20poly1305 header          │
│ frame 1…n: secretstream messages (one record each, see below)              │
└────────────────────────────────────────────────────────────────────────────┘
```

* Frames longer than 1 MiB are rejected before allocation.
* The last message carries `TAG_FINAL`; bytes after it, or a missing final
  message, make the file invalid (truncation is detected).

## Key derivation

`backupKey = crypto_pwhash(password, salt, opsLimit, memLimit, ARGON2ID13)`,
32 bytes, used directly as the secretstream key. The salt is fresh for every
backup. On restore the parameters must be at least libsodium's *interactive*
preset (2 passes, 64 MiB) so an edited header can't downgrade the KDF.

For "master password" backups the app first verifies the typed password
against the vault (it unwraps the vault key) to catch typos; the backup key
is still derived with the backup's own salt.

## Header authentication

The first record's associated data is the 36 header bytes, so changing any
header field (KDF parameters, salt, password kind) makes decryption fail.

## Records (secretstream plaintext)

Each message is `type (u8) | payload`:

| type | name              | payload                                              |
|------|-------------------|------------------------------------------------------|
| 1    | `info`            | JSON, **must be first**                              |
| 2    | `template`        | JSON template (`id, name, icon, isBuiltIn, sortOrder, fields`) |
| 3    | `item`            | JSON (`id, templateId, revision, createdAt, updatedAt, deletedAt, content`) |
| 4    | `attachmentBegin` | JSON (`id, itemId, name, mimeType, size, createdAt`) |
| 5    | `attachmentData`  | raw bytes, ≤ 64 KiB, only between begin and end     |
| 6    | `attachmentEnd`   | empty                                                |
| 7    | `history`         | JSON (`id, itemId, versionNumber, createdAt, changedFields, attachmentIds, content`), version 2+ |
| 15   | `manifest`        | JSON, **must be last**, sent with `TAG_FINAL`        |

Order: `info`, all templates, all items (including trashed ones), all item
history entries, then each attachment as begin / data… / end, then
`manifest`.

`attachmentBegin` also carries `current` (version 2): `false` for files only
an older version still uses (e.g. a replaced `Resume.pdf`). Version 1 files
have no history and no `current` field; every attachment is current.

`info`:

```json
{"app": "ARKEN", "formatVersion": 2, "createdAt": "2026-11-16T21:42:00Z",
 "platform": "android", "items": 128, "trashedItems": 3,
 "attachments": 34, "attachmentBytes": 48234011, "history": 41}
```

`manifest`:

```json
{"entries": [{"type": "item", "id": "…", "size": 812, "blake2b": "…"}, …]}
```

One entry per template, item, history entry and attachment. `blake2b` is BLAKE2b-256 (hex,
libsodium `crypto_generichash`, 32-byte output) of the record payload for
templates and items, and of the full attachment plaintext for attachments;
`size` is the byte count hashed. A reader accepts the backup only if the
entries it saw match the manifest exactly (same set, sizes and hashes) and
the attachment sizes match their `attachmentBegin` declarations.

Item contents travel decrypted *inside* the encrypted stream and are
re-encrypted with the destination vault's key on restore. Nothing in the file
is readable without the backup password.

## Export

1. Verify the master password (master-password backups only).
2. Derive the key (Argon2id, off the UI isolate).
3. Stream the header and records into `<name>.arken.tmp`; attachments are
   decrypted one at a time and wiped after writing.
4. Flush, close, then rename to `<name>.arken`. On any failure the `.tmp` is
   deleted.
5. Record the time as "last backup".

On desktop the user picks a folder and the file is written there directly.
On Android/iOS the file is staged in the app's temporary directory and handed
to the system save dialog, then the staged copy is deleted. Only ciphertext is
ever written.

## Restore

Restore needs an unlocked vault (items are re-encrypted with its key). On a
new device: create a vault, then restore with **Replace**.

1. **Header check** — magic, version, KDF algorithm and minimum parameters.
2. **Password** — derive the key.
3. **Preview** — decrypt and verify the whole file without writing anything;
   show counts, creation time and platform. A failure in the first record
   means a wrong password; a later failure means a damaged or truncated file.
4. **Restore into a temporary database** — `vault_<id>.restoring.db` and
   `attachments/<id>.restoring/`, keyed like the live vault database:
   * **Replace**: the temporary vault contains exactly the backup.
   * **Merge**: the current vault is copied in first (ciphertext rows and
     files as-is); then each backup item is added if missing or replaces the
     current one if its `updatedAt` is newer. Attachments are added if their
     id is not already present. Templates are added if missing. History
     entries are merged by id (both vaults' versions are kept), then each
     item is pruned back to its newest 3 versions; files no version or item
     needs any more are deleted.
   The manifest is verified again before anything is swapped.
5. **Swap** — close the live database, rename live → `.bak`, temporary →
   live, then delete `.bak`. If a step fails the renames are rolled back.
   If the app stops mid-swap, the next open restores `.bak` when the live
   file is missing.

## Versions

| version | changes |
|---------|---------|
| 1 | items, templates, attachments |
| 2 | item history (`history` records, `current` on attachments). Readers accept 1 and 2; a `history` record in a version 1 file is rejected. |
