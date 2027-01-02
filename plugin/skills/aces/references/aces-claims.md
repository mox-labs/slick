# Adaptable, composable, extensible, as testable claims

How to state the three properties so that they can be shown false, what each asks for, and how to test it. Open this
when about to call something adaptable, composable, extensible, robust or antifragile, or when asked whether such a
claim holds.

ACES, and the treatment of the three as equals, is this project's own framing. None of the authors cited here use it,
and two of them, Parnas and Fielding, independently place extensibility inside ease of change and not beside it. The
definitions in §2 to §4 are ours, put together from parts that the named authors do state.

## 1. The common form of a claim

"Our storage layer is extensible" cannot be checked, so everyone agrees with it and builds on something different. Work
on robustness offers a form that can be: a named system keeps a named property, against a named set of disturbances, by
a stated measure (Alderson and Doyle 2010; Kitano 2007). A ranking holds for that set only, and can reverse at another
level of stress. Where the system's edge is drawn decides what counts as a disturbance, on our reading the system's own
changes included. Hole (2016) adds whom it is for. Alderson and Doyle say that modularity and evolvability can be viewed
this way, as robustness to rearranging the parts and to change over a long time; that is the bridge this page crosses.

So write a claim as R(X, Y, W, M): X the system, Y the property kept and for whom, W the class of changes it is kept
against, M the measure. The notation is ours. The three letters differ first in W:

| Letter | W |
|---|---|
| A | changes in the environment and the requirements, over time |
| C | rearrangements of parts that conform to a shared protocol |
| E | additions of new kinds, cases or operations |

"A new provider (W) leaves every caller (Y, for whom) of the model port (X) unedited, counted in files changed (M)" is a
claim. If Y names nobody, it is not one yet.

## 2. Adaptable

X is adaptable, for a function Y and a class of anticipated changes, when Y persists through each change, and each
change costs in proportion to its size and stays in the part that hides it. What persists is the function and need not
be the state (Kitano 2007; Holling 1973). The part about hiding and cost is Parnas's (1971, 1979).

What people expect of the word, and the authors do not grant:

- **That it covers surprises.** It covers changes somebody anticipated. Parnas says no magic technique handles the
  others, and which changes are likely is a judgment (Parnas 1976, 1979).
- **That a general component is an adaptable one.** General means usable unchanged, and is paid for at run time.
  Flexible means easily changed, and is paid for at design time (Parnas 1979). Choose one for each point of variation,
  and write down why.
- **That steadiness shows it.** Managing for a steady yield may cut resilience (Holling 1973), and a stable system can
  keep returning to an undesirable state (Ashby 1956).
- **That it has no limit.** In Ashby's account a regulator can only hold down as much variety as it has itself, and can
  do no better than its channel carries. He derives this by argument and not by experiment. He also suggests that an
  organism can adapt only so far as its world is constrained. Woods (2015) gives a sign to watch in operation: time to
  recover grows as a system nears the limit of its range.

Adapting is required, and not a luxury, for software that serves a changing world: if used, it must be continually
adapted or it becomes progressively less satisfactory (Lehman 1980). In running systems the people are the part that
adapts (Cook 1998), and on our reading some of what they do can be built into the structure. Dijkstra (1970) thought,
with a hedge, that adaptability and clarity go together, since the more parts are independent of a representation, the
easier a program seemed both to change and to understand.

To measure it before there is code, count the modules each likely change would touch. Propagation cost, the share of
files a change could reach, works on existing code and only as a comparison. Parnas asks which programs a decision
excludes. Woods measures how fast performance falls near the boundary. Kitano weighs how well a system still works under
each disturbance by how probable that disturbance is, which serves for comparing systems. Holling's measures of
resilience need knowledge that is rarely available.

Say which sense is meant, since several words are close. Stability returns to where it was; resilience absorbs the
change and persists (Holling). Woods separates four senses of resilience: rebound, robustness to disturbances one has
modelled, stretching gracefully at the boundary, and staying adaptable over life cycles.

## 3. Composable

Parts are composable, for some function Y of the whole, when adding, removing, replacing or reconnecting parts that
conform to a shared protocol keeps Y, and each boundary limits what crosses it so that a change in one part stays there.
The first half follows Alderson and Doyle (2010); the second is our reading of several authors.

What it takes:

- **It was asked for.** Rearrangement is rarely tolerated unless it was a design requirement (Carlson and Doyle 2002).
- **A shared protocol, and care for it.** A protocol more fundamental than the parts is what lets the parts vary (Csete
  and Doyle 2002; Alderson and Doyle 2010). Fragility gathers in the same place: small violations, or the hijacking of a
  universal interface, can be disastrous, and a successful protocol becomes hard to change. With enough users, every
  observable behaviour becomes part of it (Hyrum's Law).
- **An inside that names no outside technology** (Cockburn 2005).
- **Uses without loops**, each level a usable subset (Parnas 1979; `boundary.md` §3).
- **Weak coupling for failure.** A part keeps its important function when one it depends on misbehaves (Hole 2016).

Earlier advice fits here. Start from a minimal useful subset, and build the richer mechanism separately from the simple
ones and on top of them (Parnas 1979). Expect every output to become the input of a program nobody has thought of yet
(McIlroy, Pinson and Tague 1978). Keep what clients call apart from what providers implement, because the two grow under
opposite rules (Tulach, on the wiki for his *Practical API Design*). Prefer composition to inheritance, unless the class
was designed to be extended; that rule is our own summary, drawn from Bloch and Liskov among others.

Sound parts do not promise a sound whole. Basiri et al. (2016) find it impractical at scale to reason about a system by
composing the specifications of its services. Catastrophe tends to come from combinations, and safety belongs to the
whole (Cook 1998; Hole 2016). So claim the component and the system separately, and check the second on its own.

To measure it: propagation cost, only as a comparison; files that change together with no structural link; and how much
damage a misbehaving module does to the one that depends on it. Whether linkage is stronger inside the parts than
between them is Simon's measure, and using it on software is our reading.

## 4. Extensible

X is extensible, for a class of additions, when each addition is made by conforming to a declared extension point or
protocol; needs no edit or recompile of existing parts and changes no existing behaviour; costs in proportion to the
addition; and leaves the core's guarantees intact.

The mistake to avoid is to say "extensible" without saying in which direction. Wadler (1998) names two, new cases and
new operations, both wanted without recompiling and with static checks kept. A functional language makes new operations
easy, an object-oriented one new cases. That a way of dividing a system does the same is our reading. Wadler asks for
both. We ask a port to open one, and the design to say what is owed when the other grows.

Parnas (1979) treats extension as part of the requirements: find the smallest useful subset and the smallest increments,
and be wary of a nucleus that every member must carry, since he knows of no feature that is always needed. Somebody also
has to define the kind an extension meets. For Python plugins it is typically the host, under a prefix it owns; in MCP
the protocol fixes the kinds and the parties declare capabilities. Where new parts obey a common protocol they can join
without announcing themselves (Smith 1980; Alderson and Doyle 2010).

What it costs, which is the case for leaving a point closed:

- Trust widens, and the host decides it, since the interface cannot (our reading).
- A heavily used core that does too much tends to grow large and slow (Lampson 1983; Liedtke 1995), and function placed
  in a shared lower level may be paid for by clients that do not need it.
- A successful protocol hardens.
- One mechanism, code on demand, reduces visibility, so Fielding (2000) made it optional.
- Extensibility trades against other qualities of an API (Myers and Stylos 2016), and an extensible system may take more
  work than hardwiring.
- Lampson (2021) calls extensibility a special form of modularity that must not expose secrets, and puts a truly
  reusable component at several times the cost of a good module for one use.

We found no general measure of extensibility. What can be checked is whether the chosen direction is open, whether
existing implementations work unchanged when the contract grows, and whether the cost was in proportion.

## 5. What the word does not promise

- **Antifragility.** In the software works we read a static structure is at most robust, and a gain from stress needs
  something that learns. Structure supplies part of the bounded loss and makes learning cheap (`stress-and-decay.md`
  §4).
- **A system with the same properties as its components.** Each claim holds for a named system and a named set, so the
  whole is checked on its own.
- **Visibility.** No author we read pairs extensibility with being easier to see into, and Fielding found one extension
  mechanism reducing it.
- **Ease for a model.** Whether this kind of structure helps a model adapt, extend or compose a system is untested in
  the literature we read. The nearest evidence is one pilot on whether models keep a prompted boundary (Slater 2025).
- **Sustainability.** Nobody we read defines it as a property in this form. The nearest ideas are Woods's sustained
  adaptability and Lehman's lifetime cost of change.
- **A saving.** We found no validated model of cost over years, and the economic case rests on exploratory or single
  cases.

## 6. Tests

The numbered ones are asked first in `review.md`. For adaptable, composable and extensible, the first two extend tests
the authors give for robustness; that extension is ours.

Naming the claim:

- **T1.** Is every claim stated with the system and its edge, the property kept and for whom, the class of changes, and
  the measure? Missing any part fails.
- **T2.** Is every "A is more adaptable than B" stated for a named set of changes, and looked at again at a harsher
  level?

Adaptable:

- **T3.** Does each decision likely to change sit in exactly one module that hides it?
- For each candidate division, how many modules change for each likely change, and was the choice made for the changes
  most likely in this use?
- For each point of variation, generality or flexibility, and is the reason written down?
- If the design is tuned to an expected load or mix of inputs, are that distribution, the behaviour outside it and the
  effect of wrong probabilities written down?
- When a change removes slack, redundancy, diversity or a human check for efficiency, does it name the rare event the
  removed defence could absorb?
- Where state can drift from intent, are the two kept apart, with the system converging on the latest intent? (From
  Kubernetes alone.)
- Can a part be upgraded and reverted while the system runs?
- If the system survives stress by switching modes, does each mode still provide the named function, with a tested way
  back? (Our reading.)

Composable:

- **T11.** Is each rearrangement the design claims to tolerate (add, remove, replace, reconnect) listed as a
  requirement, with the mechanism that tolerates it?
- **T16.** Does the inside name any outside technology? Does an automated dependency check gate acceptance, generated
  code included, so that passing tests is not enough? (Partly our reading; `ports-and-adapters.md`.)
- **T17.** For each dependency at run time, if the callee misbehaves, does the caller keep its important function by
  failing fast to a defined fallback? How many dependencies are strong?
- Is each interface that many modules share specified apart from any implementation, joinable by conforming, and guarded
  as a change of high risk? Is a message that subtly violates it stopped at the first receiver?
- Does some user need every fact an interface reveals? How many others would change if this component's identity did?
- Has propagation cost fallen against the previous version or a comparable system? Do modules with no structural link
  keep changing together?
- Is *uses* free of loops, and does cutting off the upper levels leave usable subsets?
- Can a failure in one component, tenant or region spread without crossing a barrier?
- Where one stage feeds another, is every stage flagged that sits downstream of one whose harm accelerates with load?
  (Our reading.)

Extensible:

- **T20.** Which is expected to grow, cases or operations, and can that one be added without editing or recompiling
  existing code, keeping static checks? What is owed when the other grows? (Wadler asks for both; settling for one is ours.)
- **T21.** Does the extension add a new surface or change an existing one, with the second guarded more tightly? If the
  contract gains a field, do existing implementations work unedited, and is the field defaulted and optional? (Partly
  our reading.)
- Are the minimal subset and the minimal increments listed as requirements? For each extension, what had to change
  outside it?
- Is each extension point's kind defined by the host under a prefix it owns, with somebody named to settle conflicts of
  name?
- For each concept in the core, if it moved outside, would required functionality become impossible? If it stays for
  speed, is that said separately? Can another policy run beside the first without changing the core?
- Is a heavily used core interface being extended for few clients? Can those who do not need a function avoid paying for
  it?
- Does each security claim rest on a named mechanism of the host, and not on the interface? (Our reading.)
- Where a receiver accepts variation, is the acceptance specified, or left to tolerance?
- Have three independent implementations exercised the seam, not counting the author's own test doubles? Three is
  Bloch's rule; leaving out the doubles is ours, because they share the author's assumptions.
