# Checking what someone else wrote

For a component that reads documents it cannot trust: configs, manifests, schemas, catalogs, messages, uploaded files.
Open it when writing such a check, when reviews keep finding the same kind of problem one layer further down, or when a
timeout, a budget or a sandbox is proposed as the fix.

Most of what follows comes from a small group of authors who call their approach language-theoretic security, LangSec
for short (Sassaman, Patterson, Bratus and colleagues, 2011 to 2017). They argue from theory and from reported attacks,
with one count of past bugs and no controlled study. What they say concerns developers, reviewers and testers; none of
it is about language models. Where a paragraph begins "For a component", the step is ours.

## Where a check's bound comes from

The usual worry is a small document that makes the checker run for ever or eat the memory, and the usual fix is a limit
on time or work, added from outside. LangSec puts the limit in the input language. A parser should have just the power
its input needs, and the language should be designed to need little: "starve the Turing beast", because every bit of
computation a parser offers is something an attacker can borrow (Sassaman et al. 2011). Too little power fails too. A
regular expression meant to stop nested input is passed by nesting deeper (Bratus et al. 2017).

The theory they cite explains why. Beyond a fairly simple class of grammars (the deterministic context-free ones) no
general method can tell whether two parsers accept the same language. For an unrestricted language, whether one input is
valid is as hard as deciding whether a program halts. Something like a length field lies between. It can be checked, and
doing so is hard enough that it deserves a part built for it.

So the cost of a check is bounded by bounding what the input can say (Sassaman et al. 2013; Bratus et al. 2017):

- the parser stops on every string, valid or not;
- nesting is capped wherever it is not needed;
- nested lengths agree with each other and with what contains them, since a length trusted unchecked is how Heartbleed
  read past its buffer;
- nothing is expanded or substituted before it is checked, since a short document that grows to gigabytes has won before
  anyone validates it.

None of the five texts we read offers a timeout, a memory quota or a global budget as the bound of a check. We searched
for it.

For a component, a bound in the language is also one that a reader can see. Whoever wants to know what a check can cost
reads the input's definition (how deep, how large a literal, how long a pattern and how often repeated) and need not run
anything. Someone extending the format sees at the same place whether the extension raises the cost.

## Recognize all of it, then act; reject rather than repair

It is convenient to check each field where it is used. Then bad input is already half processed when the error turns up,
the program is in a state nobody planned for, and code running in such a state is what an attacker works with. The
authors call this shotgun parsing. The alternative is to recognize the whole input first and hand the rest of the
program a typed value, which assumes nothing beyond what was checked (Bratus et al. 2017). Momot et al. (2016) went
through 47 OpenSSL vulnerabilities and estimated that 35 (74.5%) would have been averted without the mistakes in their
list; they put 13 down mostly to shotgun parsing and 11 to processing input that should have been rejected. It is their
own classification, made afterwards, and they call it an estimate.

Repairing bad input seems kind. It hides the fault from whoever made it, and accidents harden into a standard, so they
argue for rejecting what does not match. Saltzer and Schroeder (1975) give a related reason: a check built on permission
fails by refusing, which is soon noticed, and one built on exclusion fails by admitting, which may not be. RFC 9413 adds
that a fatal error gets a problem found quickly, on two conditions: strict implementations are deployed widely enough
that new ones meet them, and the specification clearly supports the strictness. Without these it splits the community.

Rejection here is for input that breaks a stated grammar. Whether a format admits extensions it does not know is another
question, and is in `types.md` and `interface.md`.

For a component, a rejection with a stable code, at the boundary, tells the author of a broken document at once and in
their own terms. Whoever implements the format next inherits a strict one and not a pile of tolerated accidents.

## Why a meter outside the computation keeps losing

A budget charged for work that another part does is a guess about that part. Momot et al. (2016) give Ethereum's gas as
their case: it priced each operation, put no limit on what a program could mean, and in their judgment did not work.
Sassaman et al. (2013) argue the same of a monitor that repeats a computation suspected to be weak. Keeping the two in
step is probably as hard as the first problem, the cause stays in place, and the monitor may bring bugs of its own.
Ashby (1956) proves something close within his own model: a regulator of fixed capacity cannot absorb more variety than
it has. The way out he argues for is to find a constraint in what disturbs it. Putting the three together is our step.

It happened to us. slick's `check` charged one global budget for the work it expected a third-party JSON Schema
validator to do. Four security reviews each closed what they found, and the next found the same kind of problem one
layer down. The last one turned up three costs the budget could not see: the validator's errors each copied their
location, so memory grew with the depth of the config; slick's own error strings kept their full memory after being
shortened; and every schema in a catalog was compiled on loading, used or not. The answer chosen was to bound each
document's language at the door, decide validity with one recognizer that stops at the first failure, and keep
explanation as a separate stage with its own cap. We had no result for that design when this was written.

## One language for everyone who reads the input

Two parts that read the same input must read it the same way, because a difference between them is a hole. Certificate
authorities and browsers once treated an embedded null character differently, and certificates could be forged (Sassaman
et al. 2013). In the Android Master Key bugs, the code that verified a package and the code that installed it read one
ZIP file in two ways, and the remedy came to include using the same parser for both (Momot et al. 2016). A browser
filter that rewrote pages to make them safe turned safe pages into vulnerable ones (Bratus et al. 2017).

For a component, the tempting design is a fast validator for the verdict and another for better messages. That builds
the difference in, since the two can disagree about what the document is. Let the explaining stage describe the
recognizer's own rejection. It does not parse the input again, and it decides nothing.

## When the language cannot be restricted

A failure ends cleanly when the recognizer is the only part that can fail on bad input, and it fails by rejecting before
anything else runs. Containment then comes first from giving it little power, since whoever takes it over can reach no
further than it could compute (Sassaman et al. 2011). Isolation adds to that and does not replace it. Momot et al.
(2016) say that sandboxes around general-purpose languages keep being escaped.

For a component, some documents are expensive by nature: a JSON Schema whose `$ref`s recurse without limit, or a catalog whose meaning
depends on another catalog. No restriction on the grammar keeps those, and the bound has to come from isolation and a
hard stop. Armstrong's design fits, in our view (2003), though he wrote about failure and not about hostile input,
so carrying it over is our step. The worker shares
nothing, another process watches it and turns its failure into a rejection, and a written protocol between them says
which side failed. For a checker run from the command line, a cap on the process's memory does the same, and is reported
as "could not run" and never as a verdict.

The sources prefer restricting the language, and give no rule for choosing when restriction and isolation both cost
something. That is a decision for the component.

## Decomposing so that fixes stop undoing each other

When mending one bound breaks another, the two share something. Alexander, in his *Notes on the Synthesis of Form* (we
have it here through Gabriel 2023), describes misfits so connected that none can be settled alone, and a good fit in one
place comes undone when another is corrected. How long the whole takes to settle depends, chance aside, on the pattern
of the connections. Gabriel's paraphrase is that clusters with few links between them settle sooner. Simon (1962) and
Ashby (1956) say related things of systems whose parts are loosely coupled.

Finding such clusters is not mechanical. Gabriel reports that looking for weak links worked poorly where interactions
were dense. His program, run 100 times on one of Alexander's problems, gave 70 different divisions, all equally good by
the measure at the top level. Alexander himself later gave up the formal method.

LangSec's own cut is at the grammar (Bratus et al. 2017). A recognizer takes raw input, checks it, and hands typed data
to a handler that never sees the raw form. It is built from small parsers, one for each kind of field. This does not
prevent injection into another system's language further on, so output goes through a writer built from that system's
grammar, and nothing else writes raw output.

For a component, look for the shared variable: one budget, one parser state, one idea of "too big". Give each kind of
document its own recognizer and its own bound, joined to the rest only by the accept or reject it returns. Where the
connections are dense, a cleverer division will not help, and what does is changing the problem by accepting a narrower
input.

## What this gives the people who build on it

For a component, bounds in the grammar and one recognizer at the door mean, as we see it, that a reviewer can read what it accepts and what
it can cost before running anything against it. The sources give reasons of this kind too: small parsers are easy to
read, checking input handling is a much smaller job than verifying a program, and a protection mechanism has to be small
because its errors do not show in normal use, so only inspection finds them (Saltzer and Schroeder 1975).

For a component, testing then confirms the reading instead of being the only way to find out. A security finding tends
to name a missing restriction, which one change to the format fixes for every document. That this also helps a model
that wires or extends the component is a guess of ours.

## Questions a review asks

The ids are the ones `review.md` uses.

- **TU1.** What is each input's language, written down: its nesting, its sizes, its lengths, what may expand? Is every
  bound there, or are some only in a runtime limit?
- **TU2.** Is the whole input recognized before any of it is acted on, and does the processor receive a typed value?
- Does anything repair, normalise or guess at input that breaks the grammar, instead of rejecting it?
- Is any cost bound an estimate, made from outside, of another component's computation?
- **TU5.** Do two parts read the same input, and could they disagree? Does any explaining stage parse again?
- Which inputs cannot be restricted, and is each isolated, with its failure turned into a rejection?
- When a fix to one bound broke another, what did the two share?

## What it will not do

The danger of a too powerful input language is argued and not counted: in the OpenSSL sample no bug came from one. The
authors say themselves that a provably correct parser does not make a system unexploitable, that no library can supply
all this ready made, and that the approach means giving up arbitrarily complex input.
