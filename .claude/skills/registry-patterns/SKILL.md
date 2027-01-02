---
name: registry-patterns
description: >
  How a host gets from a step to something it can run: slick's two registries. Use when changing
  src/registry.rs or the registries in the bindings, or helping a project fill one.
---

# The two registries

The names are the same in Rust, Python and TypeScript, and each language has its own: nothing that builds a
component crosses a binding.

**`TypedExtensionRegistry`** is Envoy's: from a config's type URL to what builds the extension from that
config. A builder refuses a config it cannot use, and because `drive` builds every step's component before the
run starts, such a config fails before anything runs.

- Type URLs are compared by what follows the last `/`, so the prefix does not matter.
- The last registration for a type wins. In Rust a builder fills it, and it does not change after.
- An unknown type is an error. Rust's lists what is registered.
- Registration is a call, made by the host when it starts. `inventory`, `typetag` and `linkme` register from
  static initialisers, which do not run on wasm32: the registry would be empty there with no error.

**`SemanticExtensionRegistry`** holds the catalog and the typed registry together and has one call,
`find(description)`, for whoever composes a flow. It gives the manifests whose descriptions hold every word
asked for. Lookup by meaning is intended and not built.

The same shape serves a project with no flows: register builders under type URLs, and create from a config.
