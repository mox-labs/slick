# Composing, nesting and feedback

When a composite is well defined, what nesting one inside another costs, how a loop or a backward flow can be wired so
that the whole still means something, and what a check made before anything runs can and cannot promise. Open it when
designing a flow, a composite component or a construction graph, and when a design wants a loop, a critic or a retry.

The results come from mathematicians who study how systems compose: games, learning, dynamical systems, wiring diagrams.
They are proofs and constructions, each under stated assumptions that a real composition may not meet. Nothing here was
measured, and none of it is about models as parts. What carries over is the conditions, and carrying them over to
components is our own step: each section ends with what we take from it, which no author states. What models do with
compositions is in `../../aces/references/model-readable.md`.

## 1. A composite is the same kind of thing as its parts

The question comes up when a flow is about to be used inside another: nest it, or copy its members into the larger one?
The two can differ in meaning, and then a check of one says nothing of the other.

They agree when the meaning of a whole is built up from the wiring in the same way at every level. This has been proved
for several kinds of system: economic games (Ghani et al. 2016; Bolt, Hedges and Zahn 2019; Atkey et al. 2021), learning
by gradient descent, where training the composite equals composing parts trained locally (Fong, Spivak and Tuyéras 2017;
Cruttwell et al. 2021), and dynamical systems (Vagner, Spivak and Lerman 2014; Libkind et al. 2021; Myers 2023, in
draft). Because a composite is then the same kind of thing as its parts, it can go anywhere a part can, and evaluating
it level by level gives the same result as flattening it first. In Spivak's words (2013), "a wiring diagram of wiring
diagrams is a wiring diagram". Each result has its conditions, for instance that ports are typed and matched one to one,
and a design has to make those true.

**What we take from it.** If a flow shows its parent the same kind of interface a component does, what it requires and
what it provides, and every check works part by part, then nesting and flattening get the same verdict and the choice is
one of presentation. A composite that exposes something its parts never declared has broken this. For the same reason a
root's construction graph can take the checks a flow takes.

## 2. Two directions, each typed

A critic's feedback or a retry signal goes back upstream. The easy way is to tuck it into a field of the forward
payload, or let it travel by a side channel, and then the wiring cannot see it and no check covers it.

In the mathematics a part that works both ways is a pair, a forward map and a backward one, each with its own types at
the boundary, and composing two such parts has to match both (Ghani et al. 2016; Bolt, Hedges and Zahn 2019; Cruttwell
et al. 2021; Niu and Spivak 2023; Riley 2018). Riley also shows that parts whose two directions obey certain laws of
agreement keep them when composed.

**What we take from it.** Declare the backward flow as its own pair of requires and provides. The composition then stays
checkable in both directions.

## 3. Feedback is wiring with a rule

A loop can be drawn in any diagram. Whether it means anything depends on a rule about what is fed back. Each of these
frameworks has one. For open dynamical systems, Vagner, Spivak and Lerman (2014) assume that outputs depend on a
system's state and not directly on its inputs, which is what allows an output to be wired back to an input. In open
games, feedback to earlier players goes through wires that bend backward, and forward loops are not allowed (Ghani et
al. 2016). Myers (2023) computes what a closed loop settles to from the steady states of its parts. Capucci et al.
(2021) treat a loop in learning as a controller wired to a parameter.

**What we take from it.** What a loop feeds back should depend on what was already written, and never on the input it
feeds in the same step. A check can ask exactly that. Two further habits are our own practice, and nothing above proves
them. A loop is declared, named as a loop with its entry, and not left to be discovered from the wiring. And it is
bounded: it states a limit on its turns and what happens when the limit is reached. The proofs say a loop is well
defined, and not that it ends, which is why we ask for the bound (`../../aces/references/stress-and-decay.md` is about
limiting losses).

slick's own loop follows this. It runs a set number of rounds, each round sees what the earlier ones wrote, and `slick --skill`
says how the installed version writes one.

## 4. A check before running proves fit, never behaviour

A passed check is easily read as "this works". In all of these frameworks composing needs the types at the joints to
match. We know of one implementation that checks this mechanically before anything runs, the AlgebraicJulia library
(Libkind et al. 2021). The types say that the wires fit. They say nothing of what flows through them.

And a whole can do what none of its parts does. Myers (2023) proves that new behaviour can appear in a composite. In
games, moves that are best for each part need not be best for the whole (Ghani et al. 2016). Learners that compose come
with no guarantee that they converge (Fong, Spivak and Tuyéras 2017). Smithe (2021) says the nesting of systems with
adjustable parameters is not yet well understood.

**What we take from it.** A verdict on a wiring says that the wires fit, and should always say that this is all it
covered. Behaviour has to be observed by running the thing, and `../../aces/references/observability.md` is how a
component makes its running visible. That a model inside a composite can surprise in the same way is our inference.

## 5. Each part needs its context

As we read it, parts that each do their best can still add up to something poor when one of them is missing what the others know. In
open games the best response of a composite is defined as each part responding best to the context that the rest gives
it. For two kinds of game, those with simultaneous moves and balanced ones played in sequence, this is proved to give
exactly the equilibria that game theory already knew (Ghani et al. 2016; Bolt, Hedges and Zahn 2019; see also Capucci et
al. 2021 and Atkey et al. 2021).

**What we take from it.** What a component requires is its statement of the context it needs. A part that reaches for
context it did not declare is one the composite cannot reason about.

## 6. Questions to ask of a design

The ids are the ones the `aces` skill's `review.md` uses.

- **TC1. Same kind.** Does every composite show its parent the same kind of interface a component does, requirements and
  provisions, with nothing exposed that its parts left undeclared?
- Does every check work part by part, so that a nested composite and its flattened form get the same verdict? A check
  that works only on the flat form fails this.
- Which conditions does the composition rely on (typed ports matched one to one, a fixed order), and does the composer
  enforce them or only assume them?
- Is every signal that goes upstream (feedback, retry, critique) declared as its own typed direction, and never hidden
  in a field of the forward payload?
- **TC5. Loop declared.** Is every loop named in the composition, with its entry, and not inferred from the wiring?
- **TC6. Loop well defined.** Does what each loop feeds back depend only on state already written, never on the input it
  feeds in the same step?
- **TC7. Loop bounded.** Does each loop state its limit, and what the composite does when the limit is reached?
- **TC8. Coverage stated.** Does every verdict given before running say what it checked (fit) and what it did not
  (behaviour), and is the behaviour observed somewhere?
- Does every part declare the context it needs from the rest, and read nothing it did not declare?
