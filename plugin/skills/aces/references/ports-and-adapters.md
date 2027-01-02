# Ports, adapters and the hexagonal layout

For deciding what a port is for, adding an adapter, or laying out the files: §1 what a port is, §2 how strict the
inward rule is, §3 the layout, §4 why declaring it is not enough, §5 the check, §6 a model behind a port, §7
transactions, validation, caches and the like, §8 the tests.

The pattern comes from one author, Alistair Cockburn (the 2005 article and a 2020 interview with Garrido de Paz). The
reported cases are a handful, and he says no project he visited had adopted it. One study of fifteen runs (Slater
2025) looked at whether models keep to it. That is enough to take the pattern seriously and too little to call it
proven, so say so where a judgment leans on it.

## 1. What a port is

The library is known and the obvious step is a port around it. Cockburn calls one technology per port usually the main
error, since a port exists so that technologies can be swapped behind it. He defines it as a purposeful conversation
in the form of an API, into which any fitting technology can plug. Find it by asking what the conversation is for.

The database is as much outside as the user interface. Trouble on either side has one cause, business logic tangled up
with something external, so the difference to build on is inside against outside. Ports are described the same way on
every side. What differs is who starts talking: on a driving port the outside calls in, and on a driven one the
application calls out. A test harness is the natural first adapter for the one and an in-memory stand-in for the
other. Cockburn expected the two sorts of adapter to be built alike, and found when he tried that they could not be.

Use cases are best written against this inner boundary, with no technology in them. What the boundary buys is
isolation: people, programs, tests and batch scripts drive the same application, and it can be developed and tested
with no screen and no database there. One driving port can have many adapters, and what stands behind a driven one can
differ in what it can do; `adaptable.md` takes up both.

How many ports to draw is largely taste. One per use case and two in total are both extremes. Cockburn favours two to
four, and saw no particular damage from a wrong number.

How wide to make one matters more. A port narrower than its most demanding planned user needs is bypassed: the adapter
that needs more reaches round it to one technology, and for that user nothing can be swapped any more, though on paper
it still can. matrix, which runs models for us, had a model port that carried one prompt and no message history, tool
descriptions or tool calls. The agent runtime built on pydantic-ai needed those, so it built one model provider for
itself and took none of the others. The repair was to widen the port, which has since been done. Another adapter round
it would have been the same defect again. Lampson's hint for interfaces, "don't hide power" (1983), is the general
form; applying it to ports is our step.

No framework's or provider's type belongs in a port, not even as an optional member, because it ties every adapter and
every consumer to that framework. matrix's port for model runtimes had an optional member that returned pydantic-ai's
own model type, and a second component, the judge in ix, then required it. A port's types are the domain's
(`types.md`). This is our reading of Cockburn's rule that the inside names no outside technology.

## 2. Which rule the hexagon enforces

Someone in a review will say that hexagonal architecture forbids this import, and it helps to know who said so.
Cockburn's article asks that inside code should not leak into the outside part, and brings in dependency inversion
only as related work. Slater takes the pattern from Cockburn and the inward rule from Martin, and makes it a must:
source dependencies point only inward, and the domain has none on the outside. A domain entity that imports a concrete
infrastructure class is the violation.

Both agree that the inside names no outside technology. This kit enforces the must, as our text tool matra does (§5).
Neither rule says how to arrange the code within the hexagon. Garrido calls splitting it into application and domain
layers a matter of domain-driven design, while Slater's test requires such layers.

## 3. The layout

Four places, with dependencies pointing inward. The arrangement is this kit's own practice, put together from the
pieces above and from matra's rules.

| Place | Holds | May reach |
|---|---|---|
| Domain (inside) | the types and rules, and the work itself, which calls the driven ports | its own ports, and no other part of the component; the types the ports speak in reach nothing but each other; a named, minimal set of external libraries, each admitted for a written reason |
| Ports (the edge) | one interface per purposeful conversation, stated in domain types, with its contract | the domain only; never another port, never its own adapters |
| Adapters (outside) | one per technology per port: driving adapters that call in, driven adapters that are called out to | the port it implements and the domain; its own technology, confined to its file |
| Composition root (the top) | the one place that chooses adapters, wires ports and holds configuration (`composition-root.md`) | everything |

Two of these look fussy until they are broken. A port that knows another port has the order of the pipeline written
into its contract, and then no stage can be replaced on its own; the order belongs to the root. And a domain type that
emits traces holds an opinion about its host's runtime, while a port that traces forces that opinion on everyone who
implements it, so telemetry lives in adapters and the root. Both reasons are matra's.

## 4. Why declaring the layout is not enough

The folders have the right names, the tests pass, and the separation may still be gone. Cockburn describes a layer
that was promised to stay free of logic, with nothing to detect a breach, and was cluttered a few years later. His
remedy is to put every function behind an API, so that regression tests can notice the leak.

Models breach it too. Slater told three of them, with the word MUST, to keep infrastructure out of the domain, five
runs each. The small one imported it in four of five, and in one of those folded the whole architecture into a single
script. Of the two larger, one kept the boundary every time and the other broke it once, by importing `time`, which
the author judged minor. He proposes that generated code pass an automated architecture check before it counts as a
scaffold. It is one pilot, and the small model's limited capacity may explain the result.

The usual scores can hide it, as we read the same study: the small model imitated a requested cache with a sleep, and its
maintainability score came out higher because the code was short.

Every detector sees a part. An import check sees what is declared and not what is used, and an isolated run sees what
was exercised. Neither Cockburn nor Slater tested whether detection really keeps a boundary in place. Studies of eroding
systems do propose checking at or near the change, beside a periodic measurement (Ali et al. 2018; Nayebi et al. 2019;
Li et al. 2022), and a style stated as a constraint at least makes its violations more obvious (Perry and Wolf 1992).

## 5. The layer check

The layout is agreed and has to stay true while the code changes. A program can read every import each time, which is
much to ask of a reviewer. matra shows what that looks like. It is one Rust crate with a domain file, four port
modules, one adapter file per technology, pure modules for metrics and extraction, and a root in the library with a
command line above it. Its eight rules are its own:

1. the domain file depends on the standard library and two named crates; changing that set takes a written decision;
2. a port module imports only the domain and the standard library;
3. no port module imports another;
4. one file imports the native language-processing crate and hands none of its types out, and likewise for the
   embedding crates;
5. the pure modules reach nothing in the crate but the domain and the stop-word list;
6. the build with no default features compiles, a mechanical stand-in for features only
   adding and the core standing alone;
7. the command line reaches only the public surface, never a port or an adapter, because a second place that chose
   adapters would drift from the first;
8. no tracing in the domain or the ports.

The compiler checks the sixth. The other seven are pattern rules run over every source file, each with its reason in
its message and with at least one example that breaks it and one that keeps it. The scan fails on any finding, and it
also fails when a rule points at a file that has moved, when an example is missing, or when some file was not read.
Review still reads for what an import cannot show: a path made by a macro, a re-export under another name, a trait
whose shape leaks an adapter.

To do the same elsewhere, which is our practice derived from matra's:

1. Write the layer map before the code: for each place in §3, which files it holds, what it may reach and why. Start
   from the domain and the ports.
2. Name every file the check must read. A clean scan is evidence only when its coverage is reported and complete.
3. Run it where the change is made and again at submission. Fail on a finding, and fail louder on a rule that matches
   nothing.
4. Keep a violating and a conforming example per rule, so that the rule is tested before it judges code.
5. For generated code, make the result part of the acceptance evidence, beside the tests.
6. Write down what the check cannot see, and leave that to review.

`layer-check.py` does the import part from a JSON map, for Rust, Python or TypeScript; `checks.md` has the command
line and the exit codes, and `--help` the map format. Per layer it takes the files and the roots they may reach, with
optional forbidden names and rules that only one file may import a thing. It resolves relative paths against each
file's place. What a layer may reach is not checked inside Rust's `#[cfg(test)]` modules, while forbidden names and
single importers are. It reports coverage, and it exits 2, not 0, when a glob matches nothing or a file belongs to no
layer, since a file no layer claims is judged by nothing. Two real maps are in `examples/`, slick's and matra's.

On matra it read all 31 files and agreed with matra's own scanner that nothing was wrong, and in a copy with six
planted violations it named all six. For Python it has been tried only on a scratch example, not on a real component.
Its docstring lists what it cannot see.

## 6. A stochastic provider behind a port

A model call goes behind a port like anything else, as it does in several tools of ours, and a trial runner can swap a
live model for an agent session or a mock by configuration. What is easily missed is that this provider can answer
fluently and be wrong, and the port's text says nothing about it. Only two of the works behind this section, Ashby
(1956) and Sculley et al. (2015), take a probabilistic part as their subject, so carrying the others over to a model
is our inference.

Start with what the port promises. Write it so that an output can be classed as an error or not, and name the
operations that are expected never to raise (Armstrong 2003). Where a request falls outside the promise, the answer is
a failure or a refusal with its reason, never a plausible default, and a refusal is kept apart from a message that was
not received (Smith 1980). Let no argument for correctness rest on which permitted output turns up, on the model
choosing fairly, or on an exact number of steps. If some property of the choice is needed, write it down as an
assumption.

Then bound what it can do. Check the action and its effects and not how the model decided, with limits broad enough
not to fire for nothing and a named person or part that responds when they do (Bainbridge 1983, on automation;
Sculley et al. 2015 say it of models). When it fails, the failure reaches whoever assigned the work, over an explicit link, and that
party decides what follows. A fallback to something simpler announces itself to whoever must notice that an ability
was lost.

Last, look at who uses the output. Declare every consumer, and let each value carry its kind and the model that
produced it (Sculley et al. 2015). Program logic should branch on a declaration attached to the output, such as a type
or a label, and not on an interpretation of its content. Thresholds on the output are checked again when the model or
its world changes, and the part is judged on some observation that it does not itself shape.

None of these works says how a promise should state a frequency, what error rate a composition may accept, or how to
bound free text. Settle those with the person for the case at hand, and write down what was assumed.

## 7. Transactions, validation, caches and several adapters

This section is common practice, written from general knowledge and not traced to a source.

- **Two writes that must both happen.** First ask whether they are one operation. "Record the run and move the cursor"
  can be a single call on the port, and then the adapter makes it atomic however its technology does. That settles
  most cases and keeps transactions out of the domain. Where the domain has to decide between the reads and the
  writes, the port can offer a unit of work, opened and closed by the domain, which says nothing of databases. When
  the work spans two ports over one store, the unit of work hands out both, or the two were one port all along.
  Nothing slow or far away is called while one is open. A transaction handle in a domain signature is a technology in
  the port.
- **A write and a message.** Two technologies share no transaction. Write the message beside the data in one store and
  send it afterwards, which is called an outbox. It may be sent twice, so the receiver has to bear that. Where several
  outside systems each take a step, every step needs one that undoes it, and someone who decides when to (a *saga*,
  with *compensating transactions*).
- **Where validation goes.** A driving adapter checks form: is this a date, is the field there. It turns what arrived
  into the domain's types, or refuses, and nothing further in sees raw input (often called *parse, don't validate*).
  The domain checks its own rules, such as an end that may not come before its start, because every way in must meet
  the same ones. A rule that lives only in the web handler does not exist for the command line.
- **A rule that needs what is stored**, such as a name nobody else has or a balance that may not go below zero, cannot
  be settled by looking first and writing after, since another caller may come between. The port offers it as one
  operation, the store enforces it, and the adapter turns the technology's refusal into the domain's own error.
- **Who may do what.** The driving adapter finds out who is asking (*authentication*), because that depends on the way
  in. Whether they may (*authorization*) is a rule of the domain, for the same reason as above: every way in must meet
  it. The caller's identity travels with the call. If the component uses its own credentials on someone's behalf, it
  checks first that they could have asked for it, or it lends its power to whoever asks (the *confused deputy*).
- **Secrets** reach an adapter from the root, as something it can ask for again, since they get renewed. They stay out
  of errors, logs and anything printed.
- **A cache** is an adapter that wraps another behind the same port, so the domain does not know of it. Its behaviour
  does show, though: how stale an answer may be belongs in what the port promises, and the adapter has a largest size
  and a way to be told that something changed. Where the answer depends on who asks, so does the key.
- **Several adapters behind one port.** Retry (with growing, uneven waits and a limit, or it adds to the overload it
  meets), a fallback and measuring also fit as wrappers (decorators), and a set that asks each in turn fits as a
  composite. Each passes the port's tests like any other. The root does the stacking, where the order can be read: a
  retry outside a cache differs from one inside it.
- **Stand-ins by their names.** A working in-memory adapter that passes the port's tests is a *fake*. A *mock* is told
  beforehand which calls to expect, which ties a test to how the domain does its work. Cockburn says mock for both.
  What is wanted here is the fake.

Tests:

- **HT14.** Which writes must happen together, and which single operation or unit of work says so?
- **HT15.** Does a second way in, a test say, meet the same rules without the first one's adapter?
- How stale may an answer be, and does the port say so?

## 8. Tests

Other pages refer to the numbered ones by number. HT14 and HT15 are in §7.

What the ports are:

- **HT5.** Is any port defined by one technology and not by the purpose of its conversation?
- **HT10.** Were the driving and driven roles assigned after the ports were found by purpose, or read off a picture
  with the user on top and the database at the bottom?
- **HT11.** Is the database outside, behind a port, in the same way as the user interface, with no database code
  inside?
- **HT4.** For each port, can a second technology or a stand-in be added by writing a new adapter, with no edit inside
  and no change to the conversation?
- **Power.** For each port, who is its richest planned user, and what does that conversation need? For a model port
  inside an agent loop that is earlier turns, tool descriptions, and tool calls in the reply. Can that user be served
  through the port alone, or does an adapter reach round it?
- **No framework type in a port.** Does any port's signature, required or optional, name a framework's or one
  provider's type? The layer check sees the import when the port's module is mapped as domain.

Whether the inside is clean:

- **HT1.** Does any domain module import a concrete infrastructure class or an outside library?
- **HT9.** Does any inside module import a concrete class, factory or implementation from the adapter side, even one
  it does not call?
- **HT3.** Can the application run, and each function be exercised, with a test harness on its driving ports and
  in-memory stand-ins on its driven ports, no screen and no database present?
- Is every function reachable through an API, with the regression tests running through it and not through the screen?
- When a requirement brings in an outside technology, caching say, does its import stay out of the domain, behind an
  interface the domain defines?
- Is each stand-in an adapter behind a port, swappable for the real technology, or does it replace logic the
  requirement asks for?

Whether it is kept:

- Does the import check run over every module inside the boundary, and not the domain alone?
- Before generated code was accepted as a scaffold, did it pass an automated architecture check over its imports?
- Does the acceptance evidence for a generated design include that result, and not only passing tests or a
  maintainability score?
- **Layer map.** Is there a layer map, a set of files to scan with coverage reported, an example pair per rule, and a
  written list of what the check cannot see?
- **No second wiring.** Does any file outside the composition root name an adapter?

Whether a structure of this kind makes a component easier for a model to adapt, extend or compose is untested, so do
not claim it from these answers.
