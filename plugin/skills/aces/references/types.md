# Types at the boundary

Open this when a type is about to cross a component's edge: a config type, what a port takes and returns, a vendor's
type, a value on its way to another language. `interface.md` covers the rest of an interface.

Most of what follows is this project's own practice. Public works support parts of it and disagree with others, and
each section says where. The examples come from our components: matrix runs models and agents, ix runs experiments
through it, hardline calls model providers, slick checks compositions.

## 1. A configuration type is closed

You are writing the type that holds a component's settings. Most parsers will accept a field they do not know and say
nothing, so a misspelt option looks set, and the first sign of trouble is a run that behaves oddly an hour in.

A config type is better closed. It declares every option it supports, refuses any other field, and names both the
field and the type when it refuses. An option that the installed version of a dependency lacks is refused at the same
moment, before anything runs. matrix does this for its Claude Agent SDK runtime: unknown keys are forbidden, and a
check compares the options with those the installed SDK has and says what to do about one that is missing.

Published guidance leans this way without settling it. RFC 9413 (Thomson and Schinazi 2023) holds that rules for
extension are better written down in advance than left to what receivers happen to tolerate, where implementations can
be updated in good time. It also suggests that fatal errors on unspecified input get faults noticed, and warns that
without strong support in the specification they can split a community. Other systems read openly: proto3 keeps enum
values it does not recognize and writes them out again, and Confluent's compatibility rules for JSON Schema depend on
whether the content model is open or closed.

The price of a closed reader is the order of upgrades. It cannot read data written under a newer schema, so readers
upgrade first and only then may a configuration use the new field. Where writers have to go first, or the two sides
are deployed by people who do not coordinate, we would take an open reader with stated rules; no work we read decides between the two. For configuration, which
the component's own users write, we take the closed one and record the order.

A check should also say how much it looked at. slick's verdict on a config states whether the values were checked,
only the type matched, or the schema could not be found, because a bare "pass" would be taken to mean the first.

- **T1.** Give the config type a document with one undeclared key. Is it refused before any run, naming the key and
  the type?
- Is every supported option a declared field, and is one the installed dependency lacks refused at check time, with
  the remedy?
- Is it written down that readers upgrade first, and does any planned rollout have writers going first?
- Does the verdict say what it covered?

## 2. One source of truth per type, across languages

A type is needed in a second place: another language, a schema for a model, a help page. Writing it again by hand
takes a minute, and the copies then part where no test looks.

Each type that crosses a component's boundary has one definition, a `.proto` in the component's own package, built and
linted with buf. That covers its config, what its API takes and returns, and what it hands to another component. The
types in each language and the JSON Schema are generated from it, and none is written again by hand. This is a
decision of this project, for every component. We found no work that studies defining a type once as such, or that
says which form the others should be generated from, and some details are still being worked out.

**What stays out.** A part's private types, and a port inside one process, stay in the language they are written in. A
vendor's types stay the vendor's (§3). The domain's rules stay in the domain: a proto says what shape a thing has and
not what must always be true of it.

**Closed on reading JSON, not on the wire.** The proto JSON mapping refuses an unknown field unless it is told to
ignore it, which is the behaviour §1 asks for; we tried this with the Python runtime only. The binary form keeps
unknown fields and says nothing. So configuration is read as JSON (or YAML turned into it), and the ignore option
stays off.

**What it costs.** A generation step in every component, a generated package to ship, and presence and defaults that
need care: a plain scalar left out reads as zero, so a field whose absence means something is marked `optional`. In a
component with one language and one reader the gain is small today. What it buys there is a shape that can be read
without the code, and `buf breaking` on each change.

Others work this way too. The protobuf compiler generates each language's accessors, serializers and parsers from one
`.proto`, and its guide puts protos in a directory that belongs to no one language. Kubernetes generates conversion,
protobuf and client code for its versioned types. Much earlier, Liskov and Zilles (1974) recorded each module's typed
interface and its users in one place, so that every use could be checked against the definition.

Generated code is part of what you promise. A change of type can break generated code even where the bytes still
parse, which is why Google's AIP-180 forbids it within a major version.

We have paid for not doing it. slick's specification and its crate disagreed twice, and both times there had been two
sources of truth. Its JSON Schemas are not yet all generated from the protos, so the rule is ahead of the code there.
ix described an agent's session in fields of its own (model, system prompt, tools, turns, plugins, skills) that matrix
declared too, and listed the runtime's options in prose in two more places, while matrix's own text said they were
declared nowhere else. One part of that seam was right: ix passed the runtime's options through untouched, and matrix
checked them.

- **T5.** For each type that crosses the boundary, where is its one definition, and is it a `.proto` of the
  component's own? How is each other form produced? A second declaration by hand fails.
- Does `buf breaking` run against the last release, and does CI check each generated form against its source?
- Which other places name the type's fields, help text and documentation included? A list kept by hand fails unless a
  check ties it to the source.

## 3. Third-party types are referenced, never re-declared

You are wrapping an SDK, and its options type has the fields your users want. Copying the useful ones into your own
config type compiles today and goes on compiling after the SDK has changed.

Use the vendor's type as the vendor's: import it, generate it from their schema, or name it by a type URL that carries
the upstream package and the version you checked against. That URL is minted under the wrapper's own root, since the
wrapper is what makes the promise. The protobuf guide gives related advice about its own shared types, such as
timestamps and money: use them and not fields rolled by hand. Then let a test against the pinned upstream say when it
moves.

The test has to look in every direction. matrix copied eight of the forty-nine option fields of the Claude Agent SDK
(version 0.2.172), and the allowed values of two of them. Its check compared option names with the installed SDK, so
it caught an option that matrix declared and the SDK lacked. It could not see a field the SDK added, a field it
retyped, or a value it added to or dropped from a permission mode. And since matrix asked only for a minimum SDK
version, any of those could arrive with an ordinary install.

Some options types cannot be passed through whole, because they hold callables or open handles, which no configuration
can carry, or settings the host must keep to itself. Then the component has a small type of its own, naming the few
choices it means to offer in its own words and translating them in the adapter. That is a decision about what to
offer. Copying the vendor's fields one by one, under the vendor's names, is what this section is against.

How tightly to pin is a real trade. The Semantic Versioning specification warns that requirements which are too tight
lock you to a version, and that loose ones assume more compatibility than is reasonable. The same question returns in
the type URL. Where types must match exactly, as they do in slick, an exact version in the URL makes every upstream
release a new type, and every wiring that names the old one fails until it is minted again. A major version only,
which is what Google's AIP-185 exposes, avoids that and hides smaller changes. No work we read gives a criterion for
choosing, so choose and write down why.

- **T8.** Is each third-party type imported, generated, or named by a versioned type URL in the wrapper's root, with
  none of its fields copied?
- Does a test against the pinned upstream fail when a field you use is added, removed or retyped, or a value set
  changes? Say which of these four it sees.
- Is the dependency a pin or a range, and does the URL's version follow a recorded policy?

## 4. A domain port's types are the domain's own

The first provider's names are at hand while the port is being written: its finish reasons, its tiers, its model
class. Once one of them is in the port, every caller and every later adapter is tied to that provider.

So no type on a domain port is a framework's or a provider's, and no provider's vocabulary is taken for the domain's.
That the implementation stays out of the interface is well supported. Users should depend only on what the interface states (Liskov and Zilles 1974), and
in Cockburn's article on ports and adapters (2005) the application knows nothing of what lies past its adapters. A
storage format or an algorithm showing through a signature is a defect to remove or justify. Reading it as a ban on
framework types in a port's signature, and on a provider's *vocabulary*, is our inference.

It happened twice in matrix. Its model port offered, as an optional member, pydantic-ai's own `Model` object, and ix
came to use it, so a framework had reached a second component through the port. And its record of a model call used
hardline's six finish reasons, backend names and configuration tiers as if they were everyone's. One thing there was
done well: the provider's own finish value was kept word for word beside the normalized one, so nothing was lost.
Whether another provider maps into those six values without loss can only be learned by writing its adapter.

Two neighbouring temptations. Using one message for both the API and storage is convenient until their needs part, and
the protobuf guide advises separate types even when they start out the same. An identifier handed to clients that
encodes how things are stored makes the store hard to replace; that is our reading of Lampson (1983) and Liedtke
(1995). Where a bare number could be one of several things, let its type say which, a threshold, say; this comes from
one paper, on machine-learning systems, and is a smell and not a rule (Sculley et al. 2015).

The layering rule itself, and how to check it, is in `ports-and-adapters.md`.

- **T11.** Does any type on a domain port import, return or name a framework's or a provider's type?
- For each value set and name on the port, whose word is it? If it is one adapter's, can a second map into it without
  loss, and is the provider's own value kept beside it?

## 5. Evolution: add, never reuse, state the window

A published type needs to change. Here is what bites on types; `interface.md` has the rest. The rules are guidance
from single organizations, Google, Kubernetes, Stripe and Confluent among them, and not findings.

Add, and leave what is there alone. Within a version nothing is removed, renamed or retyped, and defaults and formats
stay, even when the bytes would still parse (AIP-180). An addition is safe only if code that knows nothing of it
behaves as before: no new required field, and a default that matches what happened earlier. proto3 warns that changes
it calls wire-compatible can still lose data.

Never reuse a number or a name. Old and logged data is still out there, and a reused field number makes it decode as
something else. Reserve the number on deletion, and the name too, so that JSON and text forms keep parsing. The guides
differ on deletion itself: protobuf permits it once the number is reserved, and AIP-180 bars it within a major
version.

Be wary of closed value sets. Whether a new enum value is compatible is disputed. Kubernetes says no, unless clients
already handle unknown values. AIP-180 allows it, with caution for values in responses. proto3 counts it safe on the
wire and able to break code. Kubernetes deprecated its `phase` field because a state enumeration had made change hard.

Say who upgrades first and for how long both live. Backward compatibility means readers upgrade first, forward means
writers do (Confluent). Removal follows an announced deprecation. Stripe keeps the old versions out of its core code:
a response is built at the current version and then walked back, one change module at a time, to the version the
account is pinned to (Leach 2017).

Expect reliance on what you never declared. With enough users, every observable behaviour is depended on by somebody
(Hyrum's Law), including a field's format and how a default is written out. AIP-180 draws the line at changes likely
to break reasonable code, and calls that a judgment.

slick left itself room in the same way. Its first manifest format refused cycles, and recorded that bounded ones might
be allowed later only if every artifact valid by then stayed valid.

- Is every deleted field and value reserved by number and by name?
- Does the change retype, rename or re-default a field? "Wire-compatible" is an answer only if no value is lost on
  parse and no generated code breaks.
- Does a closed value set gain a member, and do existing readers already handle one they do not know?
- Are the direction of compatibility, the upgrade order and the period of coexistence stated?

## 6. Substitution: equality or subsumption

You are deciding what may stand where a type is expected, in a checker, a registry or a type hierarchy. The usual slip
is to check shapes and believe that behaviour has been checked.

Three criteria are in use, and they conflict. Liskov and Zilles (1974) require the identical type. Python's PEP 544
accepts any class whose members match the protocol's in name and type. Liskov and Wing (1994) ask for more: whatever
can be proved of the supertype should hold of the subtype, invariants and history included, with matching signatures
only one condition of several. A stack and a queue can pass each other's signature check, and a program that expects
one will go wrong with the other.

*Equality* is simple to check, leaves the decision to whoever mints the type, and is strict about versions (§3). slick
chose it: types match when their names are the same string, with no hierarchy. A wide type such as plain text is then
legal and buys no checking, so mint the narrowest type that is true. And since slick looks at no behaviour, a provider
who claims a type still owes the case that it behaves as the type says.

We would take *subsumption*, with its rules, where many related types must pass through the same code; the authors do not
settle the choice. Then the relation has to be
transitive, and an attribute that clients may write is never narrowed (PEP 544). A replacement may ask less of its
callers and promise more, never the reverse, and raises no new exception (Meyer 1992; Liskov and Wing 1994). For
polymorphism, hierarchy fits best where the supertype was invented first; where the likeness was noticed later, Liskov
(1987) thought that accepting any type with the needed operations, or passing procedures as arguments, was probably
better than adding a supertype afterwards.

- Is it stated whether the checker goes by identity, by structure or by declared behaviour?
- Under subsumption, is the relation transitive, and is every writable attribute left unnarrowed?
- Under equality, for each type with several providers, what states the behaviour behind it, and who shows that it
  holds?
- Was a supertype fitted over types that already existed?

## 7. Contracts at the boundary, and blame across a language

Something arrived that should not have. The useful question is whose fault it is, and a boundary can be built so that
the answer comes with the error.

Within one language the account is old and clear. A broken precondition is the caller's bug and a broken postcondition
the supplier's, and each condition is checked in one place, never both (Meyer 1992). Meyer would have preconditions
monitored where new or untested clients call a released library. A checker placed between two parties can say which of
them broke the protocol (Armstrong 2003, one work). Where the boundary is one of trust, process or language, the
receiver checks on arrival whatever the sender did.

Across languages the same value can have two domains. JavaScript turns numbers into 64-bit floats, so Kubernetes makes
integers wider than 53 bits strings. slick keeps integers within ±2^53 and refuses duplicate object keys on parse, and
every binding calls the one function that computes identity, since a second version of it could disagree.

For a function, callback or object that crosses and goes wrong later, we have no advice on assigning blame. Findler
and Felleisen (2002) and Wadler and Findler (2009) treat it; we have not studied them, and nothing here rests on them.
Passing plain data avoids the question. Where behaviour has to cross, record that blame for it is unassigned.

- Does each value crossing a language state its domain (integer range, string encoding, unique keys), and is that
  checked on arrival in the receiving language?
- Can every violation at the boundary be pinned on one side by a check that names it?
- Does anything with behaviour cross?

## 8. Lifecycle types: open, invoke, cancel, close

The port has calls that only make sense in some order. Signatures do not say so, and the first adapter to close twice
or cancel late finds out.

We have no rule for typing a lifecycle. Typestate and session types are the lines of work on it, and we have not
studied either. What we can offer is plainer. Write the protocol as its legal sequences, as a state machine, and put a
checker between the parties that names the one who broke it (Armstrong 2003, one work). Be careful about publishing
the state as a closed enum: Kubernetes describes status by conditions, which are observations and leave room for more,
after its `phase` field proved hard to extend. And say what a precondition means when another party can act between
the check and the call. Meyer (1992) left that open, and we know of no settled answer.

- Are the legal sequences written down, with something that names the violator?
- Is a lifecycle state exposed as a closed enum that is likely to gain values?
- Can a cancel or a close arrive between a check and the call it guards, and is it said what happens then?
