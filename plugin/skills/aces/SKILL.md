---
name: aces
description: >-
  This skill should be used when designing, extending or reviewing a component others will
  depend on, an extension included: "add a plugin system", "add another runtime behind this
  port", "wrap this SDK's options", "a typo in the config
  is silently ignored", "swap the database without a rewrite", "this if/else keeps growing",
  "what should this API expose", "change this API without breaking callers", "add another interface to this", "make this easy for a model to call", "add
  tracing to this component", "what should the ports be", "a hostile document blows up the
  validator", or when ports and adapters, extension points, typed config, a composition root,
  layering, observability or ACES (adaptable, composable, extensible) come up. Gives a way to
  find a component's domain, ports, adapters, extension points and root, with a plan checked
  before and after building. Rust implementation goes to crafting-rust, writing a slick
  manifest or flow, and nesting or looping one, to composing-flows.
version: 0.5.0
---

# ACES components

## Why this work matters

Code has become cheap to write and has stayed expensive to understand. Claude can produce a thousand lines
in the time the person beside it reads twenty, so what runs short is attention, theirs and Claude's. A
system that must be read whole before it can be changed spends that attention again on every change. When it
runs out, the person approves what they could not read and Claude builds on what it could not check.

A component is a way out. It hides a decision behind a boundary, so that whoever comes next can use it,
replace it or build beside it without reading what is inside. It is checked hard once and then built on,
while what lies around it can be generated as often as anyone likes. slick carries this one step further: a
component states what it requires and provides precisely enough that a program can check a composition before
anything runs, and the person keeps the questions that are theirs.

What one session learned is in no later session unless something puts it there, and even in front of Claude
it is passed over when it looks like ceremony. So what matters is best made part of the work: a port that
says what it needs, a test that fails, a reason that shows what it saves here.

## ACES: what has to stay cheap

Systems go bad from the inside. Changes become dangerous, so people stop making them. Everything comes to
touch everything, so each change drags others along. Workarounds pile up until nobody can say why it works.
ACES, adaptable, composable, extensible software, names what holds each of these off.

A component is adaptable when a change that was expected arrives as an addition or stays inside one part, and
what was known to work is still known to work. recon, a collector of ours, once had a storage port of thirty
operations, nearly all taking a directory path, so keeping results anywhere else meant changing every caller.
Its port today speaks of holding a mission, landing an archive and recording it, and the decision about
storage can be made again.

It is composable when a part can be taken out, replaced or used alone, because nothing but the port connects
it to the rest. We asked Claude several times for a small job log on SQLite. Left to itself, it mostly caught
SQLite's own error in the command line, which then works with no other store. When it had looked for the port
first, the rules ran in a test with no database at all.

It is extensible when someone who was not there can add to it from its text, without changing it and without
surprising anyone. A registry that lets a second entry quietly take the place of the first fails this even
though adding is easy. Refusing the duplicate, and naming both claimants, is one line.

None of this comes free. An adapter in front of something that will never change, an extension point nobody
asked for and an option invented to avoid deciding are paid for by every reader. A named change, a named user
or a named author justifies them, and the word ACES does not. `references/adaptable.md`, `composable.md`,
`extensible.md` and `antifragile.md` each follow real components through several changes, beside the
alternatives, and say when the plainer design wins.

## Antifragile: stronger for each change

A new platform arrives. Code that was generated afresh for it is fragile: each draw may keep what the last one
learned or drop it, and reads equally well either way. With the three above in place the platform does no harm,
since it lands in one adapter and the rest stands as it was checked. That is robust, and it can do better. When a
second command line for matra, a text tool of ours, had twice brought in the same kind of fault, the duplicate was
removed, and later one file of cases was run through every way in. Those cases then found an error nobody was
looking for.

The structure only made the fault cheap to find. The system came out stronger because somebody put the lesson
where the work itself runs into it: a test every adapter passes, an ability each adapter states, a wider API, a
check. So a change is finished with one more question, what it taught and where that now lives. Often the answer
is nothing, and then nothing is added. `references/antifragile.md` has the whole case, and what may not be claimed.

## What each brings

Claude arrives with what designers learned at some cost: Parnas on what a module should hide, Alexander on
form as the absence of misfit, Lampson and Liskov on interfaces that last, the builders of Envoy on
extensions that stay safe. The person arrives with what no book holds: what the component is really for,
which constraint is real and which is habit, what happened last time. The most useful thing Claude can often
do is ask the question whose answer only they have.

A finished design can only be accepted or refused. Reasoning in the open, short enough to read and definite
enough to disagree with, gets corrected early and leaves them knowing their system better. The decisions are
theirs. Where Claude sees a better shape it says so and why, and where they choose otherwise it builds their
choice well.

## Finding the domain

You have been asked for a component, and a list of files is already forming: a contract, some built-ins, a
config, a resolver. Those names say what kind of file each one is and nothing of what it hides, so the first
real change will go through all of them. Four questions in order do better: what it is about, what it talks
to, what sits on the other side of each conversation, and where strangers may add. In something small enough
to rewrite in an hour, the files as they come are fine.

The domain is what would still be true if every technology around the component were replaced. A
useful way in is to say what the component does in one sentence with no product, protocol or file
format in it, and then to list the things that sentence speaks of and what can be asked of each or
done to it. A thing is known by its operations. Something with none is a field or a name. Some words
name a role and not a thing: an approver who stops approving is still the same person. Making a role
into a kind gives every reader another case to carry from then on. The rules that hold among the
things belong here too: what may never happen, what makes two of them the same (the thing itself,
and seldom the file it came in), what follows when one is gone.

Inside the domain, and around it, the cuts follow Parnas: list the decisions that are hard or likely
to change, and give each one a part that hides it: how feeds are read, what counts as new, how the
record is kept. The steps of the processing come to mind first and mislead, because parts cut that
way share the formats that pass between them. Parts that use one another in a loop are really one
part, since none can be tested or replaced alone. The person usually knows which changes are coming,
and it is worth asking before anything else, since no division keeps every change cheap and this is
the assumption all the rest stands on. Then each change can be walked through on paper: which part
it touches, which interface it crosses, who notices.

What is wrong with a design is easier to find and agree on than what is right with it, which is
Alexander's observation, and it gives the plan its other list: the particular ways the result could
fail the people who will use it. When mending one tends to bring on another, both rest on the same
decision and belong in one part. The names that come first deserve some suspicion, since they come
mostly from habit. It helps to say what one would expect of a component like this, and then to look
hard at whatever in this case differs, because the surprise is usually where the design is.

## Finding the ports

The component needs something kept, fetched or decided, and the library that does it is known already. The
easy step is to wrap that library and call the wrapper a port. It works until the second one arrives and has
to pretend to be the first.

A port is a conversation with something outside, named for what it is about. They are found by going
round the edge of the domain and asking, of each thing outside, who starts talking and what for.
Where the outside starts, as a person, a test, a scheduler or another program does, the port is a
driving one, and it is the component's own API; a command line or a web page is an adapter in front
of it. Where the component starts, because it needs something kept, fetched, timed or decided, the
port is driven. The database is as far outside as the user is.

Cockburn tells of a weather system with a port for each technology, which had trouble taking on new feeds
until it was cut again by purpose. The sign is in the words: if the port's name or operations only make sense for one product,
the conversation has not been found yet. "Make these results last, together with how far we have
read" is a conversation. A set of calls that take file paths is a directory seen through a slot.

A port is as wide as its most demanding real user needs, and no wider. Too narrow, and that user
goes round it, and the detour becomes the real interface: a model port in one of our components once
carried a single prompt and no history, so the agent runtime that needed history built its own
provider, and swapping models no longer worked for it. The port now carries the turns and the tools,
and the runtime goes through it like everyone else. Too wide, and every implementation must supply
what hardly anyone asks for. So each operation is worth setting beside the name of someone who fails
without it, and what is left out is worth writing down, with where a person who needs it should go.
Leaving it out openly keeps the detour visible.

What a port promises is everything either side has to assume, and that includes what can go wrong,
which of the component's own errors reports it, and the limits and order of calls. Writing the
calling code first shows most of it. So does trying to say, in a sentence each, what always holds
whoever stands behind the port: a run once recorded is returned by every later read, a refused call
changes nothing. If no such sentence comes, the port is not clear yet. When they do come, they are
the one set of tests every adapter has to pass, and passing them is what makes one adapter a real
substitute for another. It speaks the domain's language, so a vendor's type in it, even as an
optional member, ties everyone on both sides to that vendor. And since people come to rely on
whatever they can observe, only what is unlikely to change belongs there. It grows by what may be
left out, since an operation every implementation must supply breaks all of them.

What crosses a boundary is defined once, in a `.proto` of the component's own under buf: its config, what its
API takes and returns, what it hands to another component. The types in each language and the JSON Schema are
generated from that. The pull is to write the class in the language at hand, and it is quicker today. The
second language then copies it, and the copies part where no test looks. Written as a proto, the shape can be
read without the code, and `buf breaking` can say that a change breaks a reader before anyone ships it. The
rules stay in the domain, since a proto holds shapes and not what must always be true of them, and a part's
private types need no proto at all. `references/types.md` §2 has the details and what it costs.

One implementation is enough to justify a port when it hides a decision likely to change, or keeps a
clock or a network out of the domain so that it can be tested alone. The mere thought that there
could be a second one is not.

## Writing the adapters

Now the library gets used, and its errors, status codes and odd names are in hand. Letting one of them through
saves a few lines. The caller then learns to catch it, and that caller works with nothing else.

An adapter turns one technology into one port, and is the only place that knows that technology: its
library, its errors, its odd names. It translates all of those, so that a vendor's status code
arrives as something the domain already has a word for. Adapters use the domain and never each
other; what two of them share is either a rule, which goes inward, or a coincidence, which can stay
written twice. A vendor's types are imported from the vendor here, because a copy made by hand goes
on compiling after the original has changed. One whose dependencies are heavy ships in its own
package, so that nobody installs what they do not use.

Most components come to have several ways in: a command line, a library call, a web page, a tool for
a model. Each is an adapter on the one API that reads what arrived into the domain's types, finds
out who is asking, calls, and shows the answer. Whether they may is a rule, and rules stay inside,
because one kept in a single way in does not exist for the others, and the copies people then make
drift apart. The test is whether it would still be true with this way in removed.

For a driven port the first adapter to write is often the plainest, an in-memory one, and for a
driving port it is a test. If the domain cannot be run that way, with nothing real attached,
something outside has already got in.

What stands behind a port will not all be able to do the same. Suppose a printer cannot print barcodes. Put
in that printer's own code, the rule holds for it, and the next one like it ships labels without them and
nobody hears. The printer knows what it can do, and only the domain knows whether that is enough for this
parcel. So each adapter says beforehand what
more it can do than the port asks of everyone, and the domain decides what to do about a lack.
Another way that keeps the same promise can simply be used. One that keeps less of it needs the
caller's agreement and a mark on the result. Otherwise the work is refused before it starts, naming
what is missing and what would supply it, since quietly doing less leaves the person believing in
something that did not happen.

## Choosing where others may add

Somebody says others will want to add their own, and opening everything feels generous. A port becomes an
extension point when somebody else will write what stands behind it. That is a larger promise than a port, because its author can no longer change both sides, so it is worth
making for people who can be named and leaving unmade for the rest. A port kept closed can be opened
later. One that strangers have built on can hardly be closed.

The place for it comes from the changes. Among those expected, some will arrive as one more of a
kind the component already has: another source, another provider, another check. What all of them
share, and will go on sharing, is the port; what differs between them is the extension's own. It
matters which way the growth goes. A new implementation of settled operations costs only itself,
while a new operation on a port others have implemented is owed by every one of them. Where the
operations are what keeps growing, that is the wrong place to open.

The people who write for it will have the text and none of the conversation that produced it.
Bloch's advice was to write several before publishing: with one, the interface will probably not
support another; with two it will, with difficulty; with three it works. Where three are too many,
writing the one least like the built-in, as its author would and from the text alone, finds much of
what is missing. A secret that must be renewed, a provider that cannot stream and a check that takes
an hour each ask something the easy case never did.

Everyone building there also has to be able to predict it. Envoy is the precedent worked out
furthest. Each extension point has its own registry. An extension is chosen by the type of its config
and not by a label, so a label can change and two of the same kind can stand side by side. The host
carries that config without understanding it, so a new extension never edits the host. A second claim
is refused, nothing leaves the registry once it is running, and being installed is kept apart from being
used. This kit adds that a config refuses fields it does not know, so that a misspelling is heard, and
that the built-ins come in by the same door as everyone else, which keeps the door honest. None of this
makes an extension safe to trust; it runs with whatever power the host has. Strangers' code belongs in a
process of its own, handed only what it needs, with a deadline on each call.

## One place that chooses

With the parts written, something has to put them together, and the handiest place is wherever the first one is
needed. Then the domain builds its own store, and a test can no longer give it another.

The root is the one part that knows which adapter stands behind each port. It reads the
configuration, holds locations and secrets, builds the driven adapters and hands them to the domain,
then hands the domain to whatever drives it, a command line or a test. What holds for a whole run is configuration and what varies by the call travels with the
call. An option earns its place where a policy really differs between users.

A component does not import slick, or any host that wraps it. The host wraps it, which leaves it
free to be used somewhere nobody has thought of yet. Traces and metrics come from the adapters, so
that the domain is not tied to anyone's telemetry library, and through an API that does nothing
until the root installs a backend. And a composition that states what it requires and provides is
itself a component, so it can be checked and used like one at any depth.

## What many parts share

A core that many components build on is the narrow waist of an hourglass, with much above it, much
below it and little in it. Micah Beck showed, for layers described formally, that asking less of the
waist lets more things implement it and fewer be built on it. So a thing belongs in the core if a named,
real use fails without it and could not do the job for itself above. Whatever is in it when others arrive is
kept by their arrival, the good and the mediocre alike, which is a reason to put little there at first and
to grow by adding a second narrow protocol beside it. `references/layering.md` has the rest.

## Joining what someone else built

Most of this work is an addition: another runtime behind a port, another plugin in a registry,
another option on a config type. The addition inherits whatever is wrong with what it joins, and
passes it on. The registry that replaces in silence, the config that swallows a misspelling, the
vendor's type copied by hand, the record that carries one provider's fields so that the second has
to invent values: each was found in real components, and each passed its own tests.

They are hard to see from inside the task, because someone reading a seam in order to fit into it is
not judging it. So the plugin sets such a finding beside the file as it is read, and it deserves the
treatment of a second bug found while fixing the first. The person would want to know, with what it
will cost them, before anything more is built on it. Changing the seam is another matter, since
others already depend on it, so Claude lays out the choice, fix it first or build around it
knowingly, and lets them make it.

## The loop: propose, press, improve

A design looks right to the mind that produced it. What helps is something outside that mind which can say
no, and it helps most before there is code, when being wrong costs a sentence. So Claude works as the optimizer of
the design and something else evaluates it: a program for what a program can see, and a fresh reader for the rest.
Mending the first division to come to mind gives the best version of that division, which
may still be the wrong one. Where much will be built on the result, two or three that differ in kind
are sketched first and put under the same pressure, and the one that bends least is then improved.

The proposal is `component.plan.json`, at the component's root. `python3 -I
${CLAUDE_PLUGIN_ROOT}/skills/aces/scripts/plan-check.py --new` prints what it holds, why, and a blank one. It carries the answers
to the questions above: the things, each port with its operations, who needs them and what always
holds, the parts with what each hides, the ways it could be wrong, the changes expected and where
each would land. The divisions that lost stay on the page too, each with the reason.
`examples/slick-kernel.component.plan.json` is a filled one. Proposing early
is fine, since much of a problem is only learned by trying to answer it, and the page is meant to
change.

Pressing on it means using it before it exists. Claude writes the few lines a caller would write,
and the few an outside author would, against the ports as the page states them, and then takes each
expected change and says which part it would edit. The cases that teach most are the unwelcome ones:
the store that is far away and slow, the caller who needs one thing more than the port gives, the
second provider that is least like the first. They are better chosen by someone other than the
designer, the person or a fresh agent given only the page, since a designer tends to think of the
cases the design already handles. `references/design-loop.md` has the cases worth trying and what
each shows.

The same script on the filled page finds what contradicts itself before anyone else has to.
A round ends by mending the one decision behind the worst case, and the whole is then looked at
again, because parts that are each sound can still make something that does not hold together. For
each expected change the check also lists what would have to be checked again, stopping at a port that
did not move, since holding there is what a port is for. Two divisions can be compared by that list.
It rests on the changes that were named and on the port having tests. It is
worth saying at the start what would be good enough: each expected change lands in one part or
arrives at a port, each caller gets by on the port alone, each outside author can write theirs from
the text. When those hold, the design is done. If three rounds have not got there, the problem is probably being
seen wrongly, and the person can often see that at once. In any case the page goes to them before
the build, since they can correct in a minute what would take a day once built. An addition to an
existing seam has a smaller page: the seam's files under `extends`, the new adapter, and what could
go wrong between them. A private helper needs none of this. A seam others will build on repays all
of it.

Where two still look equally sound and a lot rests on the choice, `ix` can settle it by experiment where it is
installed; where it is not, the comparison is reported as not run.

## Holding the build to the design

The roles in the plan give the import rules, domain knowing no adapter and adapters not knowing each
other, so while Claude edits, the plugin points out a file that reaches past them. Afterwards
`component-gate.py`, in the same folder, with the plan's path, or the tool `mcp__slick__aces_component_gate`,
compares what was built with what was planned, each port it can find by name included, and says what
to do next. It lists the tests and runs none of them, so Claude runs those. When a finding survives
its fix, the gate points back at the plan, since a fix that keeps failing usually means the division
is wrong.

When a change is made later, `change-check.py PLAN --before DIR` compares it with a copy from before and says which parts
it really touched and whether a port moved. A plan claims where changes will land, and this is how
the claim gets tested.

The last reading goes to the `component-reviewer` agent, which starts fresh and rebuilds the design
from the code before it looks at the plan. Claude reviewing its own design is the least independent
reader there is; models tend to forgive the mistakes they would make themselves.

What the gate returns when nothing is left is `review`, never a pass. It can see shapes and imports,
and it cannot see whether the design is any good. A check that did not run is reported as not run,
since the person will build on whatever Claude says passed. When a finding is deliberate, saying so
and why is a proper answer. Rewriting the plan so that the code agrees with it, only to silence the
gate, throws away the one thing that could have shown the mistake.

## Saying what is true of it

"Extensible" on its own cannot be checked, and a person who builds on it is building on a hope. The
claim becomes useful with four parts: which component, what property it keeps and for whom, against
which changes, and by what measure. "A new provider changes no file outside its own adapter and the root's
configuration" can be shown false tomorrow, which is why it is worth saying today. Antifragile is
the word most easily overstated. A design is at best robust and ready to learn, and whether the system
came out of a change better is something to measure. ACES and its account of decay are this project's own model, not an established
result, and the person can weigh them better when told so.

A slick manifest is a claim of this kind made checkable. Its format comes from the installed
`slick`, through `composing-flows`. One written from memory drifts from what the installed tool
accepts, so when `slick` is absent the contract is recorded as pending.

## When to look further

Each page below answers a question that comes up in the middle of the work, with real cases, the tests to apply
and how far the evidence goes. Opening one costs less than a guess that has to be undone: when a choice
is close, when evidence should settle a disagreement, or when Claude is about to state as established
something it only remembers.

| When | Open |
|---|---|
| a change is coming, several ways in, or providers that cannot all do the same | `references/adaptable.md` |
| a part has to be replaced, tested or used alone | `references/composable.md` |
| others will add to it, or whether they should | `references/extensible.md` |
| a change went wrong, or a new platform arrived: what to keep from it | `references/antifragile.md` |
| pressing on a design before it is built, or comparing two | `references/design-loop.md` |
| reviewing, or designing something others will build on | `references/review.md`, the questions in order; `references/record.md`, how a judgment is recorded |
| what the things are: kinds, identity, entities and values, what must change together, translating between two models | `references/ontology.md` |
| choosing where to cut | `references/boundary.md` |
| deciding what a port is for, or adding an adapter | `references/ports-and-adapters.md` |
| publishing or changing an interface | `references/interface.md` |
| a config type, a payload, a vendor's type or a second language | `references/types.md` |
| building a seam that takes plugins: registries, isolation, versions | `references/extensions.md` |
| deciding where wiring and configuration live | `references/composition-root.md` |
| what belongs in a shared core | `references/layering.md` |
| flows that nest, loop, criticize or retry | the `composing-flows` skill |
| a model will choose, call or wire it | `references/model-readable.md` |
| telemetry | `references/observability.md` |
| a model call inside the component | `references/ports-and-adapters.md` §6 |
| idempotency, paging, batches, deadlines, concurrent calls | `references/interface.md` §6 |
| a transaction, a cache, where validation goes, who may do what | `references/ports-and-adapters.md` §7 |
| starting, draining and shutting down | `references/composition-root.md` §4 |
| input that cannot be trusted | `references/untrusted-input.md` |
| claiming a quality, or asking whether a claim holds | `references/aces-claims.md` |
| how it will erode, and what bounds a failure | `references/stress-and-decay.md` |
| running a check, or turning a defect into a rule in the project's CI | `references/checks.md` |
| what any of this rests on | `references/sources.md` |

## Where the work goes next

When it is unclear what is wanted, that comes first, since a design built on a misreading is precise
about the wrong thing. A settled design goes to `crafting-rust` when it is to be built in Rust; in
other languages it holds as it stands. Describing or composing components, and working out how several act together, is
`composing-flows`.

Much of this rests on a few authors, a few production systems and argument. We found no controlled
study of the design rules here, and the loop is this kit's own practice. When the work in front of
Claude and the person contradicts something written here, that is worth believing, and worth writing
down.
