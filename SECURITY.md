# Security policy

Sablekeep is an end-to-end encrypted messenger, so we take reports seriously and are grateful for them.

## Reporting a vulnerability

**Do not open a public GitHub issue.** Instead:

- use GitHub's **private vulnerability reporting** on this repository (Security → Report a vulnerability), or
- email **security@sablekeep.com**.

Please include what is affected, the steps to reproduce it, and its impact. A proof of concept helps.
We will acknowledge your report within 7 days and keep you informed. Once a fix ships, we will credit you
if you wish.

## Scope

In scope:

- cryptography and key handling
- authentication, room tokens, and authorization
- the relay and the API
- metadata leaks
- the Android app
- the deployment configuration in `infra/`

Out of scope:

- screenshots or photos taken with another device; the README documents this as a known limit
- denial of service by volume alone
- findings that need a rooted or compromised device

## Supported versions

Only the latest release on Google Play and the `main` branch receive fixes.
