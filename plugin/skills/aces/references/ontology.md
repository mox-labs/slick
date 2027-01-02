# Naming the things

What the things are, what makes each one itself, which are kinds and which are only roles, what contains what, and which
names lead anywhere. Open this before cutting a boundary, or when two readers mean different things by one word.

The support is thinner here than on other pages. The authors cited speak of structure, types and references and touch
these questions from the side. We have not worked through the books that take kinds and identity as their subject (§7).
Much of this page is therefore our own practice, and says so.

## 1. What the things are

A first list of things is usually a list of nouns, and some of them will only be fields. Liskov and Zilles (1974) give a
way to tell: an abstract data type is a class of objects completely characterized by the operations available on them,
and its user is concerned only with the behaviour those operations capture. So name the operations first. A thing with
none of its own is a field of another thing, or a name.

Look for few kinds, each recurring. Simon (1962) observed that hierarchies are usually built from few kinds of
subsystems, so that a small alphabet can often describe them economically.

Then separate parts from the connections between them. Garlan and Shaw (1993) describe an architecture as components and
the connectors between them, and a style as a vocabulary of both with constraints on how they combine. In their view
inheritance is not a connector, because it defines no interaction. Kay (1998) held that the key to systems that grow is
much more in how modules communicate than in their internals.

A fixed list of types can also be too tight. Perry and Wolf (1992) found that it "appears rather restrictive" and that
type schemes of their time did not capture properties an application cares about; they describe elements by properties
instead. We would choose that when what matters is a state the data must be in before someone may use it, and no
type says so.

Ask:

- **O1.** What does the component deal in, and which operations characterize each thing? Which have none?
- Are the kinds few, and does each recur?
- Which of the things are really connections between parts? Does any relation in the list define no interaction?

## 2. A kind, a role or a configuration

Making something a kind is easy, and every reader then carries another case. slick's manifest format has a rule for
this: a new kind is admitted only if some judgment other than parsing must branch on it, and could not be made from
configuration of an existing kind. If translating the candidate into a capability with some configuration keeps every
verdict, it is not a kind. A kind there decides the shape of the payload and nothing else, and in particular it never
earns looser treatment. As a general test this is our practice.

Three habits produce false kinds. One is naming by role: on the A-7E project, modules described by their roles lacked
clear responsibilities, and the design had to be revised (Parnas, Clements and Weiss 1985). Another is grouping by a
shared name, to which Alexander (1965) traces one city plan he thought wrong. The third is building a supertype after
the fact. Liskov (1987) concluded that a hierarchy used for polymorphism fits best when the supertype is invented first;
where the relation is noticed once the types exist, grouping them by the operations needed, or passing procedures as
arguments, is probably better. Liskov and Wing (1994) show one more way out: integers of different sizes, none a subtype
of another, can be related by placing them under a virtual supertype.

It helps when being a kind is declared. Python's PEP 544 has a protocol marked explicitly, so that no class becomes one
by accident because its base happens to be one.

Ask:

- **O4.** For each candidate kind, which judgment other than parsing branches on it, and could not branch on the
  configuration of an existing kind? If none can be named, it is configuration.
- Is each candidate described by what it hides, or only by its role? Does any grouping rest only on a shared name?
- Can a thing stop being of this kind and remain the same thing? Then the kind is a role, or a state. (Our practice.)

## 3. What makes each thing itself

This is the question when the same thing may arrive twice, when a reader holds a reference to something that changed, or
when two descriptions differ only in form. Three answers come up.

Its content. A document is its content, so a digest suits it. An earlier slick identified a component by a SHA-256 over
the canonical form of its manifest, with no `id` field, so that key order, whitespace, and an empty collection against an
absent field could not move the digest. A revision named the digests it replaced under `supersedes`.

What happened. A count of a shelf, a payment or a reading is the same one because of who, where, what and when, however
it was delivered. In a small trial of ours, two of three designs for a stock counter took the digest of a whole file as
the identity of a count. The same file sent twice was caught. A file holding three old rows and one new one would have
counted the three again, and a true recount that found the same numbers would have been dropped. If the source gives
nothing to tell two events apart, that is a question for whoever runs it, and no digest answers it. (Our practice.)

A name that some authority keeps valid. Fielding (2000) defines a resource as a mapping that varies over time, not the
thing it currently points to, and has the naming authority keep the meaning of the mapping valid. Google's AIP-180 says
a resource must not change its name, even across major versions. Kubernetes gives every object a kind, apiVersion, name
and uid, and tells clients to treat its resourceVersion as opaque.

Identity travels. An object has to know whom it calls, so a change of identity reaches every caller, while filters and
event announcers do not know their partners (Garlan and Shaw 1993). So an identifier that encodes an implementation
choice is costly, because a reimplementation cannot then replace the old one. On our reading this happened to Liedtke's
microkernel: the bit structure of the identifiers it handed out changed with the next processor, and the new kernel
could not simply replace the old.

Equality needs its own answer. Liskov and Wing (1994) give objects unique identity, and point out that two which differ
only in the state a subtype adds ought to be equal when seen as the supertype, so several equality methods may be
needed.

Ask:

- **O8.** For each thing, what makes two of them the same: their content, what happened, an identifier minted for it, or
  a name an authority keeps valid? Is it written down? (Our practice.)
- Do two descriptions that differ only in form name the same thing? Is ambiguity refused, or guessed at?
- When a thing changes, is it the same thing revised or a new one that replaces it, and does the design say which? (Our
  practice.)
- Does any identifier handed out encode an implementation choice? (Our reading.)

## 4. Containment and reference

A tree is the easy drawing, and it hides overlap. In a tree any two sets are nested or disjoint; in what Alexander
(1965) calls a semilattice, where two sets in the collection overlap, the overlap is in the collection too. A tree fits
where parts of different units interact only through their units as wholes, which is Alexander's condition, or only in
aggregate, which is Simon's (1962). The two disagree on how often that holds. Applying either to software is our
reading, and there is no general method for overlap.

Then ask of each relation whether the part lives and dies with the whole. A slick flow contains its steps, and refers
to components by the type of their config, with no location in the document. A reference is weaker. Kubernetes names such a field `{field}Ref`,
and tells its controllers to assume that the thing referred to may change version or may not exist; object references
should usually stay within their namespace. Google's AIP-121 asks that references and parent links form no cycle,
because cycles complicate the order of creation and deletion; references that are output only are exempt.

Ask:

- Does any task, data flow or feature need parts of two units? Where two units need a common part, is it its own unit,
  duplicated, or forced into one of them? (Our reading.)
- **O13.** For each relation, is it containment, the part pinned and ending with the whole, or reference, where the
  other may change or vanish? For each reference, what happens when the other is absent? (Our practice, after
  Kubernetes.)
- Are the references free of cycles? If one is kept, is its creation and deletion order stated?

## 5. Which names lead anywhere

People resolve by whatever name they can see, and with enough users every observable behaviour is depended on (Hyrum's
Law). So say of each name whether anything may be found by it. In slick a component's `name` is not unique and nothing
may resolve by it; fetching by name and trusting by location are ruled out, and the root of a type URL is a convention
that is never fetched.

Where names do resolve, somebody has to arbitrate. For Python plugins the host typically names the kind a plugin meets,
under a prefix it owns. Python's importlib.metadata leaves group and name to the package author, and MCP fixes the kinds
in the protocol. A name can also carry power. Saltzer and Schroeder (1975) count it a gain to keep naming apart from
authorization, and Miller (2006) argues that designation and permission belong together; the two are not reconciled.
Either way, a registry that maps guessable names to components is open only to trusted callers, or its openness is
stated as a trade-off.

Leave users some names of their own. Kubernetes labels are theirs, so that they can apply an arbitrary ontology.

Ask:

- For each name, does anything resolve by it? If so, who settles collisions and who may register?
- For each name that nothing resolves by, is that said, so that no one starts to? (Our practice.)

## 6. What must change together, and where two models meet

These are the names domain-driven design uses (Evans 2003). The section is common practice, written from general
knowledge and not checked against his book.

An *entity* stays itself while its content changes: a job, whatever its schedule. A *value* is its content: a schedule,
a span of time. Values are made whole, checked as they are made, and replaced, never edited, so they can be shared
without fear. Most things turn out to be values, and it is a relief when they do.

Some rules hold over several things at once: a run has one ending, an order's lines sum to its total. Those things form
a consistency boundary, or *aggregate*. They change in one step, through the one among them that keeps the rule, and a
store saves them together. Anything outside is named by reference and may be a little behind. Draw it as small as the
rule allows, since everything inside waits for everything else.

One word can mean different things in two places (*bounded contexts*): a "run" to a scheduler, a "run" to a billing
system. Each keeps its own. Where they meet, an adapter translates, and the side that would be hurt by the other's
changes is the side that keeps the translator, an *anticorruption layer*. A single shared model serves neither well, and
ties the two together.

Ask:

- **O17.** Which rules span more than one thing, what single change keeps each, and does a port let someone save half of
  it?
- **O18.** Does a word mean two things across a boundary, and where is it translated?

## 7. Where this page stops

For a hard question of kinds or identity, go to the works themselves: Guarino and Welty's OntoClean (2002), which works
with rigidity, identity and unity, and Kent's *Data and Reality*. We have not drawn on them, and nothing above speaks
for them. Whether a division finds structure or imposes it is also open: Simon declines to settle where hierarchy lies,
and Alexander suggests the mind imposes trees.
