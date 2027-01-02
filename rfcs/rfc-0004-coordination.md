# RFC-0004: slick coordination

- Feature Name: `coordination`
- Start Date: 2026-12-29. Rewritten 2027-01-01
- Status: draft, built in the 0.4.0 alpha for one process. The semantics is modelled and proved in Lean (`formal/`),
  and the Rust agrees with it under test. Most rules here are proposals (see "Decisions")

## Summary

Flows and people work on the same things without having been written to fit each other. They meet on a
channel, which keeps everything put on it, in one order, with who put it there and what it is about. A
flow opened on a channel is live. It waits for what it requires, works once on each set of entries
that belongs together, and puts what it provides back on the channel, where the next flow finds it.

This RFC says which entries belong together, when a live flow runs, what it is given, what the others
see, and what can be promised about all of it. It is built on RFC-0003: each time a live flow works
is a run in that RFC's sense, and what is proved there of any run holds of it.

It replaces a first version, in which a circuit was a document that joined flows by ports. Flows are now
all that anybody writes.

## Motivation

Work gets lost between steps that nobody joined. A draft is written and nobody starts the review. An
approval comes in and nobody ships. A person holds such things together by remembering them, and so does
an agent, and both forget. What is needed is that the work is picked up because it is there.

Four things a flow alone cannot do:

- **Wait for somebody.** A person approves when they get to it. They are not a step, and no check can
  place them in an order.
- **Join flows made apart.** A review flow and a release flow, by two authors, where the release begins
  once there is an approval.
- **Go round until it is right.** A writer and a reviewer, for as many rounds as it takes.
- **Outlast a run.** What was made stays there for whoever comes next.

The danger is known from systems in which everyone reads and writes one shared store: nobody can say
what a part depends on, and the approval of one draft releases another. So a live flow still declares
what it requires and provides, and slick decides what belongs together by what each entry says it is
about.

## Guide-level explanation

### A flow on a channel

A flow is opened on a channel under a name. From then on nobody has to call it:

```text
draft-writer   requires ticket                      provides draft
reviewer       requires ticket, draft               provides review
shipper        requires ticket, draft, approval     provides sent
```

Somebody posts a ticket. The writer starts on it, and its draft goes on the channel, about that ticket.
The reviewer requires a ticket and a draft of it, and now there is one. A person reads the review and
posts an approval, about the draft. That completes what the shipper requires.

A live flow is a circuit. That is a word for what the host has running, as a filter chain is in a
gateway. Nobody writes a circuit.

### What an entry is about

Each entry names the entries it is about. A person's screen fills that in: the draft they were looking
at when they pressed approve. For a flow slick fills it in: the entries its run was given. So each entry
leads back to where it came from, through any number of steps.

### What belongs together

Somebody posts a ticket, and two drafts are written for it. A person approves the first. All five
entries below were played through the Lean program, with made-up content:

| Place | Who | What | About |
|---|---|---|---|
| 0 | user | ticket | |
| 1 | alice | draft v1 | 0 |
| 2 | carol | draft v2 | 0 |
| 3 | bob | approval | 0, 1 |
| 4 | ship | sent: v1 | 0, 1, 3 |

The shipper works once, with v1. The set with v2 and the approval does not belong together, since the
approval leads back to another draft. An approval of one draft does not release another.

The first name a flow requires is the thing its work is about, and all the rest has to lead back to it.
So the order of the names is part of what the flow says: the ticket first, then the draft, then the
approval of it.

### Going round

A writer that requires a draft and a review of it, and provides a draft, makes the next version each
time somebody reviews. Here the shipper requires a draft and its approval. Played through the same program:

| Place | Who | What | About |
|---|---|---|---|
| 0 | ann | draft 1 | |
| 1 | bob | review: no | 0 |
| 2 | writer | draft 2 | 0, 1 |
| 3 | bob | review: still no | 2 |
| 4 | writer | draft 3 | 2, 3 |
| 5 | bob | approval | 4 |
| 6 | ship | sent: draft 3 | 4, 5 |

Nobody said beforehand how many rounds there would be. Each round is a run of its own, and the channel
can be read afterwards from top to bottom. The writer's own draft does not set it off: a flow never
starts on a set whose newest entry is its own.

### Checks of a revised draft

A test of draft 1 fails, and draft 2 is made from that failure. Then draft 2 passes the test, and a legal
check of it comes back fine. A shipper that requires a draft, a test and a legal check works on draft 2, the
pass and the legal check. The legal check looked at draft 2, and draft 2 happens to come from a failed test.
That failure is the draft's history and no finding of the legal check, so it does not stand in the way.

### When nothing comes

If a step is given up on, the channel says so: it keeps how every step ended, next to the entries. Nothing
starts because of that, and it is there for whoever wonders why nothing came. So for any result that is
missing there is a run to point at, and a step in it that is still out with somebody, was skipped, or
left something out.

### Agents, people and many at once

Each set of entries is worked on once, and sets do not wait for each other. Ten tickets are ten pieces
of work, and how many go at the same time is the host's to choose. An agent launched for one of them is a
step in a run, and the run's ending is on the channel like any other.

## Reference-level explanation

### 1. What is written

Flows, as in RFC-0003, and nothing else. There is no document for a circuit. A host opens a flow on a
channel, and gives it a name there.

```protobuf
// One thing put on a channel. It is never changed or removed.
message Entry {
  // Its place on the channel. The channel gives it.
  uint64 sequence = 1;
  // Who put it there. For a flow slick writes it. For anyone else the host says who it is, and nobody can
  // take a flow's name.
  string author = 2;
  // A type URL or a condition's name, as on a frame.
  string name = 3;
  google.protobuf.Any value = 4;
  // The places of the entries this one is about. Each is on the channel already.
  repeated uint64 about = 5;
}

// How a step ended, kept on the channel beside the entries. It starts nothing.
message Ending {
  Work work = 1;
  // The step's id in its run, as RFC-0003 writes it: `panel/draft#r2`.
  string id = 2;
  oneof how {
    // What the step gave, including what the flow does not provide.
    Results wrote = 3;
    // What was chosen from the frames it was handed.
    Results chose = 4;
    // The host gave up on it, and why.
    Skipped skipped = 5;
  }
}

// What a flow works on, once: one entry for each name it requires, which belong together.
message Work {
  // The flow's name on the channel.
  string flow = 1;
  // The places of the entries, in the order the flow requires their names.
  repeated uint64 given = 2;
}

message Results {
  // As in RFC-0002.
  repeated Frame frames = 1;
}

message Skipped {
  // The step's id, and the attempt that was skipped.
  string id = 1;
  uint32 attempt = 2;
  // `failed`, `unanswered` or `stopped`.
  string reason = 3;
  // What the host says about it, such as the error's text.
  string message = 4;
}
```

These messages are proposed. An entry carries no time, since no rule reads one.

### 2. What is work for a flow

An entry **goes back to** itself, to what it is about, to what that is about, and so on. Of the entries of
one name that it goes back to, a **latest** is one that no other of them goes back to.

The work of a flow that requires `r₁ … rₙ` is every choice of one entry for each name in which:

1. every entry goes back to the one for `r₁`, and that one is a latest `r₁` it goes back to;
2. take two entries of the choice, `x` and `y`. If `x` goes back to an entry of `y`'s name without going through
   another entry of the choice, then `y` is a latest of its name among all that `x` goes back to, by any way.
   This is not asked where `y` is required after `x` and goes back to `x`;
3. the newest entry of the choice was not written by the flow itself.

Both exceptions in the second rule are for going round. A new draft goes back to the review of the draft before
it. It still belongs with its own review, which goes back to it: that is the last sentence. And it still
belongs with that review and a legal check together, though the legal check reaches the old review through
the new draft, and what it reaches through another of the choice is for that one to answer for.

An entry about two drafts at once has two latest drafts, and belongs with each.

### 3. The turns

The state is what is on the channel, how steps ended, and for each flow and each of its sets of entries the
run there, if it has started, with how many of its results have gone out.

| Turn | Who | Allowed when | What it does |
|---|---|---|---|
| post | anyone who is not a flow here | what it is about is there | adds an entry at the end |
| start | slick | the set is work for the flow, and has had no run | starts a run from a board with those entries and nothing else, in the order the flow requires their names, each written by its author |
| inside | slick, or whoever has the step | RFC-0003 allows the move | the run makes it. If a step ended, the channel keeps how |
| publish | slick | the run has added a frame, of a name the flow provides, that has not gone out. What it was given does not count | adds it at the end, about the entries the run was given. Frames go out in board order |

Turns of different runs can come in any order. What a run is given is settled when it starts, and
whatever arrives later is for another run. Where a flow has an `Integrate` with `Last` or `All`, slick makes the
turns inside that end it: it hands the step out as an attempt and completes it by choosing, and the channel keeps
that ending. The model of a channel leaves those turns to whoever has the step, and its program makes them.

In Lean, the turn that starts a run:

```lean
| start (hu : K[i]? = some u) (hg : g ∈ work u w.log) (hp : w.pass i g = none) :
    Turn K w (.start i g) { w with pass := w.set i g ⟨.start, 0⟩ }
```

### 4. The check

| Code | The problem |
|---|---|
| `duplicate-name` | two flows on the channel have one name, so an entry's author would not say which |
| `requires-nothing` | a flow requires nothing, so nothing would ever start it |
| `requires-twice` | a flow requires one name twice |
| `flow-invalid` | a flow does not pass the check of RFC-0003 |

Two more things are told, and neither stops anybody:

- **whether flows feed each other in a circle.** Going round is often wanted, and it may not end by
  itself;
- **a hint about order**, when a flow requires a name before another that it comes from, such as a
  review before its draft. It goes by what the flows make: a flow leads from each name it requires to each it
  provides and does not require. It is silent where two names lead to each other, and cannot see what people
  post.

### 5. What is proved

Theorems in `formal/`, with every hypothesis in `RESULTS.md` there. They are about
flows that pass the check, and any state that can be reached from an empty channel.

**What everyone can rely on:**

- **A channel keeps everything,** in its place, and how each step ended too. [`kept`]
- **An entry can be traced.** An entry in a flow's name came from a run of that flow, and is about exactly
  what that run was given. [`holds`]
- **The record is true.** The channel says a step ended in some way exactly when it did. [`on_record`]
- **A live flow's run is a run.** What RFC-0003 promises of any run holds of it. It starts with one frame for
  each name the flow requires. [`holds`, `board_names`]

**Of what belongs together:**

- **It is all about one thing.** All that a run is given goes back to the first of it. [`one_thing`]
- **Versions are not mixed.** If one entry a run is given goes back by itself to the name of one required before
  it, that is a latest it goes back to. [`never_mixed`] The same holds of one required after it, unless that one
  goes back to the first. [`never_mixed_back`]
- **Nothing that fits is missed.** Each choice that follows the rules of section 2 is work, whatever order
  the entries came in. [`picked_up`] In particular a row of entries, each about the one before and about nothing
  outside the row, is work for a flow that requires those names in that order, if the last is somebody else's.
  [`row_picked_up`]
- **It stays so.** Whether a set is work does not change as the channel grows, so reading it late does no
  harm. [`work_stands`, `work_grown`]
- **Once.** A set has at most one run of each flow. [`one_pass`]

**Of getting the work done:**

- **Nothing waits for slick.** When slick can do nothing more by itself, all work has had its run, and each
  run is over or has a step out with somebody. [`answered`] The model of a channel does not know slick's own
  integrators, and counts one that is due among the steps that are out.
- **It provides, or there is a reason.** Of a run that is over, all the flow provides is on the channel, or
  a step of that run was skipped or left out data it declares. [`provides_or_why`]
- **Work gets through a row of flows.** Something is on the channel, and a row of flows can take it on, each
  requiring the latest of what the row has made, with any of what came before in that order, and providing a
  name that is new in the row. No flow follows itself. When slick can do nothing more by itself, the last
  result is there and goes back to what was posted, or one of the runs on the way has a step that is out, was
  skipped, or left something out. [`chain_delivers`]
- **It goes quiet.** If there is no circle of two or more flows that feed each other, the flows cannot go on for ever unless
  somebody posts or a step is tried again. [`goes_quiet`] What slick does by itself comes to rest.
  [`comes_to_rest`] A flow that feeds only itself is no circle here, since its own entries do not start it.

### 6. What a host has to guarantee

The model has one world. Two hosts that read one channel find the same work, and could both start it. So
whoever runs flows from more than one place has to see to it that:

1. a run for a set is started by one host only;
2. one host at a time moves a run on, and attempts are counted across a crash, so that an old attempt
   cannot answer;
3. a step's ending is kept in the same act that ends it, and the first ending of a step stands;
4. each result goes on the channel once, in order.

Within one process these come with the kernel's state. Across machines and languages they are work for
geist.sh, and a store such as NATS JetStream.

### 7. How far this holds of the code

**The model runs.** Every turn its program makes is a turn of section 3 [`turn_sound`], and it refuses none when
step names are distinct, in each flow and in those it uses. [`turn_complete`] How it reads JSON, and the small host in it that plays flows out, are not
proved. The tables above are what it printed.

**The Rust agrees with it, under test.** It is for one process.
On 9,000 random channels (2027-01-01) it and the model agree at every one of 289,992 calls: what is on the
channel, what is waiting, how steps ended, and the refusal when a call is wrong. The random flows require at
most three names. Python and TypeScript reach the same Rust. No flow has run live on a channel with a real
component in it.

**Not covered by the model:** a network, a channel on two machines, a host that stops part way, people
joining or leaving, who may post what, a channel that forgets, what an agent sends before its step ends,
and whether anybody ever answers. `goes_quiet` bounds what happens, and not how long anyone waits.

## Drawbacks

- **The order of `requires` carries meaning.** With the thing in the wrong place the flow never starts,
  and the hint finds only some of these.
- **It rests on what entries say they are about.** An approval posted about the ticket alone goes with every
  draft of it. The screen or the agent that posts has to fill this in well.
- **Only what a flow requires is compared.** A flow that joins a legal check and a budget check of a ticket,
  and does not require the draft, can join checks of two different drafts. If that matters it has to
  require the draft.
- **Each set is work.** Two reviews of a draft give two runs, and approving twice sends twice. The
  component that sends has to notice, or the flow has to be written so that it does not matter.
- **A draft that has been replaced still counts.** It goes with a later entry that is only about the ticket.
- **Every version goes out.** A flow that provides a draft and writes one in each of three rounds puts three on
  the channel, and the next flow works three times. It has to integrate, and provide the condition. See
  RFC-0003, "Unresolved questions".
- **Two comments at once give two drafts.** If Bob and Carol each comment on draft 1, or Carol on the ticket, the
  writer makes one draft for each, and nobody puts the two together.
- **Two things revised apart do not meet.** A test of frontend 1 with backend 1 fails, and each side makes a new
  version from that failure. Frontend 2 was made in sight of backend 1, and backend 2 in sight of frontend 1, so
  slick does not put the two new ones together, and nothing says so. It tests each new one with the old other. What has to change together should be
  one result that holds both. Or the second is made in sight of the first.
- **What is about nothing joins nothing.** A standing policy that applies to every ticket has to be config.
- **One entry of each name.** A flow cannot ask for all the drafts that separate flows made for one ticket.
  Inside one flow, a `Parallel` and `Integrate` can. What `All` gives is still several frames, so to hand them on
  together a component has to make one result of them.
- **A run cannot be steered.** What a person says during a run is for another run.
- **Going round is not bounded.** slick says that it can happen, and the host or a person stops it.
- **Two reviewers of one draft multiply the runs.** Take a writer that requires a draft and a review, and two
  flows that each review every draft. Each draft gets two reviews, each review starts the writer, and two new
  drafts come of it. After five rounds the writer has written 62 drafts. To have two reviews of one draft, put
  both reviewers in one flow, in a `Parallel`, and provide one review made from the two.

## Rationale and alternatives

Two collaborators wrote this RFC, a person and a model. The person is the principal, accountable for
slick. Standings are as in RFC-0002.

### Decisions

| Decision | Why | Standing |
|---|---|---|
| It is called a channel, and what is live on it is a circuit. | A channel says what goes through it, where a room says who is in it, and a circuit is already a flow that is live. | principal, 2026-12-29 |
| A circuit is not written by anybody. A flow is opened, and the live flow is the circuit. | Flows and components are what is configured. A document for the circuit would say the same things twice. | principal, 2026-12-30 |
| A live flow keeps running as long as there is something on the channel for it, and a run is a single pass. | Something new on the channel is new work, and a flow that ended after one pass would miss it. | principal, 2026-12-30 |
| A board may outlast a run. | A person may put frames on a board and run a flow with it. | principal, 2026-12-29. Here it is the channel that outlasts, and each run has a board of its own: proposed |
| A hud watches, and is not a step. | It is updated as things run, and it never ends. | principal, 2026-12-29 |
| Coordination across flows is slick's. Flows across runtimes, and NATS, are geist.sh's. | slick is the primitives. | agreed, 2026-12-31 |
| Entries refer to the entries they are about. | A reference says which entry is meant, where a copy of it or its place could be mistaken for another. | principal, 2026-12-30. That slick fills it in for a flow: proposed |
| How each agent's run ended is on record. | Whoever reads the channel sees what was done, and by whom, and how it ended. | principal, 2026-12-31. That it is kept beside the entries and starts nothing: proposed |
| What belongs together is decided by what entries go back to, with the first name as the thing. | An earlier rule looked one step back and took the newest, and let the approval of one draft release another. Neon found it. | proposed |
| What an entry reaches only through another of the set does not count against it. | Without this, two checks of a draft that was revised after a failed check could never be joined, and nothing shipped. Neon found it on 2027-01-01. | proposed |
| Each set of entries gets one run. | Work is then neither missed nor done twice, and workers need no names of their own. | proposed |
| Only a set whose newest entry is somebody else's starts a flow. | A writer would otherwise answer its own draft for ever. | proposed |
| What a flow provides goes out as it lands. | A board only grows, so nothing that went out is taken back. | proposed |
| Going round is allowed, and reported. | A writer and a reviewer go round until the reviewer approves. | proposed |

### Alternatives not taken

- **A document that joins flows by ports.** That was the first version. Everybody had to write it, and it
  said again what the flows already say.
- **Take the newest entry of each name.** Two people working at once would then get each other's.
- **Match by an id that everybody carries along.** Each component would have to copy it, and one that
  forgets breaks the chain. What an entry is about is filled in by whoever posts it, once.
- **Take entries off the channel when they are used.** Readers would no longer agree on what it holds.
- **Put it all in one flow with a loop.** The number of rounds would have to be known before the start,
  and a person would have to be a step.

## Prior art

Cited from memory, and not checked again for this RFC:

- **Hearsay-II and blackboard systems.** Specialists working through one shared store. A channel keeps the
  shared store, and each flow declares what it reads and writes.
- **Linda** (Gelernter). A shared space of tuples that processes wait for by pattern. Here the pattern is
  names, and what the entries go back to.
- **Coloured Petri nets** (Jensen). A transition fires for each fitting combination of tokens. A run for
  each set that belongs together is that kind of firing, with nothing used up.
- **Kahn's process networks** (1974). Processes joined by streams they only append to.
- **Append-only logs** (Kafka, NATS JetStream). One order, and readers who each keep their place.
- **Provenance** (W3C PROV). Records of what was derived from what. Here it also decides what runs.

## Unresolved questions

Everything marked proposed in "Decisions". These matter most:

- **Whether approving twice should send twice.** Working answer: slick runs both, and the component that
  sends refuses the second.
- **Whether a replaced draft should still be worked on.** Working answer: yes. What was approved is what the
  approval is about, and slick does not guess.
- **How a flow asks for all the entries of a name.** No working answer.
- **How a standing policy takes part.** Working answer: as config.
- **How going round is stopped.** Working answer: the host's limit, or a person.

## Future possibilities

- **A channel on NATS,** in geist.sh, with the guarantees of section 6.
- **A screen on a channel,** which shows what is there and posts what a person says.
- **A channel between organisations,** which is where the collaborative intelligence protocol would sit.
