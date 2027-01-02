# RFC-0003: slick composition

- Feature Name: `composition`
- Start Date: 2026-12-29
- Status: draft, built in the 0.4.0 alpha. The semantics is modelled and proved in Lean (`formal/`), and the Rust
  agrees with it under test. The component contract in section 1 is proposed and not built

## Summary

A component does one piece of work: it is given what it needs and gives back what it made. A
composition of components that is configurable for a specific case is a flow. This RFC says what a
flow means: which flows are accepted before anything runs, what a run of one does to the board its
steps share, and what can be promised about that when a component fails, answers late, or writes
less than it might.

RFC-0002 defines slick's documents and calls. This RFC takes over its account of the check and the
run (its sections 3.1 to 3.6) and replaces what it says is proved. Where the two differ on those,
this one holds. RFC-0004 builds on this one: it joins flows and people through channels.

## Motivation

A model writes a flow, and somebody has to be able to trust it before it spends money or touches
anything. The check gives that trust, so what a pass means has to be exact.

The first Lean model of slick proved its main guarantee for a flow in which every component writes
everything it declares, every time. That leaves out ordinary flows. RFC-0002's own review panel
branches: its tally writes a dispute only when the reviewers disagree. It leaves out every run in
which a step fails for good. And it let a component decide whether its step's condition was
achieved, when in the kernel slick decides that.

So the model was built again around how a run really goes. A component may write any part of what it
declares, may answer differently when it is tried again, and may fail for good. What is promised
now holds for those runs too.

## Guide-level explanation

### A component and the board

A component is built from its config. For each step it is handed the frames that step requires, and
it gives back data. It does not know which flow it is in, which steps are beside it or who is
watching. An agent, a query over an archive and a filter in a data plane are all components in this
sense.

The board is where the frames are. One item on the board is a frame: a name, the step that added it,
and a value. Frames are added and never changed or removed.

The board is a construct, and a construct can hold constructs. What a round of a loop made is one
inside it, and so is what a branch of a `Parallel` made. Read flat, it is the list of frames that
the check and most steps care about. A step that brings results together also sees the parts.

A step uses a component, and the flow can say more about that use than the component's manifest
does: a condition the step waits for, and a condition it achieves. When a step completes, slick adds
the frames of its conditions itself. A component cannot leave a condition out or claim one.

### The check

The check reads the steps in the order written and keeps the names available so far. A step passes
when everything it requires is available, and what it provides is available to the steps after it.
Pick a scenario and play it: the last three each break the review panel in a way an ordinary edit
would.

![Figure 1. The check reads a flow. Every verdict shown was given by the Lean executable.](figures/check.svg)

### A run

A run hands out the steps that are due and takes their answers. A step is due when it is reached and
the board has a frame of every name it requires. A step that is reached with a name missing is
passed over. That is how a flow branches: the tally writes a dispute or unanimity, and the steps that
wait for the other are passed over.

![Figure 2. Four runs of one flow. Every board shown was printed by the Lean executable; what the components answer is made up.](figures/run.svg)

Three things in the figure are easy to miss.

**A frame joins the board where its step is written, and not when it finished.** The third scenario
has the reviewers finish in another order, and the board at the end is the same, frame for frame.

**Sent is not the same as on the board.** A component can send results while it works, and a host can
show them. They join the board when the step completes. Inside a `Parallel` they join when every
branch has ended, and inside a flow used as a step they reach the outer board when that flow ends.

**A failed attempt leaves nothing on the board.** The host keeps what the attempt sent, so work that
was paid for is not lost. The board does not get it, because a condition set from part of an answer
would tell the next step that something holds which does not.

### Bringing results together

Three reviewers work side by side and each writes a review. The board then has three frames of one
name, and the next step has to know what to do with them. `Integrate` is the step for that. It
requires the name the results share and provides a condition, and what it chooses is on the board under
that condition. It runs where it is written, after a `Parallel`, a `Loop`, or flows used as steps.

What does the choosing is part of its config:

| Integrator | After three branches | After three rounds |
|---|---|---|
| `Last`, if nothing is said | what each branch made last, since no branch is the last | what the last round made that made any |
| `All` | everything | everything |
| a component, such as a judge | what it chooses or writes | the same |

slick does the first two itself. All that one `Last` takes of a loop comes from one round.

Two of them can take from two rounds. If round 2 makes a draft and no evidence, a `Last` for drafts takes
draft 2, and a `Last` for evidence takes the evidence of draft 1. So what belongs together has to be one
result. Make the round a flow of its own, which drafts, collects evidence and ends with a step that puts
the two together. A round without evidence then gives nothing, and `Last` takes draft 1 with its own
evidence.

What was on the board under the same name before the loop counts as made. `All` takes it along, and
`Last` takes it if no round made any. A flow that does not want that gives the loop's results a name
of their own.

**The same item counts once under a name.** A judge that puts the best draft back each round puts the same
draft on the board again. The board keeps every time, since that says who chose what and when. What a step
is handed has the draft once, where it came last, and `Last` and `All` choose it once. An item is one value that
was made, so two reviewers who write the same words have made two. Three who choose the same draft give
one frame to whoever counts frames, so a vote has to be a result of its own.

A host says that a step chose with the call `choose`. In the loops that come with slick, a component that brings
results together and hands back only frames it was handed has chosen them, and the loop makes that call.

**Do not let `All` feed itself in a loop on a condition without a value.** Such a frame is no item, and each
one stays. An `All` that requires and provides the same name then doubles the board each round, and the
check passes the flow. Give what `All` provides another name, or put the `All` after the loop.

**A judge is told what is missing.** If one of three reviewers never answers, the judge is shown three branches,
and the second has no review but the step that was skipped and why. A step that was passed over is listed
too, and so are the steps inside a flow used as a step. A round or branch whose steps could not have made what
the judge asks for is left out, and the others keep their numbers.

### Knowing that an outcome is real

A step that completes has achieved its conditions, because the flow says so. That is a record that the
step ended, and no evidence. When somebody relies on the outcome, put a monitor in the flow: a component
whose config is a rule, which is handed the evidence, gives back what it saw, and gives back the
outcome only if the rule holds.

```text
run-tests  ->  monitor  ->  ship        ship requires tests-pass
```

If three tests fail, the monitor writes what it saw and leaves `tests-pass` out. `ship` is passed
over, and what was seen is on the board. Nothing in slick is special to a monitor. The outcome has to be
data the monitor's command provides. Written as a condition of its step it would be achieved
whatever the answer was.

### When something is missing at the end

A run can end without everything the flow provides. There are only two ways for that to happen: a
step was handed out and then skipped by the host, or a step completed without writing something its
command declares. The run's record says which, and the result lists the steps that were passed over and
the steps that were skipped. For each one skipped it has the attempt, one of three reasons (it `failed`, was
`unanswered`, or was `stopped`) and what the host said about it. If the flow passed the check, the wiring is
never the reason.

## Reference-level explanation

### 1. The component contract

**In a language.** A component is a function from its config to a function that is handed the frames
of a step and gives back data, one piece at a time or all at once. It imports nothing of slick. A
language can pass a second argument for asking the component to finish and for progress; a component
that ignores it is still a component.

**Across processes** it is a service with the same contract.

`Frame` is as in RFC-0002. A frame with nothing in it, as a condition's can be, has no `value` set.

```protobuf
service ComponentService {
  // Runs one attempt at a step. The component's stream ending without an error completes the
  // step with the data it sent. An error fails the attempt. The host cancels the call to give up.
  // A component starts on `Start` and does not wait for the host to close its side, which only
  // means that the host has nothing more to say.
  rpc Run(stream RunRequest) returns (stream RunResponse);
  // Says what is wrong with a config, before anything runs. Nothing wrong is an empty answer.
  rpc CheckConfig(CheckConfigRequest) returns (CheckConfigResponse);
}

message CheckConfigRequest {
  xds.core.v3.TypedExtensionConfig config = 1;
}

message CheckConfigResponse {
  repeated string problems = 1;
}

message RunRequest {
  oneof request {
    // First, and once.
    Start start = 1;
    // Asks the component to end soon. If what it has is an answer, it ends without an error and
    // what it sent counts. If it is not, it ends with an error.
    Finish finish = 2;
  }
}

message Start {
  // The step's config, as the flow wrote it. The host has had it checked before the run.
  xds.core.v3.TypedExtensionConfig config = 1;
  // Every frame of every name the step requires, in board order. Nothing else on the board.
  repeated Frame frames = 2;
  // Which run, step and attempt this is. A component that acts on the world can tell a repeat by
  // the run and the step, and one that keeps its own checkpoints can find them.
  string run = 3;
  string step = 4;
  uint32 attempt = 5;
  // What earlier attempts at this step sent, in order. A component may ignore it.
  repeated google.protobuf.Any earlier = 6;
}

message Finish {}

message RunResponse {
  oneof response {
    // A result, of a type the command provides. The value names its own type, so the component
    // says nothing more: slick names the frame and its writer. It joins the board when the step
    // completes.
    google.protobuf.Any data = 1;
    // How the work is going, for whoever watches. It never joins the board, and no rule reads it.
    google.protobuf.Any progress = 2;
  }
}
```

| What happens | What the host calls |
|---|---|
| The component ends without an error | `complete`, with the data it sent |
| It was asked to finish, and ends without an error | the same: the component says that its short answer is an answer |
| It ends without an error and sent nothing, and the step achieves no condition | `complete` is refused with `nothing-added`, so `skip`. A result that is empty is sent as data: a search that finds nothing sends an empty list, and completes |
| It fails, is cancelled, or sends data its command does not declare | `retry` or `skip`, as the host decides. The host keeps what was sent |

A host checks every step's config before the run starts, so a config a component refuses costs
nothing. In a language, building the component from its config is that check. A connection that drops
after the work was done looks like a failure, and a retry does the work again: `run` and `step` are
there so that a component can notice. A screen that follows the work watches the run and is not a step of it, because it never
ends. A screen that asks somebody a question and waits for the answer can be a step.

### 2. The language

A flow has the names it requires and provides, an index of its conditions, and steps in the order
written. `T` is the type of a component's config, `n` is a step's name, `k` a number, and a list of
names is written `ns`.

```text
flow    ::=  requires ns  provides ns  conditions ns  steps

steps   ::=  (nothing)
          |  step ; steps

step    ::=  n : use T            waits for ns  achieves ns
          |  n : integrate with   waits for ns  achieves ns
          |  n : loop k { steps }
          |  n : parallel { steps | ... | steps }

with    ::=  Last  |  All  |  T
```

A catalog says what each `T` is: a command, with the names it requires and provides, or a flow. After
`with`, `T` is a command. A name that is listed as both is read as the command.

**What it means.** A flow is read against the catalog into a smaller form, and that is what runs:

| Form | What it holds |
|---|---|
| step (Rc, Pc, Rs, Ps) | what its command requires and provides, and what the step adds: names it waits for and conditions it achieves |
| flow (R, P, I, B) | a flow used as a step, with its steps `B` read the same way |
| loop (K, B) | `K` rounds of `B` |
| par (B₁ … Bₙ) | branches |

`use T` becomes a step or a flow, by what `T` is. `integrate` becomes a step. With a component it is that
component's command, and a flow is refused there as `unknown-component`. With `Last` or `All` it is a step with no command, and the reading notes which
of the two it is, so that slick ends it. The Lean model has `par` as a chain of two-way branches, which adds
the same frames in the same order.

### 3. The check

A flow is valid when these rules say so. They read the steps in order. `A` is the names available,
which starts as what the flow requires. After each step it gains what that step gives.

| Step | Valid from `A` when | Gives |
|---|---|---|
| `use T`, a command that requires `Rc` and provides `Pc`, waits for `Rs`, achieves `Ps` | `Rc` and `Rs` are in `A`; `Pc` or `Ps` is not empty; `Ps` is in the index | `Pc` and `Ps` |
| `use T`, a flow | that flow is valid; what it requires is in `A`; the step states no names of its own | what the flow provides |
| `integrate` with `Last` or `All` | it waits for one name, which is in `A`; it achieves a condition; those are in the index | the conditions |
| `integrate` with a component | as for a command, and it requires something | as for a command |
| `loop k` | `k` is at least 1; the steps in it are valid from `A` | what they give |
| `parallel` | each branch is valid from `A`, so none sees another's results | what they all give |

And of the whole flow: no two of its steps have one name, at any depth of `loop` and `parallel`; it
provides something, and only names its steps give; and each name it requires is required by some step.

A `loop` with no steps in it, a `parallel` with one branch or none, and a name listed twice are allowed. A
condition that a step achieves twice gets its frames twice.

A flow that uses itself, directly or through others, is not valid: to show that it is one would have
to show it first. Everything a step needs in the second round of a loop has to be there before the
first.

In Lean, two of the rules, for a command and for a whole flow:

```lean
| command : Γ.command T = some c →
    c.requires ++ Rs ⊆ A → c.provides ++ Ps ≠ [] → Ps ⊆ I →
    Fits Γ I (A ++ (c.provides ++ Ps)) k N G →
    Fits Γ I A (.use n T Rs Ps k) (c.requires ++ Rs ++ N) (c.provides ++ Ps ++ G)

| intro : f.steps.named.Nodup → Fits Γ f.conditions f.requires f.steps N G →
    f.provides ≠ [] → f.provides ⊆ G → f.requires ⊆ N →
    FlowOk Γ f
```

The check is a program, and it is proved that it reports nothing exactly when the rules hold.
[`valid_iff`] The problems it reports and their codes are those of RFC-0002, section 3.3.

### 4. The run

**What it starts from** is at least one frame of every name the flow requires, and no frame of another name. The
executable refuses anything else. The model of a run allows more.

**What a run is.** A run is the record of the steps that have ended, and how each ended: `wrote`, with
the data its command gave; `chose`, with the values chosen from what it was handed; or `skip`. Everything else is worked out from that record. There is no
second copy of the state to disagree with it, and a run can be stopped, stored and picked up from the
flow, the frames it was given and the record. A host that wants to refuse a late answer from before
the stop has to store the attempt numbers too.

**The walk** reads the flow against the record, from the top, on a board that starts as the frames
the run was given:

| Reaching | With | The walk |
|---|---|---|
| a step | a name it requires has no frame | passes it over and goes on |
| | the step has ended | adds its frames and goes on |
| | the step has not ended | it is **due**, handed the frames of the names it requires in board order, an item that is there more than once under a name only where it came last. The walk of this list stops here |
| a flow used as a step | a name it requires has no frame | passes it over and goes on |
| | its own walk, on a board of only the frames it requires, is done | adds the frames of `P` that its steps added, with its own step's name as the writer |
| | its own walk is not done | its due steps are due. Nothing of it is on the outer board yet |
| `Loop` | | walks the body `K` times, each round on what the rounds before left |
| `Parallel` | every branch, each on the board as it was found, is done | adds their frames in the order the branches are written |
| | a branch is not done | the due steps of all of them are due |

A run is **done** when the walk reaches the end.

**What a completed step adds** is its data, in the order given, and then for each condition it
achieves one frame for each piece of data, carrying it, or one empty frame if there was no data. All
frames of the first condition come before those of the second.

**What a step is called in a run** is its name, after the name of each flow step it is in. Each of these names
is followed by the round of every loop around it in its own flow, counted from 1. `panel/draft#r2` is round 2
of a loop inside `panel`, and `panel#r2/draft` has `panel` itself in the loop. So a step's name may not have `/`
or `#` in it. The executable refuses one that does, and the rules of section 3 do not look. A frame keeps
the writer it had when it is handed into a flow used as a step.

**Integrating.** A due step is handed its frames, and is shown the construct they come from: every frame
of those names in the same order, with each round and branch kept apart, and the steps that added nothing where
they stand. A flow used as a step starts from the construct it was handed, so `Last` inside it still
tells rounds and branches apart. `Last` reads the construct from the end, and passes by a name once
something nearer the end has made it. Of what it takes, each item is chosen once:

| Reaching | `Last` takes, of the name asked for |
|---|---|
| what a step wrote | those frames |
| a loop | what the last round that made any made last |
| a `Parallel` | what each branch made last |
| what a flow used as a step was handed | what was made last in that construct |

slick ends its own integrators as soon as they are due, by handing the step out and completing it with
the frames chosen. A host could have made the same moves.

**The moves.** The host makes them, in any order it likes:

| Move | Allowed when | What it does |
|---|---|---|
| `next` | a step is due and the host does not have it | hands it out as a new attempt |
| `complete` | the host has the step, and names the attempt it was handed; the data is of names the command declares; something is added | the step has ended with that data |
| `complete`, by choosing | the host has the step, whatever kind of step it is, and names the attempt; it gives the places, counted from 0, of at least one of the frames handed, in any order, and the same one may come twice; the step achieves a condition | the step has ended with those: each condition gets one frame for each of them, carrying its value |
| `retry` | the host has the step, and names the attempt | the step is due again. That attempt can no longer answer |
| `skip` | the host has the step, and names the attempt and a reason | the step has ended with nothing. The reason is kept, and slick does not read it |

A refused move changes nothing. In Lean, the move that takes a component's answer:

```lean
| complete (h : d ∈ (walk σ.ended B [] [] C).due) (ho : σ.held d.id = true)
    (hp : ws.map (·.1) ⊆ d.Pc) (hs : ws ≠ [] ∨ d.Ps ≠ []) :
    Move B C σ (.complete d.id (σ.attempt d.id))
      { σ with ended := upd σ.ended d.id (some (.wrote ws)), held := upd σ.held d.id false }
```

### 5. What is proved

Each statement below is a theorem in `formal/`, named in brackets. `RESULTS.md`
there gives every hypothesis.

**Of any run, whether the flow passed or not:**

- **It is never stuck.** A run that is not done has a step due. [`never_stuck`]
- **Due stays due.** A step that is due stays due, handed the same frames, whatever else ends in the
  meantime. So a host can run any number of due steps at once. [`due_stable`]
- **The board only grows.** Each frame is added after the ones there. So a frame that has landed can
  be shown to others at once: nothing will take it back. [`walk_prefix`]
- **Order does not matter.** The record says how steps ended and not when. Two finished runs from the same frames, in which no step ended two
  different ways, leave the same board. A run can differ only by what its steps answered.
  [`same_answers`]
- **A completed step adds its conditions,** whatever its component wrote. [`achieves`] They reach the board
  with its other frames, so inside a `Parallel` when that has ended, and out of a flow only if it provides them. That is
  how a condition is made, and no evidence that it holds: a step that asks for approval and achieves
  `approved` puts it there when the answer is no. An answer that can go two ways has to be two types of
  data, as the tally's is.

**Of a flow whose step names are distinct, in it and in each flow it uses:**

- **Every run ends.** A run makes at most two moves for each place a step can be handed out, and two
  more for each retry. Limiting retries is enough to make every order of work finish, as long as
  each step handed out is answered. [`ends`]

**Of a flow that passes,** run from everything it requires:

- **No surprises.** Every name a run adds is one the flow's text accounts for. [`run_of_passing`]
- **It delivers.** If no step is skipped and each writes all its command declares, no step is passed over,
  and when the run is done the flow provides all it says. [`delivers`]
- **Nothing is missing without a cause.** When a run is done, if something it provides is missing at the end, or a step
  was passed over, then some step that was handed out was skipped, or left out data its command
  declares. [`run_of_passing`]
- **Each missing name has a step to answer for it.** Some step declares that name, and it was skipped,
  or completed without it, or was passed over, itself or with a flow it is in. [`answers_for`] Why a step was
  passed over is to be read from the names it waited for, and nothing is proved of those.

**Of a flow that branches.** `delivers` says nothing here, since a tally never writes both a dispute
and unanimity. Two theorems do. The last of these still holds, and is the one to use: a tally that writes a
consensus and no dispute has left out data it declares, and nothing need be wrong. And the more is written, the more is delivered:
run the flow once with each step writing only what it writes whatever it is handed, and whatever that run
delivers, every finished run from the same frames that does at least as much delivers too: the same names,
whatever the values. In the first run, skip each step that might be skipped. [`at_least`] For the review
panel, whose tally always writes a consensus, that is the consensus and the validation criteria.

**Of bringing results together:**

- **What a step is shown is what the board has of the names it requires,** in the same order, only kept apart.
  [`views_flat`] What it is handed is that with each item once: nothing is lost, and nothing is there twice.
  [`once_keeps`, `once_nodup`]
- **What is missing is told truly.** The steps a finished construct says added nothing are exactly those skipped
  and those passed over. [`lost_grown`] Cutting it down for a judge renumbers no round or branch and makes none
  up. [`prune_numbers`, `prune_honest`]
- **One `Last` never mixes rounds.** If any round of a loop made what it asks for, all it takes of that loop
  was made in one round, and no later round made any. [`last_round`] Nothing is promised of two of them.
- **No branch is left out.** Of a `Parallel`, `Last` takes what each branch made last. [`every_branch`]
- **It finds something whenever there is something.** [`last_some`]
- **slick does nothing here that a host could not,** if step names are distinct. And in a run of a valid flow,
  once slick has done its part, none of its own integrators is left waiting to be handed out. [`settle_moves`, `integrated`]

**The rules and the check agree.** A flow is valid by the rules of section 3 exactly when the check
reports nothing. [`valid_iff`]

**The wiring rule is exact.** Every step is fed, by the rules of section 3, if and only if some
finished run, from exactly what the flow requires, passes no step over, where steps write only what they
declare. This asks for distinct names, loops of at least one round, and flows that provide only what their steps
give. So `not-fed` never refuses a flow that could have run whole. [`fed_iff`]

**Why flows compose:**

- Running two lists of steps joined is running the first, and then the second on the board it left.
  [`walk_seq`]
- In a flow whose steps are fed, any run of consecutive steps can be exchanged for another that is
  fed by the same names and provides at least as much. Every step is still fed. So a component can be
  replaced without rewiring the rest of the flow. The other rules of the check still have to be run.
  [`exchange`]
- The frames a finished flow adds as a step are ones a single command could have written, if commands
  could write conditions as they write data, and could complete with nothing. So whatever comes after it needs no rule of its own for
  flows. A real single step is coarser: it achieves all its conditions or none, where a flow that
  branches can achieve one of two. [`flow_is_component`]

### 6. How far this holds of the code

**The model runs.** The Lean project builds an executable, and it is proved that every move it makes
is a move of section 4 [`move_sound`] and that it refuses none when step names are distinct, in the flow and in each it uses [`move_complete`].
How it reads and prints JSON, and what it refuses before a run starts, is not proved. The figures play back what it printed.

**The Rust agrees with it, under test.** It has loops and
`Integrate`. On 12,000 random flows (2027-01-01) the Rust and the model pass and refuse the same ones. On the
7,799 played of those that pass, one random run each agrees at every one of 171,126 calls: the step handed out, its attempt,
its frames, what an integrator is shown, the whole board, what was passed over, what was established, whether
the run is over, and the refusal when a call is wrong. One thing is printed differently and set aside: a round
that has only begun a `Parallel` is on the Rust's board, empty, and the model's program leaves it out. In those runs steps overlap, answers leave data out or
repeat it, and steps are retried and skipped. This is testing and not proof. Python and TypeScript reach the
same Rust, and each plays the model's 45 cases with its answers. One flow has been run with real
components, `examples/issue-digest` there: recon, and matrix's model step on matrix's mock, which calls no model.

**Not covered:**

- The reading of a document's JSON into the language, and the command line program, which still takes the
  smaller form.
- What a value says, and whether a component did its job. A pass promises the wiring and not the
  behaviour.
- Finding a component by its config type, type URL prefixes, and how names are spelled. The kernel
  does these before the check.
- The contract of section 1. No component has been run through it across two processes. It sends the frames
  of a step in a row, so a judge in another process does not see which round or branch each came from.

## Drawbacks

- **"Delivers" asks a lot.** It needs every step to write everything. What holds of an ordinary run
  is "nothing is missing without a cause", which explains a gap and does not prevent one.
- **The least a flow delivers has to be worked out by a run.** A manifest cannot yet say which data a
  command always writes, so the check does not report it.
- **Reading a value takes its type.** Data travels as a protobuf `Any`, which cannot be read without the
  type's definition. A step that names a type has it. An agent or a screen that shows whatever comes
  does not, and nothing here says where it gets it.
- **A watcher sees frames that may never count.** What a component sends while it works is shown
  before the step completes, and a failed attempt's frames are then not on the board.
- **A branch that finishes early waits.** Its frames are held until the whole `Parallel` ends.
- **Work kept off the board is out of the flow's reach.** When a long step fails near its end, the
  host has the finished part, and no later step can use it. A retry is given it in `earlier`, and it is
  the component that has to make use of it.

## Rationale and alternatives

Two collaborators wrote this RFC, a person and a model. The person is the principal, accountable for
slick. Standings are as in RFC-0002: **principal**, **ruled**,
**agreed**, **proposed**.

### Decisions

| Decision | Why | Standing |
|---|---|---|
| A component is configured, takes frames and gives back data, whatever it is. | One contract for a capability, an agent, a view or a filter. | principal, 2026-12-29 |
| Composition's semantics is finished together with coordination's, and then built in iterations. | What a circuit needs from a run shows in the run's semantics: that the board only grows is what lets a frame go out early. | principal, 2026-12-29 |
| The run is the record of how steps ended, and all else is worked out from it. | It is how the kernel works, so the model and the code can be compared call by call. | proposed; the kernel's shape since 12-18 |
| Nothing is assumed of a component in the model. | The old assumption left out branching and failure, which are ordinary. | proposed |
| slick adds the frames of conditions, in the model as in the kernel. | The old model let a component leave a condition out, so its theorems were about something else. | proposed; carries out the 11-26 ruling on what a condition's frame holds |
| A failed attempt's data stays off the board, and the host keeps it. | A condition would otherwise be set from part of an answer. This was tried on the kernel: a step's condition was established from one partial row. | agreed, 2026-12-30 |
| A step has to leave something. A result with nothing in it is still a result. | A search with no result is a result. An empty list is a frame, so whoever reads the board sees that the search ran. | principal, 2026-12-30; RFC-0002's rule stays |
| The call between host and component goes both ways, and can ask a component to finish. | Without it the only way to stop a component is to cancel it, which throws away its work. Making a one-way call two-way later breaks it. | proposed, after both reviews of the 12-29 draft |
| A component is told which run, step and attempt it serves, and what earlier attempts sent. | Without it a retry after an hour starts from nothing, and a deploy that is repeated cannot be noticed. | proposed, after the adversarial reviews |
| A component in another process can be asked to check a config. | The host has to check before the run, and the service had no way to ask. | proposed, after the same reviews |
| A component sends only its data. Progress is a separate thing. | Progress is not something the step provides. slick can name the frame and its writer, so a component cannot get them wrong. | proposed, after the reviews of the 12-29 draft |
| `fail` is dropped. A host retries or skips. | A failed step needs one answer from the host, and those are the two there are. The kernel has no `fail`. | proposed; the kernel's shape |

| A construct can hold constructs, and `Integrate` brings them together. It is a combinator, its default is `Last`, and it works after a `Parallel`, a `Loop` or flows used as steps. | Work done apart is brought together after any of them, and wherever else several constructs have to become one. | principal, 2026-12-31 |
| `Last` takes one round and every branch. | The first version could mix rounds under one condition. Neon found it. | proposed |
| `Last` and `All` take one name each. | With two, both come out under one condition and nothing says which is which. The cost is that two of them can take from two rounds, so what belongs together has to be made one result first. | proposed |
| slick's own integrators are ended by slick. | There is nothing for a host to decide. | proposed |
| An outcome somebody relies on comes from a monitor. | A step that vouches for itself is no evidence. slick takes its word. | the monitor: principal, 2027-01-01. That it stays a pattern and not a rule: proposed |

### Alternatives not taken

- **Let a failed step's data onto the board.** gnx's matrix keeps each row as it is handed over. Here
  that would mark the step's conditions as achieved.
- **Prove things only of runs in which everything goes well.** That was the first model.
- **Let a frame join the board when it is sent.** The board would then depend on timing, and
  `same_answers` would be false.
- **Let a step require a rule about the world instead of a name.** Nothing could then be checked before a
  run, because a rule only holds or not once there is something to look at. The rule goes in the
  monitor's config, behind a name.
- **Have the check refuse a flow that can end with something missing.** It would refuse every flow
  that branches.

## Prior art

RFC-0002 lists slick's own sources. For the semantics, cited from memory and not checked again for
this RFC:

- **Kahn's process networks** (1974): processes that only read from streams give one result whatever
  the timing. `same_answers` is that kind of statement, for steps whose answers can differ.
- **Concurrent constraint programming** (Saraswat): a shared store that only grows, and agents that
  wait until it holds enough. The board is such a store, and readiness is such a wait.
- **Preservation and progress** (Wright and Felleisen): what a check accepts keeps running and does
  not get stuck. `safe` and `never_stuck` play those parts.
- **Behavioural subtyping** (Liskov and Wing): ask no more, give no less. `exchange` is that rule for
  a part of a flow.
- **Event sourcing:** state worked out from a record of what happened.

## Unresolved questions

- **Whether a manifest should say which data a command always writes.** With that, the check could
  report the least a flow delivers. Working answer: not yet. It is an addition, and a run with the
  executable gives the answer today.
- **Whether a flow gives every version of what it provides, or the last.** As it is, a flow that writes a draft
  in each of three rounds and provides the draft gives all three. Giving the last, as `Last` would pick it, would
  give one, and one from each branch of a `Parallel`. Its results could then go out only when it ends. I would
  take that. Until then, such a flow integrates, and provides the condition. That serves a step that waits for
  the condition, and not a command whose manifest requires the draft's type.
- **How a judge in another process sees the parts, and chooses.** Working answer: each frame in `Start` says which
  rounds and branches it came from, and the response can give the places of the frames chosen.
- **Whether the check should point at a step that vouches for its own outcome.** Working answer: a hint at
  most. Many outcomes need no more than the step's word.
- **How a loop stops early.** It runs every round. A branch taken in one round is taken in every later one,
  because nothing leaves a board. Flows on a channel can go round until an answer comes (RFC-0004).
- **How a reader gets the definition of a type it does not know.** A manifest could carry the definitions
  of what it provides, or a value could travel as named fields (`TypedStruct`), as configs may. No
  working answer.
- **How many frames a condition gets** is still as RFC-0002 proposes it. The model now has it so, and
  the kernel agrees.
- **What a component is in each language.** Section 1 gives the shape. The names and the second
  argument are for each language's binding to settle.

## Future possibilities

- Proving that the kernel's code is this model, where today it is tested.
- Reporting the least a flow delivers, as part of the check.
- A host that stores a run's record and picks it up after a restart.
