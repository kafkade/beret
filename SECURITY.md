# Security and privacy

beret is pre-alpha: there is no released app. It is designed to need only the
Accessibility permission (never Screen Recording), with no account, server, analytics,
or third-party SDKs, and to keep its data on the Mac, encrypted at rest. Nothing here
has been independently reviewed.

## Reporting a problem

Report suspected vulnerabilities privately through GitHub's
[private vulnerability reporting](https://github.com/kafkade/beret/security/advisories/new)
for this repository, not in a public issue. Include steps to reproduce, the macOS
version and build, and the beret build.

A menu bar left broken by beret (an icon that can't be reached, items that don't come
back after quitting, or a mouse button or key left held down) is treated as a serious
bug; report it as a normal issue unless it has a security impact.
