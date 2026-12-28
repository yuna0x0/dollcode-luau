# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.1.3] - 2026-12-28

### Changed

- npm, Wally and both pesde targets share version 0.1.3. The Luau implementation and TypeScript declarations are unchanged.
- The README installs `@rbxts/dollcode` directly and explains how to migrate from the deprecated npm package.
- The npm release workflow stages `@rbxts/dollcode` with GitHub Actions provenance for maintainer approval.

## [0.1.2] - 2026-12-28

### Changed

- The npm package moves from `@yuna0x0/dollcode-luau` to `@rbxts/dollcode` for the npm-only 0.1.2 release. [Update imports and remove unused scope mappings](https://github.com/yuna0x0/dollcode-luau#npm-roblox-ts). The Luau module, TypeScript declarations, Wally package and pesde packages are unchanged.
- CI compiles a roblox-ts consumer of the tarball. The staging workflow checks the package name, version tag, entry points and file list before submitting the archive to npm.

## [0.1.1] - 2026-12-06

### Added

- `CHANGELOG.md`.

### Changed

- The README installs the npm package with `pnpm add`.
- npm releases are staged from GitHub Actions through npm trusted publishing, with provenance, and approved by a maintainer before they reach the registry.

## [0.1.0] - 2026-12-06

### Added

- `encodeNumber` and `decodeNumber` for dollcode numerals, covering whole numbers from 0 to 2^53 - 1.
- `encode` and `decode` for dollcode text, one numeral per Unicode code point.
- Custom alphabets, checked with `validateAlphabet`.
- Type declarations for roblox-ts.
- Packages on Wally (`yuna0x0/dollcode`), pesde (`yuna0x0/dollcode`, targets `luau` and `roblox`) and npm (`@yuna0x0/dollcode-luau`).

[0.1.3]: https://github.com/yuna0x0/dollcode-luau/compare/v0.1.2...v0.1.3
[0.1.2]: https://github.com/yuna0x0/dollcode-luau/compare/v0.1.1...v0.1.2
[0.1.1]: https://github.com/yuna0x0/dollcode-luau/compare/v0.1.0...v0.1.1
[0.1.0]: https://github.com/yuna0x0/dollcode-luau/releases/tag/v0.1.0
