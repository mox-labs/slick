# Decay, failure and stress

How a structure erodes, what bounds the loss when a part fails, whether anything improves afterwards, and which claims
need an experiment. Open this when asked how a design will age, when deciding what happens on a failure, or when
somebody is about to write "antifragile".

## 1. Decay

Nothing breaks on the day the structure starts to go. Decay comes in with ordinary features and fixes, often unnoticed.
Lehman (1980) put it in two laws for software that serves a changing world: if used, it must be continually changed or
it becomes progressively less satisfactory, and its complexity grows unless work is done against it. The pressure comes
from mismatch between the software and the world it operates in, which building and using the software partly creates.
He called the laws abstractions based on statistical models, wrote in 1996 that they were never claimed to be derived
from such models, and later studies doubt the third to fifth, which are not used here. Brooks (1987) agrees that all
successful software gets changed.

One account joins the pieces, and the joining is our reading. Softness tempts change upon change until the system is
stiff. When the original developers leave, newcomers violate a design they do not know, and dependencies accumulate
until everything is strongly connected (Hole 2016). Parnas (1994) names both halves: software ages from not being
changed, and from being changed by people who do not understand its design. We would add that Claude in a new session can
be in the second position, which is a reason to read a component's stated decisions before editing it.

Work against decay competes with features and is rarely funded, since its cost is hard to quantify and the repair is
slow to show and nearly invisible to customers. In one company, putting a number on it won the commitment (Nayebi et al.
2019). So three things are worth doing, and none happens by default. Give the work its own place in the plan. Put checks
near the change: feedback while the code is written, a forbidden dependency blocked at submission, nightly analysis,
review. And measure from time to time against a threshold.

Structure can be repaired. MacCormack et al. (2006) found two systems of similar size differing about threefold in how
far a change could reach, and a purposeful redesign of one cut that reach by over 80%. The measure serves to
compare systems and not as an absolute figure. In one uncontrolled case, paying
down measured architectural debt was followed by faster, smaller fixes (Nayebi et al. 2019). Both studies are
exploratory or a single case.

Look at what a remedy brings with it. Reducing the work a small change needs by adding an abstraction tends to create
hidden dependencies, and making dependencies visible makes small changes harder (Green and Petre 1996, writing about
notations). Turning a decision into configuration also has costs and can become debt; see `composition-root.md`.

## 2. Stasis, drag and opacity

This project describes decay as three forces feeding one another: a system stops changing, its parts tangle, and nobody
can say why it works. It is a working model of ours. No author we read states the three or a cycle among them, so offer
it to the person as a way of looking and not as a result. Where the authors stand on each part:

| The model says | What the authors support |
|---|---|
| Stasis is answered by adaptability | Design for change (Parnas) and the decline of what does not adapt (Lehman) support it. But the decline comes from a mismatch with a moving world and not only from inside. And some stasis is wanted: a protocol that stays put may be what lets the parts change. |
| Drag is answered by composability | Supported. Complexity grows unless worked against, and how far a change reaches can be measured. The warning is that the criterion of division decides the cost, and modularity as such does not. |
| Opacity is answered by extensibility | Not in anything we read. Abstraction can hide dependencies, extension widens trust, and one extension mechanism reduces visibility. Dijkstra pairs clarity with adaptability. The remedies authors give for lost understanding are checks at the change, monitoring and a stated architecture. |
| Opacity feeds stasis, which feeds drag | Not in anything we read. The nearest chain we can assemble runs from lost understanding to violations, to accumulated dependencies, to stiffness, which puts drag before stasis. |
| Every decision resists the forces or speeds them up | Too simple. Some remedies do both at once, as with abstraction above. |

## 3. What bounds the loss when a part fails

A part will fail, and the question at design time is how far that goes. The usual answer is to add a mechanism: a retry,
a copy, a fallback. Each helps with the failures it was made for, and it helps to know what it costs.

Robustness is a claim about a named property under named disturbances, and tuning for the expected ones can buy
fragility to the rest. Several independent authors say so, all with hedges: systems robust to what is common may be
fragile to what is rare, unanticipated or a flaw in the design (Carlson and Doyle 2002), and widening the set of
disturbances handled increases vulnerability to others (Woods 2015). For feedback control the trade is proved; beyond
that it is open. Much of a system's complexity may be there for robustness and not for its basic function, and each
mechanism can breed a new fragility that calls for another (the same group around Doyle). The fragility tends to stay
hidden until a rare event, and tests under ideal conditions can miss it.

Copies cover the failure of a component. They do not cover a changed environment, or a fault the copies share: on Ariane
5 the backup ran the same code as the primary and failed with it (Alderson and Doyle 2010). For shared faults Hole's
answer is diversity, an alternative designed independently.

What does help is keeping a failure local, and doing that first:

- **Weak links.** A is weakly connected to B if A keeps its important function when B misbehaves. Dependencies that form
  a reinforcing loop carry a local failure into the whole, and where possible it is better to remove one than to add
  structure. Hole (2016) combines modularity, weak links, redundancy and diversity to isolate failures with failing fast
  to learn from them, and says his case studies give strong evidence that these can provide antifragility to downtime.
- **One client kept from the others.** A shared provider should never serve a well-behaved client incorrectly, whatever
  its other clients do. Miller (2006) calls this defensive consistency. It holds given what the provider itself relies
  on, and it does not cover denial of service.
- **Nothing shared.** Hoare (1981) holds that no wholly reliable program is possible when each part's correctness
  depends on all the others, and Miller says much the same of a system with no isolation in it. Armstrong (2003) answers
  with isolation: once two processes share memory or a lock, an error in one may corrupt the other, so share nothing,
  and send messages without waiting, lest a faulty receiver block its sender.
- **A small base.** Whatever cannot be confined collects in something everybody relies on. Keep that small and simple
  enough to inspect, name it, and make every claim of confinement conditional on it. No complete method is likely to
  show it flawless (Saltzer and Schroeder 1975; Lampson 1973).
- **Failure in the contract.** Parnas's opinion is that a routine either hides a trap from its user or passes on an
  error that makes sense to someone who knows only the specification (Parnas 1972, on module specification). Bloch adds
  to fail fast and never silently, and Meyer (1992) warns against the handler that returns normally and so deceives its
  caller.

That confinement is the precondition for absorbing a failure, injecting one safely and changing parts independently is
our reading. The authors manage the trade and none removes it: keep options open, bound the loss, and keep the fragility
where it can be tolerated. They disagree on whether a designer can know where that is.

Two things remain when every part is confined. In defended systems catastrophe takes several small failures together,
and safety resides in no single component, so watching the parts is not enough (Cook 1998; Hole 2016; Basiri et al.
2016). And degrading gracefully is less than stretching gracefully: a fallback or circuit breaker only reduces a loss,
whereas adapting at the boundary can lead to success (Woods 2015). On our reading, a stage whose harm accelerates with
load also passes its fragility on, amplified, to what comes after it.

## 4. Whether anything improves after a failure

A system that retries, falls back and recovers has handled the failure and is exactly as it was. In the software works
we read, which follow Taleb, that is at most robust. A static mechanism for tolerating faults gains nothing from more
faults. One that learns improves the system, and a system counts as antifragile as long as it learns from its bugs
(Monperrus 2017). The formal definition by Taleb and Douady (2013) asks for two figures: a bound on the loss, and a gain
as variability rises.

Take the two apart. Structure can give some of the bound, through modularity and weak links. The rest of the bound needs
redundancy and diversity, which ACES does not name. Structure also makes the gain cheaper, since a change is cheap to
make and there is a place to add capacity without touching the core. It does not supply the gain, which in the software
works comes only from a loop that turns failures into change. So the sentence this kit permits is: **structure supplies
part of the bounded loss and makes learning cheap.** Saying that structure gives antifragility is not supported. The
split into two, and its mapping onto ACES, is our reading.

What those authors learn from is the small failure, survived and seen. Make failures frequent and small in harm: fail
early with local impact, deploy continuously, move people between projects (Hole 2016; Monperrus 2017). A failure that
is silent teaches nobody, and good regulation hides its disturbances, so failure may have to be induced. Netflix
terminates production instances during working hours, which pushes its engineers to design services that withstand it
(Basiri et al. 2016). That needs confinement in place first, a bound on the harm, and the loss weighed against the gain.
Confidence from an old test also decays as the system changes, so experiments need repeating.

Part of it is in the people. In a toy model of Hole's, trust is fragile to incidents and distrust is robust to efforts
to rebuild trust, so procedures for incidents must exist first. On our reading, teams that operate what they build learn
from its failures. And stress has a price: repeated stretching can overwork whoever absorbs it (Woods 2015), and nobody
we read sets a figure for how much to seek.

Nobody we read says whether antifragile parts make an antifragile whole. Those who build for it put it in the whole,
over parts that may be brittle, for one class of impact at a time, with confinement and a loop that learns.

## 5. What needs an experiment

Some of these claims cannot be settled by reading the design. Say so, name the experiment, and record the claim as
*needs an experiment*. Running it is outside this skill.

- **Is it fragile to this parameter?** Move the parameter up and down by the same amount. A loss on one side much larger
  than the gain on the other flags fragility, or an error in the model (Taleb and Douady 2013). Use it to flag and not
  to validate a critical system; authors disagree on heuristics for that.
- **Does A really beat B?** Exercise both at several levels of stress, under the conditions their mechanisms exist for,
  since a ranking can reverse.
- **Did the structure improve?** Compare propagation cost, and files that change together, with the previous version or
  a comparable system. An average over the whole system can miss a real change: in one case propagation cost stayed at
  6% through a broad refactoring that cut crossings between modules by 79% (Nayebi et al. 2019).
- **Is it running out of room?** Track time to recovery, and limit how often one team or resource absorbs the stress.

Hole (2016) holds that antifragility has no general measure, and we found none for software. He offers three signs of
fragility to downtime: a key service nothing else provides, normal operation that depends on another system's, and
stakeholders who do not share technical and legal information. The field is young and rests on cases and toy models.

## 6. Tests

The numbered ones are asked first in `review.md`.

Gaining from stress:

- **T29.** For each class of handled error, what changes in the system: a threshold, a route, code, a test, a runbook?
  If nothing does, the design is at most robust.
- **T34.** Does each robustness mechanism name how it can fail, be hijacked or amplify? Do primary and backup share
  code, configuration or an assumption? Is redundancy offered against a change of environment, which it does not cover?
- Does a claim of antifragility report its bound on loss and its gain from variability separately?
- Does each class of failure the design claims to tolerate have a standing, scheduled injection, confined by design
  first, bounded in harm, with the loss written beside the gain?
- For each failure the system should learn from, does a signal reach whoever changes the system even when the fallback
  succeeds? (Our reading.)
- Move each material parameter both ways by the same amount. Is the loss on one side much larger than the gain on the
  other? Has the design been exercised at several levels of stress?
- Does each critical service have an independently designed alternative, or only an identical copy?
- Does the incident template ask for contributing conditions, and not for one root cause? Does a remedy that adds a
  dependency say why removing one would not do?
- Do experiments run at a stated cadence? Does new code meet production in a bounded way, with a way back? Is there a
  metric users would feel, with a known normal range?
- For a component that must hold an outcome within bounds, are there more classes of disturbance than its distinct
  responses times its acceptable outcomes, with nothing else absorbing the excess? Then it cannot hold them all. (Our
  reading of Ashby.)
- Is there a limit on how often the same team or resource absorbs stress, with recovery time tracked? (Our reading.)
- Does each fallback only reduce loss, or also extend capacity? If all only reduce it, is the claim worded as graceful
  degradation?

Confinement, beside T17 and the two tests on barriers and accelerating stages in `aces-claims.md`:

- Can any client, acting as it likes within its authority, make a provider serve another well-behaved client
  incorrectly? Check denial of service separately.
- What is shared without isolation: memory, a pointer, a lock, mutable static state, a blocking synchronous call?
- Can one part exhaust a shared resource? Is use really controlled at some unit of isolation, or only controllable in
  principle?
- Is the base everyone relies on named, every claim of confinement conditioned on it, and is it small enough to be
  reviewed?
- Does a provider call code supplied by a client synchronously while its own state is changing?
- Does a failure reach, over an explicit link, a named party who decides the recovery? Does a fallback announce itself?
  (`ports-and-adapters.md` §6)

Decay:

- **T41.** Is work against decay budgeted beside features? Are the kinds of flaw the team cares about declared, with
  thresholds? Is a forbidden dependency flagged while code is written and blocked at submission?
- When an abstraction is added to make change cheaper, are the dependencies it hides listed, with how they will be made
  visible?
- Does each configuration option exist because a policy truly varies? (`composition-root.md`)
- Is there a representation, mapped to the code, where each module's hidden decision and each load-bearing constraint
  can be read, and would a change that violates one be visible?
