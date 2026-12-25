# Sablekeep

**Private rooms that disappear.** End-to-end encrypted chat, photos and voice/video calls in a room you
open, share with an invite link, and close when the conversation is over. No account, no phone number.

- **End-to-end encrypted:** X25519 + XChaCha20-Poly1305. Each device has an Ed25519 identity, and safety
  numbers let you verify each other. Group messages use signed sender keys. Calls use WebRTC with DTLS-SRTP.
- **The server cannot read your rooms.** It relays ciphertext, keeps no message content and writes no logs.
- **The owner approves who joins.** Everyone waits in a lobby until the owner lets them in. Rooms hold up to
  100 people.
- **Ephemeral by design.** When the room closes, the server deletes its records.

What it can't do, honestly: it can't stop someone from photographing the screen with another device,
and it has no push notifications. A session stays alive through a visible foreground notification.
See [docs/PRODUCT_BRIEF.md](docs/PRODUCT_BRIEF.md) for the full honesty line.

Status: Android is preparing for its Google Play launch; iOS comes later.

## What is in this repository

This repository holds the **client**: the Android app and the client-side cryptography. Encryption,
decryption and key handling all run on the device, so the code that decides what the server can see is
here, and you can verify it.

The relay server (API, WebSocket gateway, deletion worker and deployment) is **closed source**. Because of
E2EE it only ever handles ciphertext and metadata. [docs/SECURITY_MODEL.md](docs/SECURITY_MODEL.md) lists
what the server can and cannot see.

| Path | What |
|---|---|
| `apps/mobile` | Flutter app (Android first). |
| `packages/client-crypto` | Client E2EE in TypeScript, with test vectors shared with the Dart implementation. |
| `packages/shared` | Wire schemas, error codes and call limits. |
| `apps/web` | One-page website. |
| `infra/join-page`, `infra/legal-site` | Static invite page and legal pages. |

## Build and test

```bash
cd apps/mobile
flutter pub get
flutter analyze
flutter test --exclude-tags screenshot
flutter run          # without server settings the app starts in demo mode (in-memory, no network)
```

```bash
pnpm install && pnpm typecheck && pnpm test   # client-crypto + shared (Node 22, pnpm 9)
```

Cryptography: [CRYPTO_ENVELOPE_SPEC](docs/CRYPTO_ENVELOPE_SPEC.md),
[SAFETY_NUMBER_SPEC](docs/SAFETY_NUMBER_SPEC.md), [THREAT_MODEL](docs/THREAT_MODEL.md).
Most internal docs are in Turkish. The package scope `@tokengate/*` is the project's former name.

## Contributing and security

- Contributions: [CONTRIBUTING.md](CONTRIBUTING.md). A one-time CLA ([CLA.md](CLA.md)) is required.
- Vulnerabilities: please **do not** open a public issue. See [SECURITY.md](SECURITY.md).

## License

Copyright © 2026 Murat (MuratKingdom). Licensed under the
[GNU Affero General Public License v3.0](LICENSE) (AGPL-3.0-only).

The license covers the code, not the name. "Sablekeep" and its logo are not licensed; see
[TRADEMARKS.md](TRADEMARKS.md).
