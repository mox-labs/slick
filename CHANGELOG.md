# Changelog

Written from the commits by `just changelog`, and not edited by hand. Versions follow [SemVer](https://semver.org).

## [0.4.0-alpha.1] - 2027-01-02

### Added

- slick 0.4.0-alpha.1, written anew. **Breaking:** manifests of earlier versions do not parse, and there is no migration.

  One Rust kernel that checks a flow before anything runs and says which step of a run is due, with the same names in
  Rust, Python and TypeScript: flows, Parallel, Loop, Integrate, flows used as steps, and flows live on a channel. The
  types are generated from the protos. The slick command validates, checks and searches, and prints how to write a flow.

- the Claude Code plugin

  Skills for designing components, implementing them in Rust and composing flows, a reviewer, and slick's checks as tools.


### Fixed

- namespace cix.commands → cix.capability
- **handbook:** a figure keeps its height while it changes

### Documentation

- add quick start guide to README
- simplify README — strip bloat
- the design, as RFCs and a formal model
- the handbook

## [0.2.0] - 2026-03-24

### Added

- **v0.2.0:** rename fields, TypedConfig → TypedStruct, ship v0.2.0

  Breaking changes:
  - consumes → requires (Manifest field)
  - produces: Option<String> → provides: Vec<String> (Manifest field)
  - TypedConfig → TypedStruct (type rename)
  - config → value (TypedStruct field)
  - create_pipeline → create_all (TypedRegistry method)

- **manifest:** compress to 5 fields — type_url, source, requires, provides, relations

  Drop Kind enum, description, invoke from Manifest. These move to:
  - Kind: convention in type_url namespace (cix.agents.*, cix.commands.*, etc.)
  - Description: lives in Skills (semantic layer, not structural)
  - Invoke: runtime concern (geist-run, not SLICK vocabulary)


### Fixed

- align crusts + README with v0.2.0 Manifest schema

## [0.1.0] - 2026-03-10

### Added

- extract slickit from geist.sh as free-licensed package

  Apache-2.0 licensed. Typed component system for composable AI.

- **manifest:** rename types, add invoke field, ship v0.1.0

  - Rename ComponentKind → Kind, ComponentManifest → Manifest
  - Add invoke: Option<String> for execution incantation (opaque to SLICK)
  - Drop skill_ref (convention --skill suffices, guild-arch approved)
  - Update Python crust (PyO3) and WASM crust (wasm-bindgen)
  - Add test for invoke serialization skip
  - Update release workflow: test gate, crates.io + npm publish
  - Add README.md with usage examples for all 3 languages
  - Add CONTRIBUTING.md with conventional commits + semver
  - Bump version to 0.1.0 across all packages

