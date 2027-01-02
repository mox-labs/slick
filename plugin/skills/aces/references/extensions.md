# Extension points

Open this when a seam will take parts written by other people: a registry, a plugin system, a config that selects an
implementation. Whether to open one at all is `extensible.md`. The port it keeps is `interface.md` §3, and the root
that wires it is `composition-root.md`.

The design here follows Envoy and its xDS configuration protocol, the most worked-out precedent we know. These are
proposals with reasons, for a component whose extensions come from several authors. A component with one author needs
few of them. What we say of Envoy comes from its source and documentation, part of it through an earlier reading of
ours. The other cases are our own components, so they show that a thing happens and not how often: matrix runs models
and agents, ix runs experiments through it, hardline calls model providers, x.uma matches requests against rules,
slick checks compositions.

Three words recur. An *extension point* is a place where extensions plug in; Envoy calls it a category. A *type URL*
is the full name of a config type. A *TypedExtensionConfig* is xDS's pair of a `name` and a `typed_config`, where the
config carries its type URL. A *TypedStruct* does the same for a config that has no proto: a type URL and plain JSON.

## 1. The extension point

You have a port that others will implement, and somewhere has to be found for what they write. One global table for
every kind is quickest. Its errors then cannot say which kind was wanted, and a thing of one kind can be asked for as
another.

Let the domain that owns the variation declare the point, name the port every extension there keeps, and give it its
own registry in each runtime. Envoy has one registry for each kind of factory, x.uma one for each seam, and pluggy one
plugin manager for each project. matrix made the other choice, a single registry keyed by point and type URL together.
That also keeps kinds apart, provided every error still names the point.

The host names the kind, under a prefix it owns, so that two hosts cannot claim the same word. Python's entry-point
specification and pluggy expect this of the host. Others do it differently: in `importlib.metadata` the package's
author picks the group, and in the Model Context Protocol (MCP) the protocol fixes the kinds.

Remember which way growth is cheap. A new extension costs only itself, and a new operation on the port is owed by
every extension already written (Wadler 1998).

- Does each point have its own registry, or at least its own keys, with every error naming the point?
- Does it name its port and its category, and say whether one extension is used, one is chosen, or all are called?

## 2. Selection by type URL

A config has to pick an implementation. A short name like `slack` is the natural key, until someone renames an entry,
or wants two of them, or a second team takes the same word.

Let the type of the config select the factory, and let the name be a label that people read and other entries point
to. In xDS the name is explicitly not used for selection, and Envoy looks factories up by type alone. A short name for
convenience is fine when it stands for exactly one type URL at one point, as matrix's `claude-sdk` does.

Where a config arrives as a TypedStruct, unwrap it once and select by the type URL inside. A TypedStruct within a
TypedStruct is refused; Envoy does not handle it, and x.uma refuses the like.

A type URL means one thing everywhere. x.uma once had a URL whose meaning depended on which registry had loaded it, so
the same field of a rule matched differently under each. And when the meaning has to change incompatibly, the new
meaning gets a new URL while the old one stays registered. Envoy treats the type URL as part of its contract; that a
breaking change therefore needs a new one is our inference. Kubernetes does something like it, putting every added API
in a new group.

- **TX3.** Rename an entry and keep its type URL. Is the same instance built, with no code path reading `name` to
  choose?
- Do the plain form and the TypedStruct form of one config build equal instances, and is a nested TypedStruct refused
  at load?
- **TX5.** Does each type URL have one factory and one config type in every registry of every runtime, and does a
  change that removes, renames, retypes or tightens a field ship under a new URL with the old one still registered?

## 3. The config type

Each extension has settings. Put in a shared bag, or in the host's own schema, they make every new extension an edit
to the host, and a misspelt setting vanishes.

Each extension has a config type of its own, closed, with its limits on the type and not in the loader. x.uma learned
the second part: its limits were checked only by the config loader, and a matcher built in code skipped them. It is
strict about unknown fields because a typo in a rule that denies access could otherwise turn it into a rule that
matches everything. The alternative is real: Envoy, as far as we could tell from its server code, is lenient by
default about unknown fields in configuration that arrives while it runs. `types.md` §1 says when an open reader
serves better.

The type is defined in the extension's own `.proto`, and its native type and schema are generated from that
(`types.md` §2). Envoy defines each extension's config as a proto message. matrix went the other way and derived a
schema from its Python types, which serves one language. A config that has no proto yet can travel as a TypedStruct
meanwhile.

A third party's options are used under a type URL pinned to the upstream version, and not declared again field by
field. `types.md` §3 has the rule, and what to do when an options type cannot be passed through whole.

Nothing that lives belongs in a config: no callable, no open handle, no value that changes by the call. What would
have been a callable becomes a nested extension point (§9), and what varies by the call goes in the request. matrix's
runtimes take the task as an argument to `run` and never in their config.

- **TX6.** Does a misspelt field fail at load, naming it and the accepted ones? Does a config type with no fields
  refuse a non-empty object? Do the limits hold for an instance built in code?
- **TX7.** Are the native type and the catalog's schema both generated from the extension's `.proto`, with no
  hand-written schema beside them?
- For a third party's config, does a test fail when the library moves and the type URL does not?
- Is the config free of callables, handles and session values?

## 4. Factory and registry

The registry tends to collect things: configs, built instances, defaults for one extension. Each makes it know
something about a particular author's work.

Let it hold factories and nothing else. A factory receives its config from outside and validates it, so the loader
knows no extension's fields. Envoy checks a config inside the factory, though its maintainers mark the way they do it
as debt. pluggy checks an implementation's signature on registration. Neither shows that an extension *behaves* as the
port says, and we know of no method that does at a plugin boundary, so say who is answerable: a set of tests the port
ships, which every implementation has to pass, is the best we have.

Build the registry at startup and let nothing change it after. In Envoy a factory cannot be deregistered; in x.uma and
slick, building the registry consumes its builder. matrix's stayed mutable, and then what a config means can depend on
when it is read.

Refuse a second registration of the same type URL, and name both claimants. When the last one quietly wins, which
extension runs depends on load order, and the loser hears nothing. x.uma's builders did this, and so does slick's
plain `register`, which has a test that pins the behaviour; its `register_unique` refuses. matrix refuses and names
both origins. If replacing is a real need, give it a name of its own. In Python packaging the specification leaves
conflicts between packages to the consumer, so a host has to decide and say so.

- Is the registry's state its point and its factories alone?
- Does a bad config fail in the factory's own validation, and is it stated who checks behaviour?
- After it is built, can any method add, remove or replace a factory?
- **TX13.** Does registering one type URL twice fail before the build, naming both, with no public way to overwrite
  silently?

## 5. Registration

An outside author has written an extension and now has to make it known. If that means editing a list in the host, the
host's maintainer is in every addition, and lists get copied: x.uma's was kept by hand in four places.

Put one declaration beside the factory, in the extension's own package. How depends on the language. Python has entry
points, imported lazily, so that in matrix a plugin whose import fails is set aside and the others load. Rust can
register statically, as Envoy does in C++, except that on wasm32 static registration is reported to leave an empty
registry and no error, so generate the list there. For TypeScript we would collect a field from each package's
manifest at build time; we have not tried it.

Being installed is not being admitted. Installing puts an extension on offer, and the composition decides whether it
is used. Envoy keeps what is compiled in apart from what is configured. Some tools do treat installation as
activation, which saves a step; stevedore's author chose that for his own, to avoid misconfiguration. To our mind it
suits a program whose user installs each plugin by hand, and suits a host badly when packages arrive as somebody's
dependency. matrix loads everything installed unless told not to.

- Does adding an extension edit only its own package, with a generated list on wasm32?
- **TX15.** Is an extension that is installed and not admitted left unbuilt?

## 6. Admission

The registry knows a type, and a config names it. Whether it may be used *here* is a separate question, and left
unasked it is answered yes.

For each slot that takes an extension, the composition's config lists the type URLs it may take. What can be used is
then what is both admitted and registered, worked out when the config is loaded and not at first use. xDS has such a
list for extension configs delivered at run time, and Envoy rejects an update whose type is not in it. A required type
with no factory also fails at load there.

The error for an unknown type names the point and lists the registered URLs. Envoy's names only the unknown one;
x.uma, matrix and slick give the list, which is usually enough to see the typo.

Configuration names types and never adds them. New factories come from assembling the runtime, so that no request,
config or running flow can bring in code.

- Does every slot name the type URLs it admits?
- **TX17.** Does an admitted URL with no factory in this runtime fail at load, before anything is built?
- Does the error carry a stable code, the point and the registered URLs?
- Can any config, request or running flow add a factory?

## 7. Advertisement

Someone choosing an extension, a person or a model, reads a list. Written by hand, it drifts: x.uma's `info` command
once advertised two matcher types that no config could load.

Each runtime lists what it can build at each point, with type URLs, versions and config schemas, derived from the live
registry. xDS has a place for a node to report its extensions this way, though we did not trace where Envoy fills it
in. MCP has both sides declare their capabilities at the start and keep to them. What is described for a reader to
choose from is exactly what is registered, no more and no less.

A description helps decide what to plug in. Whether to trust it is another matter, and on our reading no description can
settle it: that rests on something the host does, such as isolation or a grant (§13).

- Is the list derived from the registry, and does the composition send nothing outside it?
- **TX30.** Does a test assert that the type URLs described equal the ones registered, and does no claim of trust rest
  on a description?

## 8. Each use of an extension

One composition may use the same extension several times: two Slack workspaces, three checks of one kind. Facts about
the *use* (its name, whether it may be skipped) then sit near facts about the *extension*, and it is tempting to put
them in one object.

Keep them apart. Envoy's HTTP filter entry holds `name`, `is_optional` and `disabled` beside the config. matrix puts
`type` among the options themselves, so, as we read it, no extension there can ever have an option called `type`.

Each use has a name, unique in its composition; xDS treats the same resource name twice in one response as an error. A
description on a use says why it is here. What the type is belongs to the type. Both are text someone else wrote: MCP
says to treat tool descriptions as untrusted unless the server is trusted.

Optional is said openly, for each use, and a skip is reported. Envoy's flag works like that. Its API
guidance adds that a client should not ignore a route-matching condition just because it cannot implement it, since that
might bypass a route policy. We take from this that nothing a policy decision rests on is optional.

- Can every field name be used in a config, none being taken by the envelope?
- Does a composition with two uses of one name fail at load?
- **TX23.** Does each description on a use say why this use is here, and not what the type is?
- Is a skipped use marked optional, reported, and not one that a policy rests on, with no global switch that makes
  unknown types ignorable?

## 9. Containment and reference

An extension needs another: an agent runtime needs a model runtime. Left unmodelled, it builds its own inside, and the
two can no longer be swapped apart.

There are two honest forms. In *containment*, the config has a nested TypedExtensionConfig field that says which point
it is for, and the extension that owns the field resolves and builds it. That suits a part nobody else uses. xDS's
matchers nest this way. A `oneof` suits only a set the protocol itself fixes, since changing one later can lose
information. In *reference*, a field names a sibling use by its name, and is typed by extension point and not by a
particular type URL. That suits a part several others share, or one the person configures on its own. In xDS a
listener points to routes, and routes to clusters, by name.

References are resolved before anything is built: the name exists, its point is the one the field asks for, nothing
refers back to itself, and targets are built first. The xDS documentation puts the last duty on whoever sends the
configuration, who has to have a cluster in place before the route that names it. Acyclic here is about build order.
Whether a flow may loop is a separate question.

With this, "does this runtime accept a model runtime?" is answered by the presence of such a field, and needs no flag
that could disagree with it.

- Does the loader resolve only the top level and the owner each nested field, an unknown nested URL failing with the
  field's path? Does every `oneof` name the protocol that fixes its set?
- Is every dependency between uses a typed reference by name, never a copy of the target's config?
- **TX27.** Do a dangling name, a wrong point and a cycle each fail before anything is built?
- Can "does X accept a Y?" be answered from X's config type alone?

## 10. Provider facts

The first provider returns something useful that is its own: a retry count, a registry row, a backend name. As a field
on the domain's record it is easy to reach, and the second provider then has to leave it blank or invent a value.
matrix's record of a model call, which its text calls neutral, carried six such fields from hardline.

Put them in an optional map of typed facts beside the record. Envoy's metadata has one, keyed by filter name with a
typed value in each entry; keying by type URL is our proposal. It has a cost: the protobuf guide says its `Any` type
has design flaws and mainly suits infrastructure that passes arbitrary messages along. So a fact that every provider
has, in the domain's own words, should be a proper field. Retries and fallbacks usually are not, being failure
handling, which cuts across components and belongs to no one domain (our reading of Kiczales et al. 1997).

- **TX29.** Does a domain record hold a field that only one provider can fill?

## 11. The opaque path

Some extensions take a config the host cannot read, a WebAssembly module or a dynamically loaded library. Envoy allows
both, and there a name may select the implementation inside the module.

That is a fair price for code in any language, as long as it is stated. With no schema for the payload, its fields,
its limits and any type URL inside it go unchecked. So the extension's description says what is not checked, and the
verdict on a composition that uses it says so too.

- Does an opaque extension name what goes unchecked, and is its verdict ever a bare pass?

## 12. Cases: how a seam goes wrong

Each of these was found in matrix.

*A port too narrow, and bypassed.* matrix's model port carried one prompt and no history, tools or turns, by design.
The pydantic-ai agent runtime needed turns and tools, so it took a section of hardline's configuration and built
hardline itself. Swapping the model runtime then did nothing for that agent. Lampson (1983) advises that an
abstraction hide what is undesirable and leave the desirable in reach, which we think applies. The port now carries
turns and tools, and its text says that runtime reaches any model runtime through it.

*An extension's config in the root's schema.* The top-level config had a `models` field holding hardline's registry,
which was copied into each runtime config that lacked one. The platform's schema thus held one provider's settings. It
should have been a reference (§9).

*A framework's type in the port.* An optional method returned pydantic-ai's own model object, and ix picked it up by
asking whether the method was there. A second component now
depended on a framework, through a port that should have named none.

*References left unmodelled.* The Claude runtime's config had no field for a model runtime, and the pydantic-ai one
took a registry section. Which runtime could use which model could not be read from their config types.

*Every adapter in the core package.* All runtimes' libraries were hard dependencies, so whoever wanted one installed
them all. This was chosen, to avoid optional extras. Separate packages are the alternative when outsiders write the
adapters.

matrix's hand-copied vendor options are in `types.md` §3, and the registries that replace in silence in §4 above.

## 13. Living with someone else's code

This section is widely shared practice, written from general knowledge and not drawn from a source we studied.

Where it runs decides most of the rest. In the host's process an extension is fast, and can crash the host, block it
or read all it holds. In a process of its own, or a WebAssembly sandbox, it can do less harm, each call costs more,
and only data crosses. Choose by who writes the extensions: colleagues, or strangers.

When it fails, the host says which failures it contains. An error from an extension arrives as the port's own error
and names the extension. A call that can hang has a deadline. Some faults cannot be contained in one process, and the
text says so.

It is handed what it needs and not the host. An extension that is given the whole host object depends on all of it,
and so does its author.

It is built and started as in `composition-root.md` §4, in the order of what each needs, and closed in reverse. Say
whether an extension may be replaced while running. "No, restart" is a good answer.

The port has a version as well. A config type's version says what the settings mean, and the port's says what the host
will call. An extension states which it was written for. The host refuses one it cannot serve when it loads and not at
the first call, and for a while may serve two side by side, the older through an adapter.

- **TX33.** If an extension throws, hangs or never returns, what happens to the host and to the others?
- What could a hostile one read or call, and is that stated to whoever installs it?
- **TX35.** What happens today when an extension written for the last version of the port is loaded?

## 14. Open

We have no settled answer to these, so decide them in the design and write the reason down: how a library's version is
spelled in a type URL; whether any path may relax the refusal of unknown fields; whether an extension is handed the
registry for its nested points or finds it around it; and how an extension in one language fills a point nested in
another's.
