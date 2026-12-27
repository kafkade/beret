# 0003: Signing, sandbox, and distribution

**Status**: Accepted (2026-12-27; proposed 2026-12-26). Issue [#9](https://github.com/kafkade/beret/issues/9).

## Context

beret reads other apps' status items through Accessibility and posts CGEvents to move
them. macOS ties the Accessibility grant to the app's code signature. The concept fixes
distribution as Developer ID with Sparkle, not the Mac App Store.

## Decision

- Sign every build with a stable identity and the hardened runtime from the first
  build: the team's Apple Development identity during development (team id in the
  ignored `apple/Config/Local.xcconfig`), Developer ID for builds that leave the Mac,
  which are also notarised. (Revised 2026-12-26: the maintainer's Mac had no Developer
  ID certificate, and any stable identity keeps the Accessibility grant.)
- No App Sandbox: the Accessibility client calls and HID event posting beret needs don't
  work inside it.
- An agent app (`LSUIElement`), bundle identifier `com.kafkade.beret`, with the mover as
  a helper executable in the same bundle and signature.
- No network use in the alpha; Sparkle (updates over HTTPS, signed with an EdDSA key)
  joins when builds leave the Mac, and stays the only network use.
- No entitlements beyond the hardened runtime's defaults.

## Consequences

- The grant survives rebuilds, so development doesn't re-prompt for Accessibility.
- Unsandboxed means beret's own discipline matters: no file access beyond its
  Application Support folder, no network, no other apps' preferences written. The
  verification table checks it.
- Not eligible for the Mac App Store, as already decided.

## Alternatives considered

Ad-hoc signing during development (the grant is lost on every build); Developer ID
for development builds too (needs the certificate on every development Mac, no benefit
locally); the App Sandbox
with a privileged helper (more moving parts and permissions, no benefit outside the
store).
