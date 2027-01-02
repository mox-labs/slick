# Layers and the core

What a shared core should hold, how it ages, where it is attacked and bypassed, and how layers of different speed divide
the work. Open it when many parts will build on one thing (a kernel, a protocol, a shared type set, a registry and its
envelope), or when deciding what goes into that thing and what stays above it.

Nearly all of this was worked out for networks, biology and control, and carrying it over to software components is our
own step. We found no controlled study of software cores, and nobody gives a method for designing one. Below, *proved*
means a theorem within a stated model, *measured* an experiment or a simulation, and *argued* that the authors make a
case. Each section ends with what we take from it, which no author states.

## 1. A core earns its place against named applications

A core grows because each addition looks useful to someone. The difficulty is that every addition asks more of whatever
implements it. Beck (2019) proved this for layers described formally: a weaker specification can be implemented by more
things, and supports fewer applications. So he asks for the weakest one that is still sufficient for a named set of
necessary applications, and calls it minimally sufficient. What can be done above the core stays out of it. He argues
that fault detection, policy and the placement of data belong above, and reads the end-to-end principle as the same
rule. He gives no way of choosing the applications or designing the layer, and calls that an art.

The other temptation is to fit the core to the uses already known. Beck (2019), Alderson and Doyle (2010) and Doyle and
Csete (2011) argue instead for a few independent primitives whose combinations nobody planned: a few rules that everyone
keeps are what leaves everyone else free. All of them argue it and none proves it.

**What we take from it.** Write down the applications first, from real components. Then ask of each primitive which of
them fails without it. One that no application needs, or whose work an application can do for itself, goes above. What
belongs in the mechanism and what in policy is in `composition-root.md`, which comes to a similar rule from operating
systems.

## 2. Get the core right early, then grow beside it

It is easy to expect that a mediocre core can be replaced later. In simulations of layered networks, where parts are
born, compete and die, an hourglass forms, and the parts at its waist become practically irreplaceable because so much
depends on them. They are often not the best of their kind (Akhshabi and Dovrolis 2011). A simulation of evolving
biological networks found the same hardening, with the nodes at the waist among the oldest (Friedlander et al. 2015).

Akhshabi and Dovrolis argue that several general services which do not overlap keep a waist able to change. Beck (2019)
argues that strict rules against adding to it protect its reach and also harden it. Doyle and Csete (2011) argue that
waists persist for a long time while the layers beside them change fast.

**What we take from it.** What is in the core when others arrive is kept by their arrival, good or not, so its first
version deserves the most rehearsal against likely changes (`boundary.md`). After that it grows by addition beside it,
as any published interface does (`interface.md`). We expect two general registries to go on changing more easily than
one registry with two jobs.

## 3. Expect bypass, and name the escape hatches

We would not expect a rule that everything goes through the core to hold by itself. Sabrin and Dovrolis (2017) measured six real
dependency networks, software call graphs among them. All were hourglasses by their measure (above 0.75), with a core of
0.1 to 1% of the nodes, and still 5 to 20% of the paths from a source to a target went around the core. Those paths
touched about 20 to 80% of the nodes. This describes the shape of the networks. It does not show what caused it, though
in their model a preference for reusing recent modules of similar complexity produces an hourglass, and copying existing
links does not.

**What we take from it.** A design that forbids bypass is likely to be bypassed anyway, where nobody sees it. One that
names its escape hatches keeps them visible and open to checking. A port too narrow for its most demanding user is one
way in, and we have seen it once: in matrix, which runs agents and models for us, an agent runtime needed a conversation and tools, the
model port took a single prompt, and the runtime went around it (`adaptable.md`, `ports-and-adapters.md`).

## 4. The shared core is where gaming lands

What everybody trusts is worth subverting. Alderson and Doyle (2010) and Doyle and Csete (2011) argue that the typical
weakness of a universal waist is that its shared protocol gets hijacked. Doyle et al. (2005) describe the Internet
failing through components that misuse the very mechanisms that make it robust. Beck (2019) adds that a weak, open waist
with no limits on resources invites denial of service, and a change to something at the waist reaches many things at
once (Friedlander et al. 2015). More generally, robustness against expected disturbances is argued to cost fragility
against new ones (Carlson and Doyle 2002). That trade is proved only for linear feedback (Csete and Doyle 2002).

**What we take from it.** In a component system the trusted thing is a manifest field, or a validator's pass, and the
likely abuse is an artifact that satisfies the check without doing what the check stands for. Where one party writes
both the artifact and the test that accepts it, the check is only as good as that party. So a check at the core needs
something to compare with that the producer did not write.

## 5. What crosses a layer coordinates a decision

Layers are often drawn by habit. Chiang, Low, Calderbank and Doyle (2007) show, for problems of sharing out network
capacity, that a layering is one way of splitting a single problem, and that what passes between layers is what
coordinates the split: an allocation handed down, or a price. That part is proved by construction, for those problems.
They argue that the same problem can be split in many ways, each with its own overhead, and that keeping each layer to
its own variables buys scale and room to change at some risk to the stability of the whole.

**What we take from it.** Ask of each thing that crosses a boundary which decision it coordinates, and which side owns
that decision. A crossing nobody owns is one both sides will change.

## 6. A fast deterministic layer under a slow judging one

One part is fast and rough, another slow and careful, and neither will do alone. Nakahira et al. (2021) studied this in
human movement, where a quick reflex works under slow planning. With small, independent disturbances, they proved that
the lower bounds on the two layers' worst errors add up, and the combined errors they measured correlated with the sum of the
separate ones (r = 0.57). The pair is fast and accurate though neither part is both. This stops holding
when disturbances are large or interact. They also argue that predictable work moves down to the fast layer as it is
learned. Matni, Ames and Doyle (2024) argue that the upper layer's picture breaks when it asks for more than the lower
one can follow, and give no method for how many layers to have or what should cross between them.

**What we take from it.** Rules, a layer map or a validator under a model's judgment have this shape. The judgment goes
wrong when it relies on the checks for something they cannot check, which is why a check should say what it covered. And
a review question that keeps coming back is a candidate for a rule (`checks.md`).

## 7. Questions to ask of a design

The ids are the ones `review.md` uses. Most of these turn what we took from each section into a question, so a verdict on
them rests on our reading.

- **TL1. The named applications.** Is the set of necessary applications written down, from real components, before the
  core's primitives are chosen?
- **TL2. Each primitive's rent.** Which of those applications fails without this primitive, and could it do the job
  above the core instead?
- Does the work of any two primitives overlap, so that there are two ways to build the same thing?
- Is the core's growth stated as addition beside it (a new service, a new type URL), with no planned change inside?
- Does one core service carry two jobs that could be two general ones?
- **TL6. Escape hatches.** Which paths are expected to go around the core, and is each named, so that its use is
  visible?
- For every check at the core, who wrote what it compares against? Is it the party whose artifact is being checked?
- For each thing that crosses a layer, which decision does it coordinate, and which side owns it?
- Which judgments are fast and deterministic, and which slow? Does the slow layer ever rely on the fast one for what it
  cannot check?
- Which review question has come back often enough to become a rule?
