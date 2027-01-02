# Pressing on a design before it is built

Cases to try a design against, what each one shows, and when to run an experiment instead of arguing. The pieces come from
people who studied design, named where they are used. Most of it is argument; the one study is of nine designers.
Putting the pieces together as one loop is our own practice, and no study stands behind it.

## Before the first round

- **Say what good enough is.** Designers aim at a level that will do and not at an optimum (Simon 1996; Cross 1982, who follows
  him), and for most requirements reaching the level that prevents the misfit is all that matters (Alexander 1964). Without
  stated levels there is no way to stop, and a design polished without end is fitted to the cases someone happened to write.
- **Say what you would expect of a component like this, then list what differs here.** Experienced designers were seen
  comparing a task with a default and following the surprises (Dorst and Cross 2001). That is an observation from one study,
  and nobody has tested it as advice.
- **Name the scarce thing.** Simon's case is a crisis message system that was offered faster printers when what ran short was
  the readers' attention (1996). A store that is rarely written needs a different port from one written every millisecond.
- **Distrust the first headings.** Names for the parts of a problem come largely from accident and language, and match its real
  divisions only by luck (Alexander 1964). "Manager", "handler" and "core, plugins, config" say what sort of file a thing is.

## Exploring before improving

Improving finds the top of the hill one is standing on. Being sure of an idea says little about it: in the same study all nine
designers reported one key idea as original, and every one of them had had it. So where the
result will carry weight, sketch two or three divisions that differ in kind, each in a few lines: its parts, what each hides,
its ports. Three ways to get one that is really different:

- start from another list: the changes, then the ways it could be wrong, then the most demanding caller;
- swap what is inside and what is outside: what if the thing taken for the core were an adapter;
- give a fresh agent the problem and the expected changes, and none of the first design.

Put the same cases to all of them. Compare what each makes cheap and dear, and carry one forward. It may take a part from
another. A single sketch is enough when the component is small, easily changed back or an addition to a seam that exists, and
the plan then leaves `alternatives` empty.

## The cases

Write each in the terms of this component. Six good ones are worth more than thirty. The person adds
and strikes; what they strike tells you which changes are not coming, which is worth as much.

| Press with | Do this on paper | It shows | From, or more in |
|---|---|---|---|
| a likely change | name the parts it edits and the interface it crosses | whether one part hides it. Two parts, or a port that has to move, means the cut is in the wrong place | Parnas 1972; `boundary.md` |
| the most demanding real caller | write their code against the port as stated | whether the port hides power they need. If they would go round it, widen it or say openly where they go | Lampson 1983; `ports-and-adapters.md` |
| the plainest caller | write theirs too | how much must be understood to do the ordinary thing. Anything they pass and do not care about is a decision handed to them | `interface.md` |
| an outside author, least like the built-in | write their implementation from the text alone | what the port forgot: a secret renewed, an answer that comes in pieces, a thing it cannot do | Bloch 2006; `extensions.md` |
| the same thing twice | send it again whole, then again inside a larger delivery, then a true second one that looks alike | whether identity belongs to the thing or to what carried it | `ontology.md` §3 |
| a second way in | serve the same use from a scheduled job, or a model, where the first was a person at a terminal | a rule or a question left in the first one | `adaptable.md` |
| one that cannot | put a provider behind the port that lacks something the best one has | whether less is decided in the open or hidden in an adapter | `adaptable.md` |
| a stand-in | write the in-memory one | whether the domain runs with nothing real attached | Cockburn 2005 |
| a failure on the other side | say who hears of it, as which of the component's own errors, and what is then true | whether a technology's own error gets through | `stress-and-decay.md` |
| each operation removed | say who fails | whether it earns its place. For a shared core, whether a use on the named list fails and could not do it above | Bloch 2006; `layering.md` |
| each part removed | say what else could supply it | whether it only looks separate. A thin interface does not make a part replaceable if nothing else can take its place | Baldwin 2018, in draft chapters |
| the whole | walk one real use from end to end | whether sound parts make something sound. They need not | Alexander 1996; Simon 1996 |

Parts are easily tried one by one and never together, so keep the last row when the others are cut for time.

## Who chooses the cases

The designer's own cases tend to be the ones the design handles. The person knows what has happened
before. A fresh agent given the page, and asked only "what would be awkward to do with this?", does
not know what was hoped. Keeping two or three cases back until the design is thought finished guards
against fitting the design to the list. If one of those breaks it, mend it and choose new ones to keep back; that counts as a round like any other.

## Mending

Mend the worst case, one thing at a time, so that its effect can be seen. Three mends are common, and
they are worth trying in this order. Move a decision to the part that should have hidden it. Change the words
of a port until they are the domain's. Divide differently. A flag or an option that makes the case
go away usually leaves the reason in place.

A conflict between two requirements can sometimes be avoided and not only traded: ask why one makes the
other harder (Alexander 1964). And where a design leans on a forecast, ask whether a buffer, or noticing and
correcting, would do without it. For changes in the surroundings Simon (1996) finds these often far more effective than
prediction.

## When arguing does not settle it: an experiment

Worth its cost when two divisions both pass the cases and much will be built on the choice. `ix`
(`ix --skill` prints the guide for the installed version) decides such a question by experiment.
Its format is not repeated here, since it changes with the version. What this page brings is the question:

- **Subjects:** the same component built to each division.
- **Probes:** the expected changes, a caller and an extension, each given to a fresh agent in its own
  copy, with the public text and without the reasoning behind the design.
- **What is counted,** by program and never by a model's opinion: whether the tests for the change
  pass; parts edited and ports moved, from `scripts/change-check.py` (add the newcomer's part to the plan in the copy first, or its files are reported as claimed by nobody); whether a caller imported past the port.
- **Before it counts:** a division known to be poor goes through the same probes. If the measure
  cannot tell it from a good one, the measure is what needs work.

| Question | ix |
|---|---|
| does this design hold up better than that one | `compare` |
| does it reach the level we set | `evaluate` |
| is there an input or an order of calls that breaks what a port says always holds | `fuzz`, with Hypothesis or another engine in the project |
| would the tests notice if an adapter were wrong | `mutation-score` |

Agent runs cost money and vary, so each probe needs repeating, and the person sees the plan and its
cost first. Without `ix`, say that the comparison was not run. The cases above still stand.

## What always holds, as tests

The `always` lines of a port are written once as tests and run against every implementation, the in-memory
one included. Generated calls in generated orders find what chosen examples miss: Hypothesis in
Python, proptest in Rust, fast-check in TypeScript, whichever the project has. Two things make them
worth trusting. The lines come from the port and are written before the adapter. And the tests are
seen to fail once, against an adapter broken on purpose.

A proof is worth the work where the rules are few and exact and a mistake is costly: a state machine,
an ordering rule, who may do what. It shows that the thing meets its specification. It says nothing of
whether the specification is the right one, which is where a design usually goes wrong.
