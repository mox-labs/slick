# Designing the interface

For the moment when a port, a module or a component's API is about to be published, or when one that others already
call has to change. §1 is what to state and what to withhold, §2 how to change it later, §3 how others extend it, §4
how to keep it honest, §5 where the rules pull against each other, §6 what ordinary callers run into, §7 the tests.

Most of this is experienced designers arguing from their own systems, and the measured evidence is thin. Myers and
Stylos (2016) found only a few empirical studies of API design patterns, and some recommendations that proved wrong:
the factory pattern makes an API significantly harder to use. So the rules help judgment and do not replace it.
Improving one quality usually costs another, and the thing to do is to give one up knowingly and say how the loss is
made good.

## 1. What an interface is, and what it states

A signature is written, it compiles, and it feels as if the interface is done. What a caller relies on is mostly not
in it. Britton, Parker and Parnas (1981) define an interface as everything each side must assume about the other to
show that its own program is correct: the meaning and limits of what is exchanged, the order of events, and what
happens when something undesired does. Lampson (1983) repeats the definition and adds that defining interfaces is the
most important part of system design and usually the hardest. Both statements come from one line of work, not from
several that agree.

By signatures alone a stack could stand in for a queue (Liskov and Wing 1994). So before one provider can replace
another, the behaviour has to be written down. Meyer (1992) writes it as what the caller must ensure, what the routine
then ensures, and what always holds, with no condition hidden in the code. We read this as applying
to any check on names and types, such as a Python protocol's: passing it need not show that one can replace the other. Failures belong to the same statement: Henning (2009) counts
behaviour on error as much a part of the contract as behaviour on success, and Google's AIP-193 gives each error an
identity a program can read, so that nobody has to parse the message.

What is left out matters as much. Callers should depend only on what is stated, and the implementation should not
show: no storage format, no algorithm choice, no copy of the database schema. Eight of the works we read, by different
authors, come to that much. Parnas (1972) goes further and would reveal as little as possible, so that the inside
stays free to vary. He counted it an error in his own design that one module promised the order of its results, since
that ruled out systems which could otherwise have been built behind the same definition. Lampson names what this
costs. Keeping secrets makes change easier but not design, it gives up the speed that extra assumptions would buy, and
it can hide power that a caller needs. His answer is to conceal the undesirable properties and not the desirable ones.
Nobody we read says how to decide when the two rules disagree, so our habit is to take the case to the most demanding
real caller (`ports-and-adapters.md` §1).

Keep it small, but sufficient. What is added can never be taken away, so when in doubt leave it out (Bloch 2006). An
interface that does too much will probably be large and slow, which matters most where it is heavily used, and it
should never promise more than its implementer knows how to deliver (Lampson 1983). Each member is also one more that
every implementer has to write. The opposite fault is real too. A function placed in a shared layer may be paid for by
callers who do not need it, and a generic interface gives up efficiency to gain room to evolve (Fielding 2000).

A pull worth noticing is the option added because nobody wanted to choose. Henning's rule is that a general-purpose
API should be free of policy and a special-purpose one rich in it, and that making things configurable out of fear of
deciding only moves the work to the caller. Where the callers and their context are known, decide for them. Where they
are not, supply the mechanism and leave the policy to them. `composition-root.md` has the configuration side.

All this is judged from the caller's end, and before it is fixed. Write the calling code and its documentation against
the draft first. In one study of one API, expert review and watching people use it found mostly different problems, so
neither stands in for the other. The level of abstraction should fit the callers as well, though that rests on a
single lab case (Clarke 2004).

## 2. What makes it durable

The interface has users, and something has to change. The trap is to ask only whether the documentation still holds.
Given enough users, every observable behaviour will be depended on by somebody, which is known as Hyrum's Law.
Google's AIP-180 draws the line at changes likely to break reasonable code, and calls that a judgment. Callers also
come to depend on a reasonable cost, which is usually documented nowhere (Lampson 1983). And a flaw that stays is paid
for on every call: the wrapper that hides it gets written thousands of times, where getting the API right is done once
(Henning 2009).

Published interfaces therefore grow by addition. The details are the practice of a few large organizations, and not
proven law:

| The change | When it is safe | Who says so |
|---|---|---|
| add a field or an operation for callers | code that knows nothing of it is treated as before: not required, a default that matches the old behaviour, old fields still filled in | AIP-180, Confluent, Kubernetes |
| remove, rename or retype | not within a major version, even where the bytes stay compatible, because generated code breaks | AIP-180 |
| delete a protobuf field | the bytes allow it, if the number is reserved and never reused; reserve the name too | the protobuf guide |
| add an enum value | disputed. Kubernetes: only once clients already handle unknown values. AIP-180: freely where the enum appears only in requests, with caution in responses | as named |
| remove something at last | a visible release has carried the deprecation, and a stated period has passed | SemVer, AIP-185 |

Whether a change is safe also depends on who updates first. Backward compatible means consumers can upgrade first,
forward compatible that producers can (Confluent). Clients and servers are never updated at the same moment, and one
of them may be rolled back, so say which order is expected. Before an incompatible change, put something in the way: a
design review, a major version, a gate.

Old versions need not fill the core. Kubernetes converts every version through one internal form, and Stripe walks
each response back through small modules, one per change, to the version the caller is pinned to. Lampson's form of it
is a compatibility package that keeps the old interface on top of the new system. Which versioning scheme to choose is
open: these organizations disagree, and we found no criterion that settles it.

It is tempting to be lenient about what is received and to call that room for growth. RFC 9413 warns that tolerated
errors become expected ones, and would have the rules for new elements and for malformed input specified at the start.
Its advice is for systems whose implementations can be updated in reasonable time; elsewhere some tolerance may be
unavoidable, at a risk.

Best of all is a change that never reaches the interface. Parnas, Clements and Weiss (1985) match the ease of a change
to its likelihood: likely changes touch no interface, and only very unlikely ones touch one that is widely used.
Identifiers are where this slips. Liedtke's kernel (1995) handed out ids whose bits depended on the processor, and we
read that as the reason the next version could not simply take the place of the first.

## 3. Extending without touching what sits behind

Another provider is to go behind the interface. Callers are spared only if the newcomer really keeps the same
statement. It may ask less of its caller and deliver more, never the reverse, and it raises no error the original did
not (Meyer 1992; Liskov and Wing 1994). Where objects are shared and can be changed, Liskov and Wing add that what
held over time must go on holding: a set that can shrink cannot replace one whose users rely on it only growing.

How far a family can grow is limited in advance, by how its base was written and by the language, because whoever specifies it has to anticipate
what its members will vary in. A new operation on the base is owed by every implementation there is. Adding new cases
and adding new operations, both without touching existing code, is the Expression Problem; in 1998 Wadler knew of no
widely used language that solved it with separate compilation and static typing. Traits, type classes and object
algebras have eased it since, as is commonly held, and the question of which way growth is cheap remains. Decide which
of the two is expected and shape for that one.

Some things will not fit in one component's interface at all. Failure handling, copying across remote calls and
synchronization cut across several (Kiczales et al. 1997), and we read that as a limit on what a contract per routine
can hold. Say where such a concern is handled, or it will be combined by hand in each place.

When others write what goes behind, the host usually defines the kind, under a prefix it owns, with someone to settle
name conflicts, as the Python entry-point specification and pluggy have it. MCP does it the other way: the protocol
fixes the kinds and the two sides negotiate what each can do. To let such a contract grow, pluggy allows an
implementation to accept fewer arguments than the specification lists, and a default that does nothing lets the host
call a hook without asking whether it exists. On our reading, adding a new surface differs from changing an old one,
and the second deserves the tighter gate.

Trust the seam after several have been written against it. Bloch's count is that with one plug-in the interface
probably will not support another, with two it will with difficulty, and with three it works. We count
independent implementations only, since test doubles by the port's author share the author's assumptions. Design a class for inheritance
or prohibit it.

As we read the plugin systems, none of this says whether a plugin may be trusted. That rests on what the host puts around it, such as grants,
consent, isolation or observation. MCP's specification says itself that it cannot enforce its security principles at
the protocol level.

## 4. Keeping it honest

The statement exists and the code passes its type checks, and it is easy to take one for evidence of the other. Every
check sees a part. A type checker sees names and types, a check at registration sees a signature, an import check sees
declared imports and not what is used. We found nothing that checks behaviour when a plugin is added, so what this kit
relies on is a set of tests written from the statement, which every implementation runs. Checking at run time is best
left as an option on a statement that stands without it. A separation that is only declared may not hold, and
working code can hide that it is gone (`ports-and-adapters.md` §4).

The statement can be wrong as easily as the program. Parnas (1972, on module specification) wanted specifications
formal enough to be tested, and tested before the programs exist. That is one author, with limited trials on small
systems.

## 5. Where the rules pull against each other

Three pairs come up often in a review.

Who checks a condition? Meyer's rule is that it is checked in one place, by the caller or by the routine, and never
both. He writes of two parts of one trusted program. Across a trust, process or language boundary the receiver always
checks for itself (`untrusted-input.md`).

General or specific? Parnas (1979) wants the interface general and the contents specific. Lampson warns against
generalizing at all and asks for the minimum essentials. These authors do not settle it. Our own habit is to let the
named callers decide.

Strict or tolerant contracts, exceptions or codes, and when to break compatibility are also open among these authors.
Choose for the callers at hand and write the reason down.

An audit of three of our own components, matrix, ix and hardline, found such rules broken in ordinary ways. One
package had no base error, so a caller could not catch what it raised on purpose. Sibling packages looked for their
configuration in different places. Type URLs were built by joining strings and never validated. A results file
promised in the documentation had no caller behind it. Each is cheap to look for before publishing.

## 6. What ordinary callers run into

This section is common practice, written from general knowledge and not traced to a source, apart from Brooks at the
end. Each answer belongs in the port's text, because a caller cannot discover it safely.

- **A call that is repeated (idempotency).** A caller whose reply was lost cannot tell a failure from a success, and
  will try again. Say of each operation that changes something whether repeating it is harmless. Where it is not, take
  a key from the caller (an *idempotency key*), keep it with the result, and give the same answer to the same key. Say
  how long keys are remembered, and what happens when one comes back with different content.
- **A list that grows (pagination).** An unbounded list is a promise that fails later. Return pages from the start,
  since adding them afterwards breaks callers who read one reply as the whole. An opaque token (a *cursor*) survives
  changes that an offset does not, and insertions between pages make offsets skip and repeat. State the order, and the
  largest page.
- **Part of it worked (partial failure).** A call that takes many things either does all or none, and says so, or
  answers for each. "Failed", with some of it done, leaves the caller unable to go on or go back.
- **Two at once.** Say whether an implementation may be called concurrently or calls must come one at a time, who
  waits when there is too much (*backpressure*), and what protects a read followed by a write: a version to compare
  (*optimistic concurrency*), or one operation that does both. A limit on how much runs at once keeps one slow
  neighbour from taking every thread (a *bulkhead*), no lock is held while a port is called, and whether the port
  blocks or is asynchronous is decided once, for the port, since it cannot be hidden from the caller. What a
  precondition means when someone else may act between the check and the call is not settled in the works we read, so
  say it outright.
- **Worth trying again or not.** An error says which kind it is: the caller's mistake, which will fail the same way
  for ever; something passing, which may succeed shortly; or a fault to report. Without that a caller, or a wrapper
  that retries, has to guess from a technology's own exceptions.
- **Giving up (deadlines and cancellation).** A call across a boundary that can hang carries a deadline or can be
  cancelled, and the text says what may already have happened when it is. Pass on the time that remains, and not a
  fresh allowance at each layer.
- **Hard to hold wrongly.** Let the types exclude what makes no sense: one value with three cases and not three
  booleans, a parsed address and not a string, two identifiers that cannot be swapped. Often called making illegal
  states unrepresentable. Where the type cannot, the constructor refuses.
- **One mind.** Operations that look as though one person designed them are learned once: the same word for the same
  idea, the same order of arguments, errors of one shape. Brooks called it conceptual integrity, "the most important
  consideration in system design" (1975).

- **D39.** For each operation that changes something, what does a caller do after a lost reply?
- **D40.** Does every list have a largest page and a stated order? Does every batch say what is true when half of it
  fails?
- **D41.** May two callers use it at once, and does the text say so? Can a caller stop waiting?

## 7. Tests

Other pages refer to the numbered ones by number. The ports have their own tests, in `ports-and-adapters.md` §8.

Is the interface right?

- **D1.** Is each use a client makes a call on a stated operation? None reads, builds or takes apart the
  representation.
- Does any name, signature, return value or documented behaviour expose a storage format, hash function, tuning
  parameter or algorithm choice? Is the surface identical to the storage schema?
- For each fact the interface states, can every intended implementation keep it true?
- **D4.** Is every condition a client must meet in the stated precondition? Is behaviour at the edges stated, such as
  what comes back after the end of input, or is it left to the implementation?
- If conformance is checked by names and types only, is some property of behaviour also stated, with a way to check
  it?
- Are the properties users rely on over time stated as things that always hold?
- **D7.** Does every error carry a stable, machine-readable identifier beyond the transport code? Is error behaviour
  documented, and reachable from the entry page?
- **D8.** For each public element, which written use case of a caller needs it? If none, what is the recorded reason
  it stays?
- Were code samples for the main scenarios written against the draft before it was implemented? Has the interface had
  both an expert review and observed use?
- Does a general-purpose layer fix a policy (a default, an error mode, a threading choice) that only a special-purpose
  caller knows?
- Is a heavily used interface being extended with functions few clients need? Does it promise a guarantee that clients
  still check end to end?

Will it last?

- **D13.** Which observable behaviours (timing, ordering, formats) do consumers likely rely on beyond the documented
  contract? Has someone listed them?
- Does the change remove, rename or retype an element, or alter a default or a format? If so, is it confined to a new
  major version with the old one kept alongside? If it is called safe because the bytes are compatible, can a reviewer
  show that no value is lost on parsing and no generated code breaks?
- **D15.** Is the change an addition that unaware code treats exactly as before? Are objects that do not use it
  unharmed by a rollback?
- Is each value set declared open, or avoided? Do existing clients handle unknown values before a new one is used?
- Is every deleted field or enum value reserved by number and by name?
- Is it stated which side upgrades first, and does the declared compatibility support that order?
- Has a release carried the deprecation for a stated period before removal?
- For each element, how likely is it to change, and how widely is the interface used?
- Does any identifier or structure handed to clients encode an implementation choice?
- Can a consumer pin the version it was built against? Can an old version be dropped without editing core code?
- Where the receiver accepts variations, is that specified, or left to tolerance?

Can it be extended without touching what sits behind it?

- For a proposed replacement: is every precondition no stronger, every postcondition no weaker, and no error new? If
  it adds operations that change state, and its objects can be shared, does everything that always held still hold,
  over time too?
- Can a program written against the interface be handed a different provider and run unchanged? If not, where does the
  difference show?
- Does the base's specification leave room for every member the family should admit?
- Which will grow, the cases or the operations? Can that one be added without editing or recompiling existing code,
  and what happens when the other has to grow after all? Having both is rare and seldom needed. When it is the
  operations that grow and the cases are settled, a closed set of cases with functions over it is the better shape,
  and a port is not. Does the language, as defined today, provide what the answer relies on?
- Must two properties be composed differently and yet be coordinated? Is there a second way to compose them, or will
  they be combined by hand?
- If the contract gains an argument or a field, can every existing implementation keep working unedited?
- Does the host define and name each extension point's kind, under a prefix it owns, with a stated arbiter for
  conflicts? Is it stated whether one plugin is used, one is chosen from many, or all are called in turn?
- Have at least three independent implementations exercised the seam, or is the reason they have not been stated? Is
  every exposed class either designed for inheritance or closed?
- Do the parties declare at the start what they support, and does the host send nothing outside it? Does the extension
  add a new surface or change an existing one, with the second gated more tightly?
- Does any security claim rest on the interface alone, or does a named mechanism of the host carry it?

Is it being kept honest?

- Does the host check a plugin against the contract at registration? If it does not, who checks instead?
- Is run-time checking optional, with the interface still the specification when checks are off?
- Is being an interface marked explicitly, so that no class becomes one by accident?
- Were the specifications themselves checked before the programs were built?
