# Adaptable: the change arrives in one place

Contents: the idea · why now · what it means in different settings · what it makes possible · one component followed through
four changes · the shape · why rules stay out of the edges · when the ways in differ · when the things behind a port
differ · what to do when one cannot · adding one more · weaker and stronger code · when the plainer design wins · tests

The exact form of the claim, its conditions and its tests are in `aces-claims.md`. The case against logic in the edges is
Cockburn's. The part on differing abilities rests on three protocol specifications and our own components; we found no study
that compares the designs. Where nobody is named, the reasoning is ours and has not been measured. The components the examples
come from are ours too: matra measures text, recon collects sources, matrix runs agents and models, ix runs experiments on them.

## The idea

A component is adaptable when a change that was expected stays in the part that hides it, or arrives as an addition, and
what was already known to work is still known to work. The second half is the one that matters most. Almost any code can be
changed. What differs is how much has to be believed again afterwards.

## Why it matters more now

When writing was the slow part, a badly placed decision cost a rewrite. Now the rewrite takes minutes, and that makes it
tempting to skip the boundary and generate the thing again whenever the world moves. But each generation is a fresh draw. It may
keep the odd case somebody found last month, or drop it, and nothing in the new text says which. So the
whole has to be checked again by someone, and the checking was always the expensive part.

A stable core turns that round. It is written once, checked hard, and then left alone while adapters are written and
thrown away around it. An adapter can be generated freely, because its port says what it must do and the port's tests say whether it does.
The design costs more at the start and is a bet: it pays if the changes that were named are the ones that come, and if the
boundary really holds. We have not measured the payoff.

## What it means in different settings

| Setting | The change that comes | What should not notice |
|---|---|---|
| a library | another store, format or provider | its callers |
| a tool people and models both use | another way in: a web page, a tool for a model, a scheduled job | the rules |
| something built on a model | the next model, which can do more or less than the last | the work being asked for |
| a long-lived service | a dependency that is withdrawn | the data, and whoever reads it |
| a component slick checks | a new version of one member | every flow whose stated needs are still met |

## What it makes possible

Several interfaces on one core, so that a person, a program and a model get the same answer. Providers that differ, with
the lack of an ability stated and handled in the open. A core that no longer has to be read before something is added beside it. And
comparison: two providers behind one port can be tried on the same cases.

## One component, followed through four changes

Claude was asked several times for a small component that prints parcel labels on two printers, of which one takes only text.
Parcels over 30 kg must carry a warning. All nine builds behaved correctly, and they differed in where one fact
lived. Without this skill, all three put "this printer cannot print barcodes" inside the adapter for that printer. With it, all six had
each printer state `prints_barcodes` and let the core decide. The builds are real. What follows was walked on
paper from that code, and nobody has run it.

| The change | The fact sits in one adapter | The printer states it, the core decides | Generated again each time |
|---|---|---|---|
| A third printer, also without barcodes | The new adapter's author has to know to repeat the rule. If not, it prints a label with no barcode and says nothing | One adapter, with `prints_barcodes` false. The core already handles it | Everything, and the rule may or may not come back |
| A model can ask for labels | One adapter in front of the API, if no rule was left in the command line | The same | Everything |
| The weight limit moves | One line in the core | One line in the core | Everything |
| Labels must carry a colour band | Each adapter decides for itself what to do without colour | Another ability, and one decision about its lack | Everything |
| **To check again after all four** | each adapter against each rule, by reading | the new adapters, and the two rules that changed | the whole component, four times |

The second row is there because the two designs come out the same. A boundary in the wrong place for a change buys nothing.
The third row too: a rule that changes is meant to cost one line wherever it lives.

## The shape

```text
 command line ─┐                        ┌─ provider A   can: tools, streaming
 library call ─┤   one API    domain    ├─ provider B   can: tools
 HTTP         ─┼─▶ (driving) ─ rules ─▶ ┤
 MCP tool     ─┤                (driven)├─ provider C   can: neither
 test         ─┘                        └─ in-memory
   reads, asks,                            says what it can do,
   calls, shows                            does it, translates errors
```

It is the hourglass at the size of one component: many ways in, many ways out, and a small API and a few
ports between them (`layering.md`). With five ways in and four providers, each new one costs one adapter.
If each way in knew the providers, each new one would have to be tried with all those opposite.

Two real ones:

- **matra.** The library is the API. The Rust program and the Python `matra` command are launchers of a few
  lines that call one command-line module, which may use only the library's public surface. Python callers
  go through a binding that turns each of the library's errors into a Python class; the match has no
  catch-all, so a new error does not compile until someone gives it a class.
- **recon.** The command line calls the same session object a Python caller opens. Long work
  reports events as data: the terminal prints each one, `--json` stays quiet and prints the finished
  document. Ctrl-C does not reach into the work. The adapter turns the signal into a call on
  `StreamStop`, which any caller can make from any thread.

## Why rules stay out of the edges

- **A rule in one way in does not exist for the others.** Whoever arrives by another door is not
  held to it, and nobody is told. For a rule about who may do what, that is a hole.
- **Then it is copied, and the copies part.** matra's Python command was once a second
  implementation. It took only `.md` as markdown, passed unstripped markdown to the extractors and ignored
  a setting the Rust program honoured. Later the library, the Python module and the command line
  were each found deciding things the others did not.
- **It cannot be tested or reused without the technology.** Cockburn's article names what logic in the user interface
  blocks: automated tests, batch use, and another program driving it. He finds the same
  error on the database side (Cockburn 2005).
- **A promise does not hold it out.** A layer said to be free of logic, with nothing to notice
  a breach, is cluttered within years (Cockburn 2005). What helps is that every function can be reached
  through the API, so a test there shows when one cannot.
- **On the way out it hides a decision.** An adapter that retries with a cheaper model, drops a
  field the provider refuses or treats "not found" as "empty" has decided something the domain would
  want to know about.
- **It costs reading.** With the rules in one place, a person or Claude reads the domain and knows
  what the component does. Otherwise every edge has to be read before any claim about it is safe.

**Telling a rule from a detail of the edge.** Ask whether it would still be true if this way in were removed.

| In the edge | Inside |
|---|---|
| parsing flags, a body, a tool's arguments; `--amend` and `--reason` only make sense together | a changed experiment cannot be registered again without a reason |
| colour, tables, a progress bar, a status code, an exit code | which error it is, and what fixes it |
| finding out who is asking | whether they may |
| turning a vendor's 429 into `Busy(retry_after)` | whether to wait, give up or use another |
| which flag sets a default, and where a config file lives | what the value means and which values are allowed |

The first row is ix. Its command line checks that the two flags come together, which is syntax: in the library it is
one argument, `amend="<why>"`, and the mistake cannot be made. The refusal itself is in
the library, as `RegistrationConflictError`; the command line shows it as exit 7. A check in an adapter is
not wrong in itself.

## When the ways in differ

A terminal can ask a question. A scheduled job cannot, an HTTP request can only be sent again, and a model has to be told in text. The
domain should not know which it is talking to, so it never asks `if terminal`. Three
things let it stay ignorant. They are common practice, and no study stands behind them.

- **A question is a result.** The operation returns or raises "needs a reason", with what is needed, and can be called
  again with the answer. The terminal prompts or names the flag, HTTP answers 409, a model reads
  the remedy. Registration in ix works this way. Where a question really must come in the middle of
  the work, it is a driven port, `Confirm`, and a job that has nobody to ask gets an adapter that says so.
- **Progress is data.** Events go to whoever listens, and each edge shows them as it can, or not at all. The
  result is complete without them.
- **Stopping is a call.** Ctrl-C, a closed connection and a cancel button all become the same one.

The edges need not offer the same things. A command line may leave out an operation that takes a function,
and a tool for a model may offer three of twelve. What they share they must do alike, and what one leaves
out is worth writing where its users look. An operation only one edge can reach is the
thing to look into, since it usually means the API is missing it.

## When the things behind a port differ

Three poor answers are common. A port with only what all of them can do hides what the
best user needs (`ports-and-adapters.md` §1). One with everything makes the others
lie or throw. `if provider == "x"` in the domain puts the names back inside. What works is a small port that all
of them keep, and a statement by each of what more it can do:

- **The adapter says what it can do, as data, before anything starts.** In matrix an agent runtime's config answers
  `capabilities()`: does a session load skills from its folder, can its tools write files. Each answer may
  be yes, no or "does not say", and it names the config key that decides it. It is asked of the config,
  because what a provider can do depends on how it is set up.
- **The names are abilities, never products.** "Can write files" can be answered by a provider nobody has met.
- **Silence means no.** LSP reads a missing capability as an absent one. MCP forbids relying on one that was not
  declared. matrix keeps "does not say" apart from "no", so that the caller can tell a person which it was.
- **Something more to call is a protocol of its own,** checked with `isinstance`, with its absence
  given a meaning (`composable.md`, the optional member).

Declared abilities can be wrong, so the tests every adapter passes also try each one it claims.
How finely to cut abilities is a judgment. Our habit is to cut one when a caller first branches on it.

## What to do when one cannot

**The adapter says; the domain decides.** Whether less is good enough is a rule, and depends on what the caller wanted.

| What is missing | What follows | Example |
|---|---|---|
| something whose absence changes no result | go on | no progress bar; no warnings to show |
| one way, and another keeps the same promise | use the other | a provider without batches is called once for each item |
| the promise can only be kept in part | only if the caller agreed beforehand, and the result says what was done | a shorter context; an estimate for a count |
| the thing asked for | refuse before starting: name what is missing and what would supply it | skills under test, on a runtime that loads none |

The last is what ix does with matrix's answer: the experiment is invalid before it costs
anything, and the message names the key to change. The third is the one that goes wrong quietly. A fallback nobody
was told of looks like success, and is found out later by someone who built on it.

An agreed fallback is written down as an order: first choice, second, or refuse. It belongs to the caller's request
or the root's configuration, and the result carries which was used, so that two results can be compared.

**How three protocols answered it.** A specification shows what was chosen, and not that it works best.

- **LSP 3.17** exchanges capabilities once, at the start, and ignores the ones it does not know, so that new ones can be added.
- **MCP** did the same until its 2026-07-28 version, which drops the opening exchange: every request carries the
  client's capabilities. A server that needs one not listed must refuse, with an error that lists what is missing.
  Once the two sides share no session, there is nowhere else to keep the answer.
- **HTTP** lets a server that has nothing acceptable either refuse with 406 or send something anyway, and
  says that the client may not be able to use it (RFC 9110 §12.4.1). That is the third row, left to the server.

Claude's own surroundings do it too, by their documentation at the end of 2026. A Claude Code mod takes its
elements from the surface that is drawing (terminal, desktop, editor, phone) and does not draw for one of them. A published
page asks `claude.use("db")` and gets `null` where the viewer cannot have it, whatever the
reason, and is expected to work without.

## Adding one more

- **A way in.** Write the adapter against the API as it is. If it needs something the API lacks, the API
  was missing it and every other way in gains. If it needs to copy something from the command line, that was a rule.
- **A way out.** Write the adapter and its statement of abilities, and run the port's tests. If the domain has to change,
  ask whether the port was speaking the first provider's language.
- **A new ability.** It starts as "does not say" for everyone. Those already there keep working untouched.

## Weaker and stronger code

### A port that is a directory, and a port that is a conversation (recon)

```python
# weaker: three of thirty operations
class ArchiveStore(Protocol):
    def create(self, mission_dir: Path, archive_id: str) -> Path: ...
    def write_table(self, archive: Path, output: str, rows: Rows) -> None: ...
    def mark_complete(self, archive: Path) -> None: ...

# stronger
class ArchiveStore(Protocol):
    def begin(self, mission: str, archive_id: str) -> Landed: ...

class Landed(Protocol):                     # one archive being written, wherever it is
    def write(self, output: str, rows: Rows) -> None: ...
    def complete(self) -> None: ...
```

Both keep archives on disk today. In the first, every caller holds a `Path`, can open it, join to it and hand it on, and
so depends on archives being directories. In the second they hold something that can be written to and completed. Where
it is has become one part's business, and a store in a database could stand there without a caller being edited.

**Ask:** could something that is not this technology honestly stand here?

### A port too narrow for its main user (matrix)

```python
# weaker
class ModelRequest(BaseModel):
    prompt: str
    system: str | None = None

# stronger
class ModelRequest(BaseModel):
    turns: tuple[Turn, ...]
    tools: tuple[ToolSpec, ...] = ()

    @classmethod
    def from_prompt(cls, prompt: str, *, system: str | None = None) -> ModelRequest: ...
```

The first looks like the more disciplined design, because it is smaller. The agent runtime needed a
conversation and tools, so it went round the port and built one provider itself, and from then on that
runtime could not change models. The stronger one is as wide as that user needs and keeps the easy case easy
with `from_prompt`. What a runtime cannot carry it refuses and never drops.

**Ask:** who needs the most from this, and can they do their work through it?

### A part named for its file, and a part named for its decision (builds by Claude)

```text
weaker      contract · builtins · config · resolver
stronger    what source authors rely on · what counts as new and when it is remembered
            · how feeds are read · how the record is kept · how mail is sent · which of these run
```

The first list would fit any component, which is the trouble with it. Ask it where "keep the record
somewhere else" goes and there is no answer. The second gives one part for each thing that may change.

**Ask:** what does this part know that nobody else has to?

### A rule kept in one way in (matra)

```python
# weaker: the Python command line, deciding for itself
if path.suffix == ".md":
    result = v.analyze_markdown(text)
else:
    result = v.analyze(text)
```
```rust
// at the same time, the library that the Rust program calls
Some("md" | "markdown") => Format::Markdown,
```
```rust
// stronger, as it is now: the binding hands the arguments to the one command line there is
let code = crate::cli::run(args, &mut out, &mut err);
```

`notes.markdown` was markdown from one and plain text from the other. Neither copy was wrong by its own
tests. What sort of file this is belongs to the library, and there is now nowhere else to decide it.

**Ask:** with this way in removed, would the rule still be true?

### An adapter that does less and says nothing (sketch)

```python
# weaker
class HostedModel:
    def answer(self, turns, tools):
        if not self._has_tools:
            tools = ()
        ...

# stronger
class HostedModel:
    def can(self) -> frozenset[str]:
        return frozenset({"tools"}) if self._has_tools else frozenset()

# in the domain, before the run
if missing := task.needs - model.can():
    raise CannotRun(missing, fix="choose a model that can do these, or a task without them")
```

With the weaker one the run succeeds, and someone reads the result as what the model did with its tools.
The stronger adapter states a fact. What to do about it is decided where the task is known.

**Ask:** who finds out that less was done, and when?

## When the plainer design wins

An adapter in front of something that will not change is read by everyone and used by nobody. Something small, private and easily
replaced can simply be generated again, since checking it whole is cheap. And a decision passed on to the caller as an
option is not adaptability:

### An option in place of a decision (sketch)

```python
# weaker
def save(run, *, fsync=None, retries=None, strict=False, legacy_ids=False): ...

# stronger
def save(run): ...    # durable when it returns; raises StoreError if it cannot be
```

Each option is a decision handed to a caller who knows less about it. It also cannot be withdrawn, and
every combination is now promised.

**Ask:** do real callers differ here, or did we not want to choose?

## Tests

The ids are the ones `review.md` uses.

- **TW1.** Do the same cases, run through the API and through each way in, give the same results and the same kinds of error?
  matra pins one file of cases for Rust, the command line and Python.
- Does each way in import the public API and nothing behind it? `layer-check.py` checks it from the layer map.
- Can every operation be called with no terminal, server or model present? (Cockburn 2005)
- **TW4.** Take away one way in on paper. Does any rule go with it? None should.
- Is any provider, product or surface named in the domain? (Cockburn 2005)
- **TW6.** Run the domain with a stand-in that lacks each ability in turn. Does it do what the table in "What to do when one
  cannot" says, and does a refusal come before any work?
- Where a fallback was used, does the result say so?

A test of sameness finds a copy after it has drifted. matra removed the second implementation, and kept the
test for what has to be written twice.
