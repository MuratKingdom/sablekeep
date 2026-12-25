# Contributing

Thanks for helping. Please read this short guide before you open a pull request.

## Before you start

- **Contributor License Agreement.** Every contributor signs the [CLA](CLA.md) once. The CLA Assistant bot
  asks you to sign it in your first pull request. The CLA lets the project ship the app in stores whose terms
  conflict with the AGPL, such as Apple's App Store. You keep the copyright to your contribution.
- **Security issues** go through [SECURITY.md](SECURITY.md), not through issues or pull requests.
- **Large changes:** open an issue first so we can agree on the approach.

## Ground rules

These invariants are never weakened:

- Plaintext never reaches the server.
- Private keys never leave the device.
- The server does not log message content.
- On Android: FLAG_SECURE stays on, `allowBackup=false`, and cleartext traffic stays off.

Pull requests that add analytics, crash or ads SDKs, or any third-party tracking, will be closed.

## Workflow

1. Fork the repository, then create a branch from `main`.
2. Add tests for new behavior.
3. Make sure these pass. Server code is not public; use demo mode for app work.

   ```bash
   pnpm typecheck && pnpm test
   cd apps/mobile && flutter analyze && flutter test --exclude-tags screenshot
   ```

4. Use conventional commits (`feat:`, `fix:`, `docs:` …) and keep pull requests small and focused.
5. User-facing strings go in `apps/mobile/lib/l10n/app_en.arb`. Add the Turkish string to `app_tr.arb` if you can.
