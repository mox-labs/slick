# Finding the boundary

What a component hides, and what crosses its edge. Open this when choosing where to cut, when two divisions both look
sound, or when code that was cut well has started to spread its changes. The main rule here comes from one line of work,
Parnas from 1971 to 1985, and rests on argument and worked examples, so say so where a judgment leans on it.

## 1. Choosing where to cut

The steps of the processing come to mind first: read, transform, sort, write. Parnas found that most programmers would
propose them, and called it almost always wrong to start there (Parnas 1972). The steps pass a shared storage format
between them, so most of the likely changes spread across them all. He compared two designs of one small indexing
program, KWIC. Both had small modules and well-defined interfaces, so those usual marks of modularity could not tell the
good division from the bad one. What separated them was the criterion used to divide.

His criterion is to list the decisions that are difficult or likely to change, and to hide each in a module of its own,
behind an interface that reveals as little as possible. Details likely to change independently belong to separate
modules, and an interface holds only assumptions unlikely to change (Parnas, Clements and Weiss 1985). A module is then
a responsibility given to someone, and not a step or a subroutine. Dijkstra's THE system had earlier kept storage and
configuration decisions behind one boundary, for reasons of its own; Parnas credits Dijkstra, so the two do not count as
independent support.

Give each unit one decision, taken as late as is judicious. In one of Dijkstra's experiments, fixing the interface
between two primitives early made the program much messier, and the more parts were independent of a representation, the
more adaptable the program seemed (Dijkstra 1970).

No division keeps every change cheap. Garlan and Shaw (1993) set several designs of KWIC against a list of changes, and
each won some and lost others; hiding the data made a new representation easy and new functions harder. They call their
table an approximation that depends on the intended use. So the choice is which changes stay cheap, and we
would ask the person, who may know which ones are coming.

The first structure may also come from its makers and not from the problem. Three authors reach this independently:
training gives programmers steps (Parnas 1971), designers tend to propose trees (Alexander 1965), and an organization
stamps its communication structure on its designs, to the extent that it is not flexible (Conway 1968). If the draft
looks like the org chart or the flowchart, test it against the likely changes.

## 2. Judging a boundary by what crosses it

When two candidate cuts both hide something, compare what has to pass through each. Authors count different things:

| What crosses | Who counts it |
|---|---|
| design knowledge the interface reveals | Parnas |
| strength of interaction | Simon 1962 |
| the identity of a resource, lost above a level | Dijkstra 1968 |
| what two groups have to negotiate | Conway 1968 |
| what components assume of one another | Garlan and Shaw 1993 |
| the constraints a specification imposes | Perry and Wolf 1992 |

Putting these side by side as one test is our reading; no single work states it, and only four of the six (Parnas,
Dijkstra, Garlan and Shaw, Perry and Wolf) support the further step from what crosses to which changes spread. Nothing
we found says what to do when the measures point to different cuts. Alexander marks a limit: where working systems
overlap, a tree of units cuts through some of them.

Failure can be counted too. Hole (2016) calls A weakly connected to B if A keeps its important function when B
misbehaves, and takes that as a criterion for modules. How to weigh containing failure against containing change is not
settled; `stress-and-decay.md` has what is known about containment.

Ask of each fact an interface reveals whether some user needs it. In his own better design Parnas found one that nobody
needed, a fixed order of shifts, and called it a design error, because it narrowed the systems that could be built
without changing definitions. A specification, he wrote in a second paper that year, gives the user everything needed to
use the module correctly, gives the implementer everything needed about its intended use, and gives each nothing more.
Identity crosses as well: an object has to know whom it calls, so a change of identity reaches every caller, while a
filter or an event announcer does not know its partners (Garlan and Shaw 1993). `interface.md` takes it from there.

## 3. Keeping the parts separable

Two parts each seem to need the other, or nothing can be tested until everything is built. Parnas (1979) looks at a
relation he calls *uses*: A uses B when A's correct functioning may depend on a correct B. That is not the same as A
calling B. Keep it free of loops, and each level becomes a subset that can be tested and used alone. A may use B when
all four of these hold:

- A is essentially simpler because it uses B;
- B is not substantially more complex because it does not use A;
- some useful subset contains B and not A;
- no conceivably useful subset contains A but not B.

Where two would each gain from using the other, split one of them in two. The four conditions are Parnas's alone. Three
independent studies of eroding systems do list dependency cycles as a sign of poor architecture (Nayebi et al. 2019, Le
et al. 2021, Li et al. 2022), though they mean cycles in the code's structure, which is a related thing and not the same
one.

There is a failure on each side. Parts made too independent duplicate work, and the erosion studies count duplicated
functionality as a symptom. Parts that use each other without restraint leave nothing usable until everything works.
Being able to test or understand a part by itself is one of the purposes of a boundary: Dijkstra built THE so that the
states of each testing stage could be listed and tried, and in Cockburn's article on ports (2005) and Slater's study
(2025) isolated testing is what the boundary buys.

Draw three structures separately, since they need not coincide: modules, which are work assignments; uses, which
determines the subsets that can run; and processes at run time, which have no simple relation to modules (Parnas,
Clements and Weiss 1985). And because a module is someone's work, the way the people involved communicate shapes which
boundaries the design can reach.

## 4. When a boundary is not worth it

A boundary for an anticipated change costs design effort now. Parnas (1979) separates generality, usable unchanged and
paid for at run time, from flexibility, easily changed and paid for at design time, and asks that the choice be
conscious. Writing full module specifications usually pays only when a wide family of programs is expected (Parnas
1976). If nobody can name the change, we would keep the plain code.

Expect to be wrong at first. Several independent authors say the first division is rarely right. Which changes are
likely is judged from experience, there are heuristics for it and no procedure, and Parnas says no magic technique
handles the unanticipated ones.

Size matters as well. On the software of the A-7E aircraft, hiding decisions needed additional ideas beyond a dozen or
so modules, and with hundreds the designers added a module guide, so that one could find which modules a change affects
(Parnas, Clements and Weiss 1985). How many modules, layers or ports to draw, and when speed justifies moving a
boundary, are left open by everyone we read.

For a core that others share, two authors pull different ways. Gabriel (1991) would leave out any capability whose
simple implementation and simple interface conflict. Parnas (1979) sets aside kernels that assume a nucleus in every
member of a family, since he knows of no feature that is always needed. `layering.md` has this question.

All of this rests on worked examples, one large project, judgment and correlation, and the published cases of hexagonal
architecture are a handful. We found nothing that measures whether a check made before building predicts how the
structure holds up later.

## 5. Keeping it once the code exists

A boundary may not show in the code. Two decompositions could be identical once assembled, so where the separation is
not clear in the final code, keep a representation mapped to it (Parnas 1972). Ali et al. (2018) reject recovering the
architecture from eroded code as a basis for checking consistency, because the recovered one is flawed; Le et al. (2021)
do find design smells in recovered architectures. On our reading, poor structure can be found without a plan, and a
departure from intent only with one. Some of what matters lies outside the source of any one language: services,
injection, metadata, reused components.

Structure erodes under ordinary change unless work is done against it, often unnoticed (`stress-and-decay.md` §1).
Declaring a boundary does not reliably hold it. Cockburn describes a layer promised to be free of logic which, with no
way to detect violations, is cluttered within years. In one pilot of 15 runs, a small model told by its prompt that it
MUST keep the domain boundary broke it in four runs of five, while GPT-5.1 kept it in every run (Slater 2025). So put a
check at or near the change, beside a periodic measurement; `ports-and-adapters.md` has the check. Two measurements are
in use, both after the fact: propagation cost, the share of files a change could reach, which means something only in
comparison (MacCormack et al. 2006), and files that keep changing together though nothing in the structure links them
(Nayebi et al. 2019).

Repair is costly and rarely funded. Its cost is hard to quantify, customers seldom see the decay, and people are
reluctant to disturb coupled code that works.

## 6. Tests

Most come from one author or one project and carry that weight. The numbered ones are asked first in `review.md`.

Before code exists:

- **1.** List the difficult decisions and the likely changes, including the kinds Parnas advises hiding: a data
  structure with its procedures, a calling sequence, control-block formats, character codes and orderings, the
  processing sequence. Which one module hides each? A decision known to two modules fails, and so does a module that
  hides none.
- **4.** Tabulate the candidate divisions against the changes the system may face and count the modules each change
  touches. Which candidate is cheapest for the changes most likely in this use? Treat the result as an approximation.
- **7.** For each fact an interface reveals (an order, a format, a timing, a partner's identity), does some user need
  it? How many components name another's identity, and would change with it?
- **9.** Draw *uses* among programs, not calls and not modules. Is it free of loops, and does each use meet the four
  conditions of §3?
- **15.** Can each testing stage list its states and try them all? Does the component run under a test driver with
  in-memory substitutes, no UI and no database?
- Can each module be described by what it hides, without mentioning its role or facilities? On the A-7E project, modules
  described by their roles ended up without clear responsibilities.
- Are the modules the steps of the processing, passing a shared format? Which likely change would then reach all of
  them?
- Does a likely change touch no interface, a less likely one only the interfaces of small, little-used modules, and only
  a very unlikely one a widely used interface?
- Which programs does each early decision exclude, and is any of them wanted?
- Is every property a user's correctness argument needs stated, and nothing more?
- What is the smallest useful subset, what are the smallest increments, and is each level usable and testable?
- Are modules, uses and processes drawn separately?
- Does an interaction that users need have to cross a proposed layer? (From one industrial case.)
- Which elements work together in a user's task, a data flow or a feature? Where two units need a common part, is it a
  unit of its own, duplicated, or forced into one of them? (Our reading of Alexander.)
- Do independently built components implement the same primitive separately?
- Did the division come from a flowchart, the organization chart or the first grouping thought of, and has it then been
  checked against the likely changes? (Our reading.)

Once code and history exist:

- Is the intended structure stated and mapped to the code, so that a dependency in one and missing from the other gets
  reported?
- Do structurally independent modules keep changing together? Do components or packages form a cycle?
- Is propagation cost compared with the previous version or a similar system? Are located flaws counted before and after
  a change? (The second is our reading.)
- Is a forbidden dependency flagged while the code is written and blocked at submission? Does accepting generated code
  include an architecture check, beyond passing tests?
- Does the analysis cover injection, other languages, service calls, metadata and database access?
