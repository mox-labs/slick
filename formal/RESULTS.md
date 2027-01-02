# slick's formal semantics: what is modelled and what is proved (2026-12-29)

Lean 4.36.0, core only. `lake build` compiles everything; `lake env lean Audit.lean` lists the
axioms.

**State on 2026-12-31.** Both libraries build, and nothing is left unproved (no `sorry`). `Coordination` is
about live flows: flows are all that is written, and a flow opened on a channel is the circuit. Its rule
for what belongs together was replaced that day, because the one before released the wrong draft; see
"Reviews". Integrating was redone on 2027-01-01: `last` never mixes rounds, and a step that slick chooses for is
ended inside the model (`Settle.lean`). The same day brought the language itself
(`Language.lean`): the grammar of a manifest's steps, rules for a valid flow, and the translation to what runs.
Later on 2027-01-01 three things changed in `Composition` ("What changed last"). The Rust in `src/` follows
the model as it is now, and agrees with it under test ("What runs is what is proved").

## What changed last

1. **Rounds and branches stay apart inside a flow used as a step.** Such a flow used to be handed one flat list, so a
   `last` inside it took every round. Now it starts from the construct it was handed. The frames are the same.
2. **An integrator is told what is missing.** It is shown every finished round and every branch whose steps can add a
   name it requires, or that holds a frame of one, empty ones too. A step that added nothing is listed where it stands:
   skipped, with one of three reasons (failed, unanswered, stopped), or passed over. Steps inside a flow used as a step
   are listed with that flow. A round or branch that can add none of the names is left out, or a judge would count it as
   one that was silent; the others keep their numbers. In the round still going on, steps stand after the finished
   rounds, not in a round of their own, as before.
3. **The same item counts once under a name.** An item is one value that was made, whatever it says. The record keeps
   every time it was chosen or achieved a condition. What is handed over has it once, where it came last, and slick's
   `last` and `all` choose it once.

For the third, the other way was not to add an item again. It was turned down for three reasons: a step would complete
without its own name on the condition it achieved, a round that goes back to an earlier draft would have made nothing, so
`last` would take the round before it, and who chose what would be lost.

Two limits. Frames without a value are no items and are not merged, so an `all` that feeds itself on a
condition without values still doubles each round. And a step that only reads its frames cannot count votes cast by
choosing: three who choose one draft are one frame to it. The construct has all three, and a vote written as a result
of its own is an item of its own.

Two libraries. `Composition` is a flow: its check and its run. `Coordination` is flows live on
a channel, where every pass of a flow is a run in the sense of `Composition`.

## The model of a flow

A run is the record of which steps ended and how (`Ended`): each with the data its command wrote,
or skipped, and why. `walk` reads the flow against that record and gives the frames added, the steps due,
and the steps passed over because a name they require has no frame. It is how the Rust kernel
works. slick adds the frames of the conditions a step achieves; a component has no say in them.

Every theorem about a flow that passes also assumes the run was given everything the flow requires.
A run is refused otherwise.

Nothing is assumed of a component. It may write any of what it declares, any number of times,
differ between attempts, or fail for good (its step is skipped).

`check` reports `duplicate-name`, `not-fed`, `no-provides`, `not-a-condition`, `nested-invalid`,
`bad-config` (a loop of no rounds), `exports-not-provided`, `unused-requires`.

## What is proved of a flow

| Theorem | What it says | It assumes |
|---|---|---|
| `never_stuck` (Walk) | a run that is not done has a step due | nothing |
| `due_stable` (Walk) | a due step that has not ended stays due, handed the same frames, whatever else ends | later records keep the endings of earlier ones |
| `walk_prefix` (Walk) | as more steps end, the board only gains frames at its end | the same |
| `same_answers` (Walk) | two finished runs in which no step ended two ways have the same board. The model has this by its shape: a board is worked out from how steps ended, and no order is recorded | from the same first board |
| `safe` (Promise) | every name added is one the flow's text accounts for | each step wrote only names its command declares, which the kernel enforces |
| `achieves` (Promise) | a completed step has achieved its conditions, whatever it wrote | nothing |
| `check_nil` (Checked) | what a pass says, rule by rule | the flow passes |
| `ids_nodup` (Checked) | each place a step can be handed out has its own id, over nesting and rounds | names distinct in each flow |
| `delivers` (Checked) | no step is passed over, and at the end all the flow provides is there | the flow passes, and each step that ended completed and wrote all its command declares |
| `cause` (Checked) | if something a flow provides is missing at the end, or a step was passed over, then some step ended by being skipped, or without data it declares | the flow passes; the run is finished |
| `answers_for` (Missing) | for each name a flow provides that is missing at the end, some step declares it, and that step was skipped, or completed without it, or was passed over (it or a flow around it) | the flow passes; the run is finished |
| `monotone`, `at_least` (Promise, Checked) | if each step writes at least as much as in another finished run, at least as much is delivered. So running a flow once, each step writing only what it writes whatever it is handed, gives the least it delivers. It compares which names are there, not how many frames | both runs finished, from the same first board |
| `fed_iff` (Checked) | the wiring rule is exact: every step is fed if and only if some finished record, in which steps wrote only what they declare, passes no step over | names distinct, loops of a round or more, nested flows able to provide what they say, and a first board of exactly the names the flow requires |
| `over_iff` (Run) | a run is over exactly when nothing is due that the host does not have, and the host has nothing | a state reached by moves |
| `ends` (Run) | a run makes at most two moves for each place a step can be handed out, and two more for each retry | names distinct |
| `handed_out` (Run) | only a step that was handed out can end | nothing |
| `run_of_passing` (Run) | `ends`, `safe` and `cause` together, for any course of moves; and the step `cause` finds was handed out | the flow passes |
| `walk_seq`, `exchange`, `flow_is_component` (Laws) | joining lists of steps is running one after the other; a part can be exchanged for one fed by the same names that provides at least as much, and every step is still fed (the rest of the check has to be run again); the frames a finished flow adds as a step are ones a step could add whose command declares all the flow provides, conditions included, if it adds any | stated in each |

| `why_unread` (Reasons) | the board, the steps due, what they are handed and what is passed over are the same whatever the reasons for skipping | nothing |
| `once_sublist`, `once_keeps`, `once_nodup`, `once_empties`, `once_last` (Once) | what is handed over is part of what is there, has every item under each of its names, has none twice, leaves every frame without a value, and ends with what came last | nothing |
| `once_bound` (Once), `pick_bound` (Settle) | there are at most as many frames handed over, or chosen by slick, as there are items, however long the record | all frames are of one name, and each holds a value |
| `lost_grown` (Told) | the steps a construct says added nothing are exactly those skipped, with their reasons, and those passed over, at any depth | the list of steps is over |
| `all_rounds` (Told) | a loop that is over has a part for every round, empty or not | the loop is over |
| `prune_numbers`, `prune_lost`, `prune_honest` (Told) | cutting a construct down to the names a step requires renumbers no round or branch of a chain, drops no step that added nothing (`prune_lost`), and makes none up | for `prune_lost`: every round and branch in the whole construct can add one of the names |
| `last_given` (Settle) | `last` of what a flow used as a step was handed is `last` of that construct, not of one list | that is all there is to take from |
| `flat_grown` (Construct) | the composite construct, read flat, is the board of the run | nothing |
| `views_flat` (Construct) | every due step is shown the very frames the rules give it, in the same order, kept apart as they were made. What a host gets as a list is those frames with each item once | nothing |
| `last_sublist`, `last_some` (Settle) | `last` takes only what is there of the names asked for, and something whenever there is something | nothing |
| `last_round` (Settle) | all that `last` takes of a loop was made in one round, and no later round made any of those names | something of those names was made in the loop |
| `every_branch` (Settle) | `last` takes of a parallel what each branch made last | nothing |
| `settle_moves` (Settle) | what slick does to end its own integrators, a host could have done move by move | names distinct |
| `settle_all` (Settle) | after it, no integrator that is due, provides something and was handed something is waiting to be handed out | names distinct, and a state reached by moves |
| `settle_chose` (Settle) | it ends only steps it was told to choose for, each with the choice from what that step was shown | names distinct |
| `valid_iff` (Valid) | a flow is valid by the rules (`FlowOk`) exactly when the check (`accepts`) reports nothing. A flow that uses itself, at any depth, is not valid | nothing |
| `integrated` (Valid) | once slick has settled, each integrator of its own that is due is held by the host: none waits for slick | the flow is valid, and a state reached by moves |
| `check_of_passes` (Valid) | the converse of `check_nil` | nested flows provide something and use all they require, which `Passes` does not say |
| `due_sublist` (Walk), `due_unique` (Exec) | a step is due in one place only | for the second, names distinct |

A step can end by choosing among the values it was handed (`Ans.chose`, `Move.choose`), and every theorem
above holds with it. An `Integrate` is an ordinary step in the model, and `settle` ends those that are left to
slick. Which those are comes from `read`. `Main.lean` uses `read` and `accepts` for a flow given with a catalog. Given
the smaller `Body` form it works out the integrators itself, and that it does so rightly is not proved.

`last` and `all` take one name each in `Fits`. That is proposed and not ruled. The rules leave alone what is useless but
harmless: an empty loop, a parallel of no branches, a flow that requires what its first step makes anyway. They
do not look at how names are spelled, or at a component's own config. Names of data and of conditions are not
told apart in what a step waits for.

What to know about `last` and `all`:

- What was there before a loop under the same name counts. `all` takes it along with the rounds, and `last` takes it
  if no round made any.
- With more than one name, `last` takes the last round that made any of them, so a name that round did not make is
  left out. What is chosen is written under what the step provides, and nothing says which name it had.

A flow that branches, such as one whose tally writes a dispute only when reviewers disagree, is
outside `delivers`. `answers_for` and `at_least` are what hold of it. `cause` holds too and says little there:
a tally that writes one of its two results has left out data it declares, whether or not anything is missing.

## The model of live flows

A channel is one list of entries, each a name, a value, its author, and the places of the entries it is
about. An entry goes back to what it is about, and to what that is about, and so on. The work of a flow is
every set with one entry for each name it requires, in which:

- everything goes back to the first, the thing the work is about;
- where an entry goes back to a name required before its own, other than only through another of the set, a
  latest of that name it goes back to is the one in the set. (An approval of two drafts at once has two latest, and so goes with each.) The same holds the other way round, unless the later entry was made from the earlier one;
- the newest entry is not the flow's own.

Each set gets one pass, a run from a board with that set and nothing else. What the flow provides goes on
the channel as it lands, about the entries the pass was given. How each step ended is kept there too, and
starts nothing. Passes may overlap in any way.

`openProbs` reports `duplicate-name`, `requires-nothing`, `requires-twice` and `flow-invalid`. `onward` says
whether any flows feed each other in a circle, which is allowed and not a fault.

## What is proved of live flows

"Named" below means that step names are distinct in every flow, which the check ensures. Every theorem from
`holds` to `comes_to_rest` is about what can be reached from an empty channel.

| Theorem | What it says | It assumes |
|---|---|---|
| `one_thing` (Work) | everything a pass is given goes back to the first of it | nothing |
| `never_mixed`, `never_mixed_back` (Work) | if one entry of a set goes back to the name of another, other than only through a third of the set, that other is a latest it goes back to. Backwards, only if the later was not made from the earlier | nothing |
| `picked_up` (Work) | every set as described above is work, in whatever order it came | the flow requires something |
| `work_stands` (Work), `work_grown` (Channel) | whether a set of entries that are there is work never changes as the channel grows | nothing |
| `work_unused` (Work), `work_own` (Channel) | an entry of a name the flow does not require, or that it wrote itself, adds no work for it at that moment | nothing |
| `board_names` (Channel) | a pass starts with one frame for each name the flow requires, and nothing else | nothing |
| `kept` (Channel) | what is on a channel stays there, in its place, endings included | nothing |
| `one_pass` (Channel) | a pass for a set starts at most once | nothing |
| `holds` (Channel) | a pass is a run of `Composition`; an entry in a flow's name came from a pass of a flow of that name, and is about exactly what that pass was given | named |
| `on_record` (Channel) | the channel says a step ended in some way exactly when it did | named, and no two flows of one name |
| `goes_on` (Delivers) | a pass that is not over has something slick can do, or a step is out with somebody | named |
| `answered` (Delivers) | when slick can do nothing more by itself, all work has had its pass, and each pass is over or waits for a step that is out | named |
| `provides_or_why` (Delivers) | of a pass that is over: all the flow provides is on the channel about it, or a step of that pass was skipped or left out data it declares | named, and the flow passes its check |
| `chain_delivers` (Chain) | something is on the channel, and a row of flows can take it on, each requiring the latest of what the row has made. When slick can do nothing more by itself, the row's last name is there, going back to it, or some pass of the row has a step out, skipped, or with declared data left out | named, and the flows of the row pass their checks |
| `row_picked_up` (Chain) | entries posted one about the other, of the names a flow requires and in that order, are work for it | no name required twice, and the last not the flow's own |
| `goes_quiet` (Quiet) | flows cannot go on for ever without someone posting, or trying a step again | named, and no circle of two or more flows (`onward`). A flow may feed itself |
| `comes_to_rest` (Quiet) | what slick does by itself leads to a moment when it has nothing more to do | the same |
| `feedback` (Quiet) | where `onward` fails, there are flows each fed by another of them | nothing |
| `openProbs_nil` (Exec) | flows that pass are named, with distinct names | the check passes |
| `turn_sound`, `turn_complete` (Exec) | the executable takes exactly the turns of the semantics | for the second, named |

Left out on purpose, and worth knowing:

- Only names a flow requires are compared. A flow that joins a legal check and a budget check and requires just the
  ticket can join checks of two different drafts. If that matters, it has to require the draft.
- The order of the names matters. With the thing in the wrong place nothing ever starts; with a review before its
  draft an old review can go with a new draft. `orderHints` points at a name that is required before one it comes
  from, going by what the flows make. It is a hint and nothing is proved of it: it says nothing where the names lead
  to each other, as in a revision loop, and cannot see what people post.
- Every set gets a pass. Two reviews of a draft give two, approving twice sends twice, and a superseded draft still
  goes with a later entry that is only about the ticket.
- What is about nothing, such as a standing policy, never goes with anything but itself.
- One entry of each name: a flow cannot ask for all the drafts made for one thing by separate flows. Inside one
  flow, `Integrate` can.

**What a host has to guarantee.** The model has one world and says nothing of hosts. Two that read one channel find
the same work, and could both start it. So whoever runs flows from more than one place has to see to it that:

1. a pass is started by one host only;
2. one host at a time moves a pass on, and attempts are counted across a crash, so that an old attempt cannot
   answer;
3. a step's ending is kept in the same act that ends it, and the first ending of a step stands;
4. each result goes on the channel once, in order.

Reading late does no harm: what an older reading of the channel says is work, is work.

## What runs is what is proved

`Main.lean` is the semantics as a program. `move_sound` and `turn_sound` prove that each call it
accepts is a move or a turn of the semantics, and `move_complete` that every move of a run is accepted.
Nothing is proved about the JSON it reads and prints, nor about `rest`, the small host in
`Main.lean` that plays flows out, nor does the program refuse to play flows that `openProbs` reports.

A script, no longer kept, compared it with an earlier Rust kernel on random flows: the check, and runs in which steps
overlap, answers leave data out or repeat it, steps are retried and skipped, and some calls are wrong
on purpose. On seeds 1 to 5, 2,500 flows each, all 12,500 checks and all 7,354 runs agree. A run agrees
when every call does. A check agrees when both pass or both refuse, and the problems are the same,
except that the kernel stops at `duplicate-name` before it reads the wiring and says less about a flow
used as a step that has problems. This is
testing, not proof. The kernel had no `Loop`, so no loop was compared.
On 12-31 `tests/construct.rs` compared flows with `Loop`, `Integrate` and `choose`, call
by call, constructs included, under the `last` of that day: seed 1 with 3,000 flows and seeds 11 to 14 with 600 each, 4,223 played,
133,513 calls, none differ. Five bugs planted in copies were each caught.
It was run again on 12-30, after the model of a circuit changed: seeds 1 to 3, 1,500 flows each, and all 4,500 checks and
2,690 runs agree.

In that comparison `last` was wrong on both sides in the same way, so agreement showed nothing about it.

On 2027-01-01, with integrating redone here and the Rust unchanged: that script, seed 1, 2,500 flows, all checks
and all 1,511 runs agree. `tests/construct.rs`, seed 1, 600 flows, 463 played: 81 differ. The two differences it
prints in full are both a flow used as a step being shown, in the Rust, which outer step made a frame, which here it
is not. The other 79 were not looked at one by one.

`Cases/cases.jsonl` holds 45 cases with their answers, for testing an implementation: 11 checks, 22 runs and 12 of
live flows. Twelve came with the last change. `Cases/make.py` writes it. The answers are the executable's, and for each the script also holds what was
expected, written by hand, and fails if the two differ. What is expected is the codes of a check, the frames that
matter at the end of a run, and what flows put on a channel; the rest of each answer was not checked by hand.

Live flows have been run in the executable on cases of their own. The comparison with the Rust is below.

Later on 2027-01-01 the Rust was rewritten to this model, with live flows. `tests/construct.rs`,
seeds 1, 4, 5 and 6, 800 flows each: all checks agree, and 2,089 runs at each of 54,507 calls. A run is cut short
when its board passes 300 frames, which was so for three. `tests/channel.rs`, seeds 21 to
23, 3,000 channels each: all 290,186 calls agree. Twelve bugs planted in copies were each caught, one only after the
random channels were given flows with results at two moments. Two reviewers then read the Rust against the Lean. Both found one difference on an ordinary flow that the comparison had not looked
at: the Rust called a name established when the flow had been given it. The comparison now reads that, and the end
of a run, too. The problems of a check are compared as a set: the Rust reports them in another order, and stops at
those found while reading the flow.

The rule for what belongs together was changed on 2027-01-01, after Neon's review of the RFCs. Before, an entry also answered for what it
reached through another of the set, so two checks of a draft revised after a failed check never joined. Old and new
were compared on 6,000 random channels: no set was lost of some 5,200, 108 were gained, and none of those has an entry
that by itself goes back to another version. Neon then attacked the new rule and found nothing it joins
wrongly. Two things revised apart from one failed test of both still never join. That was left: each was made in
sight of the old other.

After the last change of that day, that script with the older kernel, seed 1, 2,500 flows: all checks and all 1,511
runs agree. It has no loop, no choosing and no constructs, so it shows only that the rest is as it was.
`tests/construct.rs` was not run again then.

The Rust has since followed that change, and both were run again late on 2027-01-01. `tests/construct.rs`, seeds 1, 4, 5 and
6, 800 flows each: all checks agree, and 2,104 runs at each of 48,104 calls. `tests/channel.rs`, seeds 21 to 23, 3,000
channels each: all 290,186 calls agree.

## What is not in the model

- What the program prints of a construct. That the definitions are right is proved; that `treeJ` prints them rightly is not.
- That what an integrator is shown lists all that added nothing before it. `lost_grown` is about the construct of a whole
  list of steps and `prune_lost` about cutting one down where every round and branch is wanted. Nothing is proved about
  the lists in each step's own view (`views`).
- Which steps that added nothing matter to an integrator. Outside the rounds and branches left out it is told of every one
  before it, a step that makes only notes included, and of all those inside a flow used as a step. Each has its id.
- Whether a round or branch that is left out mattered. An integrator is not told that a step in it failed.
- A step that completed and left out a result it could have made. It is not listed: it was neither skipped nor passed over.
- The order of items chosen again. Each is handed over where it came last, so of three who chose one, two, one, a step
  that only reads its frames gets two, then one, under the third one's name. The construct has all three in order.
- An item that goes from one run to another over a channel: each entry is one frame, so a flow that provides the same
  item in each of 12 rounds puts out 12 entries.

- What a value says, whether a component's work is right, and time.
- Finding a step's command from its config, type URL prefixes, and the rules on how names are spelled.
- Config checks. The kernel refuses a bad config before a run.
- For a channel: messages lost or repeated by a network, people joining or leaving, permissions, and a
  channel that forgets. An agent's progress, before its step ends, is on no board or channel.
- That a step or a person ever answers. `goes_quiet` bounds turns, not waiting.

## Reviews

Gemini Neon, Gemini Carbon and Claude Fable read all of it on 2026-12-29 and found no theorem false. What they found
wrong in the wording is corrected above. What they found wrong in the model was changed: a flow set
itself off by reading what it wrote; a run got its frames grouped by name and not in the channel's order;
`onward` depended on how the flows were listed; a flow that reads nothing counted as a writer. Five
theorems come from their lists of what was missing: `move_complete`, `answers_for`, `answered`,
`circuit_delivers`, `comes_to_rest`.

The same three then attacked the design. What a circuit's check leaves to the reader of the documents,
that a flow's ports match its manifest, came from there.

Taking and references were added on 2026-12-30, after those reviews. `Shared.lean` is new, and `Runs` and
`Delivers` changed most.

All of that was of the model before 2026-12-31. The rewrite of `Coordination` has not been reviewed.

On 2026-12-31 Neon read both libraries again, after live flows and constructs were added. No theorem was false,
and the rule for what belongs together was: it sent draft 2 on an approval of draft 1. Two rules proposed in its
place were broken by Neon before anything was proved of them, and the third is the one above. Neon wrote most
of the proofs in `Work`, `Channel`, `Delivers`, `Quiet` and `Exec`; they were compiled, and small errors mended, here,
with every definition and statement checked to be as it was given. The statements of `Channel` to `Exec` have not had a
review of their own.

Later on 2027-01-01 Neon read the last change twice. The first reading found that one branch which only makes notes looked
like a silent one, and that a step skipped in the round still going on was not listed. Both were changed, each with a
case. The second found no theorem false, and four things: steps that have nothing to do with an integrator can be listed;
the order of items chosen by several branches follows the last of them (from the first reading); three sentences
here said more than the theorems, and were corrected; and an empty step name, which no check refuses, could
confuse a nested parallel with a third branch in what the program prints. The first two are in "What is not in the model".
