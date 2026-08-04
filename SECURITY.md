# Security Policy

## Supported versions

| Version | Supported |
|---------|-----------|
| 1.x     | Yes       |

## Reporting a vulnerability

Please **do not** open a public GitHub issue for security-sensitive bugs.

Email the maintainer via GitHub profile contact on [will702](https://github.com/will702), or open a **private** [GitHub Security Advisory](https://docs.github.com/en/code-security/security-advisories) on this repository if enabled.

Include:

- Impact (e.g. unexpected command execution, path injection)
- Reproduction steps
- Affected commit / release if known

## Scope notes

Homebrew Manager executes the local `brew` binary with user-confirmed arguments. Compromised taps/formulae or a malicious `brew` on `PATH` are outside this app’s control — treat brew trust the same as in Terminal.
