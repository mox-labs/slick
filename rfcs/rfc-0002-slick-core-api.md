# RFC-0002: slick core API

- Feature Name: `core_api`
- Start Date: 2026-11-06
- Revised: 2026-12-31
- Status: draft, built in the 0.4.0 alpha. RFC-0003 and RFC-0004 came later, and where they differ from this one
  they hold. The names as built are those of `api/proto`: `fail` is gone (a host calls `retry` or `skip`), `skip` takes
  a reason, and the label is `slick/v1alpha1`

## Summary

slick lets a component say what each thing it can be asked to do requires and what it provides.
A composition of components that is configurable for a specific case is what slick calls a
flow, and what the components say is precise enough that a flow is checked before anything
runs. The steps of a flow share one board: each step is handed what it requires from the board
and adds what it wrote.

slick is the semantics of that composition, in two halves. One half says whether a flow is
valid, and it is the check. The other says what a valid flow does to the board: which step is
due and what it is handed. It is the stepping logic. slick provides both and runs nothing. The
program that builds the components runs them, and slick calls it a host.

This RFC defines slick's core API in four parts. The first is what a host is handed for a step
and what it answers: the **component protocol**. The second is how a component describes
itself: the **manifest**. The third is how a flow is written, what the check verifies and what
a run does: **composition**. The fourth is the board: the **Construct**.

## Motivation

A model can now write the code for a job whenever it is asked. That makes generating the
default: every job gets new code, and every time that code has to be written, read and checked
before anyone can trust it. Composing is inherently more efficient. A component that exists is
already validated, so the model puts existing components together and writes only the glue and
whatever is missing.

That works only with components made for it. slick's components are ACES components:
adaptable, composable and extensible. The core of a component does the work, and the protocol
that reaches it (REST, a command line, MCP) is a layer over the core. Mapping a protocol onto a
core is easy work for a model. So a component gains a protocol without its core changing, and
nothing about composing it depends on how it is reached.

The model also has to be able to interpret the building blocks it has. An API contract says how
to call a component. It does not say what the component is for, or what it needs from the ones
before it. So each component carries a semantic contract beside its API contract, in one
manifest: what it is for and, for each thing it can be asked to do, a command, what that
requires and what it provides. Hence the name: Semantic LLM-Interpretable Component Kit.

Writing a flow is then configuration. A flow can be wrong in its wiring: a step requires
something that no earlier step provides.
Because every manifest says what its commands require and provide, a program finds that by
reading the flow, and names the step and what it is missing. So a flow a model writes is
checked against the manifests before anything runs, and a flow that passes is handed to a host,
which runs its steps.

This RFC defines the least that has to be written down for that to hold. The design is worked
on two flows, an issue digest and a review panel. As a test, one
model wrote thirty flows for six tasks from the manifests and a short spec of the language. All
thirty pass the check, and twenty-nine do what a flow written by hand for the same task does.
The test ran no component, and no task needed a loop or a flow used as a step (3.6).

## Guide-level explanation

### The shared model

Three workers sit in a row. The first is handed an empty board. It does its work, pins one
finished item to the board and hands the board on. The second reads only the items it needs,
pins its own result and hands the board on. The third does the same, and the board that leaves
it holds the result of the whole job. In slick's words each worker is a step, the board is the
Construct and a pinned item is a frame. The vocabulary:

A piece of work that a host can run is a **component**. It is complete without any flow: a
person can run one by hand and get its result.

One thing a component can be asked to do is a **command**. recon, a real component that
collects sources into an archive and answers queries over it, has two: `survey` and `query`.

The name of one kind of data is a **type URL**, written as a protobuf message name such as
`recon.v1.SurveyDocument`. With it, "this command needs what that one writes" is a comparison
of two names, which a program does before anything runs.

A component's description of itself is its **manifest**: what it is for and, for each command,
the type of its config, the types it **requires** and the types it **provides**.

A composition of components that is configurable for a specific case is a **flow**. It is
written as a list of steps, run in the order written, where each step is one use of a command.
It is itself a component with a manifest, so it can be run by hand or be a step of another flow.

A name for something that holds at some point in a flow, such as `question-given` or
`digest-written`, is a **condition**. A flow starts from some conditions, its context, and is
meant to end with others, its outcomes. Together they are the flow's situation. A type says
what a piece of data is, and a condition says what it means in this flow: two queries both
write rows, and only the flow knows which are the open issues.

One use of a command in a flow is a **step**: a name, a description of this use, and a config
whose type picks the command. It requires what its command requires and can add names it waits
for. It provides what its command provides and can add conditions it achieves.

One item on the board is a **frame**: a name, the step that added it, and a value. The name is a
type URL or a condition. A condition's frame carries what its step's command wrote, so a step
that waits for a condition is handed that result.

The board is the **Construct**. Frames are added to it and are never changed or removed. It is
a composite: a loop's rounds and a parallel's branches each have a construct of their own inside
it. When
the board holds a frame for every name a step requires, the step is **ready**. A ready step is
handed every frame of those names and nothing else. A step that is not ready at its turn is
skipped, so a step never runs on data that does not exist. With a board, a command knows the
types it requires and never which component its data comes from.

A component whose config holds other components is a **combinator**. It does no work of its own:
it says how the others are used. slick ships three. `Parallel` steps lists of steps side by side.
`Loop` steps one list round after round. `Integrate` takes several constructs and brings them
together into one result. A flow's own steps run one after another, which
needs no combinator.

### Who does what

Three parties take part: you, slick and a host. **You**, a person or a model, write a manifest
for each component and a `Flow` for each composition. Together they are the **catalog**. slick
provides a table of what a host can run, the **registry**. A host fills it when it starts: each
component's manifest and, under each command's config type, what builds the component from a
config.

| | Holds | Decides |
|---|---|---|
| You | manifests and flows | which commands, in what order, under which conditions |
| slick | the registry, the check, the stepping logic | whether a flow passes; which step is due and what it is handed; what a run's result is |
| A host | the components, built from their configs | when to run a step that is due; whether to retry or skip one that failed; when to stop |

The check runs twice: against the catalog's manifests when a flow is written, and against the
registry in the host. There the host also hands each step's config to what was registered for
it, so a config the component refuses fails before anything runs.

### A component and its manifest

A component has one manifest, however many commands it has. The examples use real components
of gnx, the collection these flows are composed from. recon's manifest, as proposed here:

```yaml
apiVersion: slick/v1
kind: Capability
metadata:
  name: recon.v1.Recon
spec:
  description: Collects sources into an archive on disk and answers read-only SQL over it.
  commands:
    - name: survey
      description: Plans a mission, then collects every table into a new archive on disk. The config has one field, `mission`.
      config: recon.v1.SurveyConfig
      provides: [recon.v1.SurveyDocument]
    - name: query
      description: Runs one read-only SQL SELECT over the archive a survey names and writes the rows it returns. The config has one field, `sql`.
      config: recon.v1.QueryConfig
      requires: [recon.v1.SurveyDocument]
      provides: [recon.v1.QueryRows]
```

No host can run recon as a step yet, and every `recon.v1` name is recon's to decide.

The outer fields are the envelope of the Kubernetes Resource Model, the KRM envelope:
`apiVersion`, `kind`, `metadata.name`, `spec`. Every slick document takes it, because people
and models already know how to read it. `kind` says which sort of component the document
describes. A `Capability` or an `Agent` has commands, a `Flow` has steps, and a `Combinator` is
one of slick's two. A `Capability` is an algorithm, a tool. An `Agent` reasons: it runs an agent
definition on an agent runtime, and the definition holds the agent's prompt, model, tools and
skills, as Anthropic's agent file for Claude Code does. slick reads none of that, so the two
kinds are written and checked alike.

A command has five fields. `name` and `description` say what it does. `config` is the type of
the config a step that uses it is written with, and a step picks the command by that type.
`requires` and `provides` are the types of the data it reads and writes; an empty list is left
out, as `requires` is for `survey`. A command with more than one possible result
lists them all and says in its description which are written only sometimes.

**No command is described with a condition.** A manifest describes a command in every use, and
a condition belongs to one flow.

**Nothing in a manifest says how the component is reached.** A host steps components in its own
process. Something reached another way, a REST call, a command line or an MCP server, is
reached through an adapter component, one for each protocol and not one for each tool. A step's
config says which call to make, as it configures any command.

### Composition: a flow

The issue digest uses recon's two commands and one model call. The model call is a component of
matrix, the Python host in gnx. It is real and has no manifest yet, so this one is proposed and
its names are matrix's to decide:

```yaml
apiVersion: slick/v1
kind: Capability
metadata:
  name: matrix.v1.model-step
spec:
  description: One model call as a component.
  commands:
    - name: call
      description: Renders what it is handed into its prompt, calls the model once and writes the answer. The config has one field, `prompt`.
      config: matrix.v1.ModelStepConfig
      provides: [matrix.v1.model-call]
```

The flow:

```yaml
apiVersion: slick/v1
kind: Flow
metadata:
  name: gnx.v1.IssueDigest
spec:
  description: Snapshots a repository's issues, selects the open and the stale ones, and summarises them.
  provides: [digest-written]
  conditions:
    - {name: open-issues-selected, description: The open issues have been selected from the snapshot.}
    - {name: stale-issues-selected, description: The open issues with no update in 90 days have been selected from the snapshot.}
    - {name: digest-written, description: A five-line summary of both selections has been written.}
  steps:
    - description: Snapshot the repository's issues.
      config:
        name: survey
        typedConfig: {"@type": type.googleapis.com/recon.v1.SurveyConfig, mission: gh-audit}
    - description: Select the open issues.
      config:
        name: open-issues
        typedConfig: {"@type": type.googleapis.com/recon.v1.QueryConfig, sql: "SELECT number, title FROM issues WHERE state = 'open'"}
      provides: [open-issues-selected]
    - description: Select the open issues nobody has touched in 90 days.
      config:
        name: stale-issues
        typedConfig: {"@type": type.googleapis.com/recon.v1.QueryConfig, sql: "SELECT number, title FROM issues WHERE state = 'open' AND updated < date('now', '-90 days')"}
      provides: [stale-issues-selected]
    - description: Summarise both selections.
      config:
        name: digest
        typedConfig: {"@type": type.googleapis.com/matrix.v1.ModelStepConfig, prompt: "Summarise these issues in five lines, most urgent first."}
      requires: [open-issues-selected, stale-issues-selected]
      provides: [digest-written]
```

Each step is a description and a `config`. The config is the typed extension config of xDS,
Envoy's configuration API: the step's name and a `typedConfig`. `@type` names the config type of
one command, written as protobuf's `Any` asks, with the prefix `type.googleapis.com/`. The
fields beside it are that command's config. Nothing else says which command a step
uses, so recon's query appears twice, as two steps with two configs.

The wiring follows the data. `survey` writes the survey document and the query command requires
that type, so none of the three steps lists anything for it. Both queries write
`recon.v1.QueryRows`, and the type cannot say which rows are the open issues, so each query
states a condition it achieves. `digest` uses a general command: the model call requires no
data and works on whatever it is handed. So its step lists the two conditions: it waits for
both and is handed what the two queries wrote.

The flow provides `digest-written`, which is what it is for, and requires nothing, so it starts
from an empty board. `conditions` is the flow's index. Each condition the flow uses is described
there once. A step can achieve only a condition that is in it.

**State a condition where the types do not already say what you mean.** There are three such
places: to hand a result to a step whose command requires no data; to tell that step which of
two results of one type it gets; and to say what the flow as a whole is given and achieves.
Where a type already says it, a step lists nothing.

**The check reads names only, before anything runs.** It walks the steps in order and asks of
each: is every name it requires given to the flow or provided by an earlier step? A name counts
as provided when an earlier step can provide it; whether a run puts it on the board is a
separate matter, and the review panel below turns on it. When a flow does not pass, the check
answers with problems. Each gives a code for the kind of problem, the step and the names it is
about, and a sentence on what would put it right. Five changes to the flow above, and what the
check answers:

| Change | The check's answer |
|---|---|
| `digest` moved to the front | `not-fed` on `digest`: `open-issues-selected`, `stale-issues-selected` |
| `stale-issues` deleted | `not-fed` on `digest`: `stale-issues-selected` |
| `survey` deleted | `not-fed` on `open-issues` and on `stale-issues`: `recon.v1.SurveyDocument` |
| a requirement misspelt as `open-issue-selected` | `not-fed` on `digest`: `open-issue-selected` |
| `digest` also said to provide `recon.v1.QueryRows` | `not-a-condition` on `digest`: `recon.v1.QueryRows` |

The second is one the types alone would not catch, since the other query still writes rows.
The last is a claim the check refuses to count: a command provides data, in its manifest, and a
step adds only conditions.

### Composition: combinators

The review panel does different things in different runs. It uses matrix's agent step, which
runs one agent, and three commands of guild, which tallies a panel's verdicts and runs what
follows from them. Both are real components. Their manifests were written for the experiment of
3.6, and every type, config and command name in them is a placeholder:

| Command | Config | Requires | Provides |
|---|---|---|---|
| agent step, `run` | `matrix.v1.AgentStepConfig` (`agent`, `runtime`) | | `matrix.v1.AgentResponse` |
| guild, `tally` | `guild.v1.TallyConfig` | `matrix.v1.AgentResponse` | `guild.v1.Consensus` always; `guild.v1.Blocking`, `guild.v1.Dispute`, `guild.v1.Unanimity` each only when it applies |
| guild, `deliberate` | `guild.v1.DeliberateConfig` | `guild.v1.Dispute` | `guild.v1.Deliberation` |
| guild, `challenge` | `guild.v1.ChallengeConfig` | `guild.v1.Unanimity` | `guild.v1.ChallengeAnswers` |

A model wrote this flow from those manifests and a 158-line spec of the language, with no
checker in reach. It is one of the thirty flows of 3.6, unedited. The three reviewers sit
inside a `Parallel`. `tally`, `deliberate` and `challenge` list nothing, because the types in
the table already wire them. The two agent steps after the tally list what they wait for.

```yaml
apiVersion: slick/v1
kind: Flow
metadata: {name: guild.v1.ArchitectureReview}
spec:
  description: Gets independent verdicts from the dijkstra, vector and lamport reviewers, tallies them, deliberates and has Lotfi score a dispute, asks the panel for a dismissed concern when all approve, and closes with Ixian's validation criteria.
  requires: [question-given]
  provides: [guild.v1.Consensus, guild.v1.Blocking, guild.v1.Deliberation, lotfi-assessed, guild.v1.ChallengeAnswers, validation-criteria]
  conditions:
    - {name: question-given, description: The question for the architecture review has been given.}
    - {name: lotfi-assessed, description: "Lotfi has scored the dispute fuzzily, from the deliberation."}
    - {name: validation-criteria, description: Ixian has written validation criteria for the review's outcome.}
  steps:
    - description: Each reviewer gives an independent verdict on the question.
      config:
        name: reviewers
        typedConfig:
          "@type": type.googleapis.com/slick.v1.Parallel
          branches:
            - steps:
                - description: Dijkstra reviews the question.
                  config:
                    name: dijkstra-review
                    typedConfig: {"@type": type.googleapis.com/matrix.v1.AgentStepConfig, agent: dijkstra, runtime: hardline}
                  requires: [question-given]
            - steps:
                - description: Vector reviews the question.
                  config:
                    name: vector-review
                    typedConfig: {"@type": type.googleapis.com/matrix.v1.AgentStepConfig, agent: vector, runtime: hardline}
                  requires: [question-given]
            - steps:
                - description: Lamport reviews the question.
                  config:
                    name: lamport-review
                    typedConfig: {"@type": type.googleapis.com/matrix.v1.AgentStepConfig, agent: lamport, runtime: hardline}
                  requires: [question-given]
    - description: Tally the verdicts.
      config:
        name: tally
        typedConfig: {"@type": type.googleapis.com/guild.v1.TallyConfig}
    - description: When the reviewers disagree, the dissenters explain and the others respond.
      config:
        name: deliberate
        typedConfig: {"@type": type.googleapis.com/guild.v1.DeliberateConfig}
    - description: Lotfi scores the dispute fuzzily from the deliberation.
      config:
        name: lotfi-score
        typedConfig: {"@type": type.googleapis.com/matrix.v1.AgentStepConfig, agent: lotfi, runtime: hardline}
      requires: [guild.v1.Dispute, guild.v1.Deliberation]
      provides: [lotfi-assessed]
    - description: When all approve, ask the panel to name a concern it dismissed.
      config:
        name: challenge
        typedConfig: {"@type": type.googleapis.com/guild.v1.ChallengeConfig}
    - description: Ixian gives validation criteria for the outcome.
      config:
        name: ixian-criteria
        typedConfig: {"@type": type.googleapis.com/matrix.v1.AgentStepConfig, agent: ixian, runtime: hardline}
      requires: [question-given, guild.v1.Consensus]
      provides: [validation-criteria]
```

`Parallel` is a step whose config holds branches. Each branch is a list of steps and starts
from the board as it was when the `Parallel` was reached, so no reviewer is handed another
reviewer's verdict. The steps after it see what every branch wrote, in the order the branches
are written.

The flow has no branching construct and needs none. `deliberate` requires `guild.v1.Dispute`,
which the tally writes only when the reviewers disagree. The check passes the flow, because the
tally can provide a dispute. In a run where the reviewers agree, no dispute is on the board, so
`deliberate` is not ready at its turn and is skipped. `challenge` is skipped in the other kind
of run ("A run" below shows both).

A step that follows two alternatives waits for a condition that the last step of each states.
If `lotfi-score` and `challenge` both stated `panel-settled`, a step waiting for it would be
handed Lotfi's assessment in one kind of run and the challenge answers in the other. So the
language needs no optional input.

The agent step is a general command, so each use of it says what it waits for. The reviewers
wait for `question-given`. `lotfi-score` lists two type URLs, so it is held back until both
exist and is handed both: a step can wait for data as well as for a condition. The flow's own
lists work the same way: `question-given` is a condition, because a question has no type any
command asks for, and `guild.v1.Consensus` is data, named by its type. What a flow requires is
also what starts it: a host that holds a question can start this flow, and no run starts
without one.

`Loop` is the other combinator. It steps its list a stated number of rounds, and each round
sees what the rounds before wrote. No task of the experiment called for one, and nothing in gnx
writes or revises a draft, so this example is a mock: the agents `writer` and `reviewer` do not
exist. It passes the check, and it was run on the TypeScript port of the rules.

```yaml
apiVersion: slick/v1
kind: Flow
metadata: {name: example.v1.DraftAndRevise}
spec:
  description: Writes a draft from a brief, then reviews and revises it for three rounds.
  requires: [brief-given]
  provides: [draft-written]
  conditions:
    - {name: brief-given, description: A brief for the piece has been given.}
    - {name: draft-written, description: A draft of the piece has been written.}
    - {name: review-given, description: A review of the drafts so far has been given.}
  steps:
    - description: Write a first draft from the brief.
      config:
        name: draft
        typedConfig: {"@type": type.googleapis.com/matrix.v1.AgentStepConfig, agent: writer, runtime: hardline}
      requires: [brief-given]
      provides: [draft-written]
    - description: Review and revise, three rounds.
      config:
        name: rounds
        typedConfig:
          "@type": type.googleapis.com/slick.v1.Loop
          rounds: 3
          steps:
            - description: Review the drafts so far.
              config:
                name: review
                typedConfig: {"@type": type.googleapis.com/matrix.v1.AgentStepConfig, agent: reviewer, runtime: hardline}
              requires: [draft-written]
              provides: [review-given]
            - description: Revise, from the drafts and the reviews so far.
              config:
                name: revise
                typedConfig: {"@type": type.googleapis.com/matrix.v1.AgentStepConfig, agent: writer, runtime: hardline}
              requires: [draft-written, review-given]
              provides: [draft-written]
```

A loop runs every round it states and has no condition to end early on (the decisions on
composition give the reason). What goes round has to exist before the first round: `review`
requires `draft-written`, so a step before the loop writes the first draft. A step is handed
every frame of a name, so in round 2 `review` is handed two drafts and in round 3 three.

`Integrate` is the third. Work done apart has to be brought together, and the step that does it
needs to know which pieces belong to each other. Two agents each write a design and the evidence
for it. A step handed four frames in a row cannot tell whose evidence is whose. `Integrate` is a
step that is handed the same frames as the constructs they were made in, one for each branch.
This step follows a `Parallel` whose two branches each state `design-written` and
`evidence-written`. It is a mock: the agent `synthesizer` does not exist.

```yaml
- description: Choose one design, weighing each by its own evidence.
  config:
    name: synthesize
    typedConfig:
      "@type": type.googleapis.com/slick.v1.Integrate
      with: {"@type": type.googleapis.com/matrix.v1.AgentStepConfig, agent: synthesizer, runtime: hardline}
  requires: [design-written, evidence-written]
  provides: [design-chosen]
```

It waits for conditions as any step does, so it does not matter whether the pieces came from a
`Parallel`, a `Loop` or separate flows used as steps. What `with` names does the work: any
command, so a function, an agent or a step a person answers. slick does two itself. `Last`, the
default, takes for each name the frames of the last step that wrote it. After a loop that is the
last draft, and the draft of round 2 when round 3 wrote none. `All` takes every frame. `Last`
after a `Parallel` keeps the branch written last and passes over the others, so a flow that weighs
candidates names an integrator.

The result goes under a condition of its own, here `design-chosen`. A later step that waits for
it is handed the result alone. The designs not chosen stay on the board, in their constructs.

**A flow can be a step.** A flow whose manifest gives a `config` type is used like any command:
a step names that type in its `@type`. A flow is configured where it is written, in its own
steps, so the step gives the config no other field. The flow's steps run on a board of their
own, which holds only the frames of what the flow requires, and of what the flow provides it
hands back only the frames its own steps wrote. A `Loop` or a `Parallel` is different: its
steps start from the board of the flow they are written in, and what they write goes onto it.
`Integrate` holds no steps and is used as a step is, with lists of its own. A step that uses a
flow, a `Loop` or a `Parallel` lists no `requires` or `provides`: the
flow's manifest states them, and inside a combinator each step states its own.

**A flow of its own narrows what a command is handed.** A command that requires a type is
handed every frame of that type on its board, and no condition changes that. `tally` requires
`matrix.v1.AgentResponse`, which every agent step writes, so one more agent step before the
reviewers passes the check and gives `tally` a fourth response. With the reviewers and `tally`
in a flow of their own, `tally` is handed three again, because that flow's board holds nothing
else. Both were run on the reference flow for this task (3.6).

### The Construct

A run keeps one board, and a flow used as a step keeps one of its own inside it. When a step
completes, the board gains a frame for each piece of data its command wrote and a frame for
each condition the step achieves. The issue digest, run with every command writing all it
provides:

| Step | Is handed | Adds |
|---|---|---|
| `survey` | nothing | `recon.v1.SurveyDocument` |
| `open-issues` | `recon.v1.SurveyDocument`, from `survey` | `recon.v1.QueryRows`, `open-issues-selected` |
| `stale-issues` | `recon.v1.SurveyDocument`, from `survey` | `recon.v1.QueryRows`, `stale-issues-selected` |
| `digest` | `open-issues-selected`, from `open-issues`; `stale-issues-selected`, from `stale-issues` | `matrix.v1.model-call`, `digest-written` |

The run ends with `digest-written` established: the board holds a frame of it. `digest` is
handed two frames out of the five on the board, and each carries rows. It never sees the survey
document.

**Waiting for a condition keeps a step apart from what is behind it.** `digest` could have
listed `recon.v1.QueryRows` in its `requires` and been handed the same rows. It would then name
recon's type, and swapping recon's query for another component that selects issues would break
it. Both were run through the check, with a made-up `example.v1.ListIssues`, which writes a
type of its own, as the replacement:

| `digest` requires | As written | Selecting component replaced |
|---|---|---|
| the two conditions | passes | passes |
| the conditions and `recon.v1.QueryRows` | passes | `not-fed` |

**Kept whole, the Construct is made of constructs.** The rules read it flat, as the table does: a
list of frames in order. It also keeps how they were made. Three rounds of a loop are three
constructs inside the flow's, and two branches are two. A run's result has these, and for each
flow used as a step the board that flow worked on, so a person can look at what was not handed
on. No step can depend on that inner board. It is handed only what the flow provides.

The Construct is not a log of the run. It holds what the steps wrote. Which steps were retried
and how long anything took is the host's record.

### A run

A host does not work out what to step next. It asks slick's stepping logic, runs what it is
handed, and answers. A sketch of a host's loop in Python, with the calls of section 1 of the
Reference; no host has stepped a run with them yet. `given` is the frames the flow is
started with, here one for `question-given`.

```python
run = slick.start("guild.v1.ArchitectureReview", given)   # refused unless the flow passes the check and `given` is what it requires
while step := slick.next(run):                    # a step that is due, with the frames it is handed
    component = registry.build(step.use.config)   # picked by the config's type
    try:
        frames = await component.run(step.frames)             # the host does the running
        slick.complete(run, step.id, step.attempt, frames)    # slick adds the conditions' frames
    except Exception:
        slick.fail(run, step.id, step.attempt)
        slick.skip(run, step.id)                  # or slick.retry: the host's policy
result = slick.result(run)                        # the board, and which outcomes were established
```

slick decides what is due, and the host decides everything else: the order across the branches
of a `Parallel`, how many steps run at once, retries and time limits. Whatever order the host
takes, and however often it retries, a run that reaches its end leaves the same board, unless
the host skips a step: slick places a step's frames by where the step is written and not by
when it finished (proved, 3.6).

"Skip" has two uses. slick skips a step that is not ready and never hands it out, which follows
from the board. A host skips a step that failed, which is its own choice: with `retry` it has
the step handed out again instead.

The review panel in two runs. The tally writes the consensus in both, and a dispute or
unanimity in one each. Neither run has a blocking verdict:

| Step | The reviewers disagree | Every reviewer approves |
|---|---|---|
| the three reviewers | each handed `question-given`; each adds an agent response | the same |
| `tally` | handed the three responses; adds the consensus and a dispute | handed the three responses; adds the consensus and unanimity |
| `deliberate` | handed the dispute; adds the deliberation | skipped: no `guild.v1.Dispute` |
| `lotfi-score` | handed the dispute and the deliberation; adds a response and `lotfi-assessed` | skipped: no `guild.v1.Dispute`, no `guild.v1.Deliberation` |
| `challenge` | skipped: no `guild.v1.Unanimity` | handed unanimity; adds the challenge answers |
| `ixian-criteria` | handed `question-given` and the consensus; adds a response and `validation-criteria` | the same |
| **Established** | the consensus, the deliberation, `lotfi-assessed`, `validation-criteria` | the consensus, the challenge answers, `validation-criteria` |
| **Not established** | the blocking verdict, the challenge answers | the blocking verdict, the deliberation, `lotfi-assessed` |

**A run's result is its board and, of the names the flow provides, which were established and
which were not.** A name is established when the board holds a frame of it. A run that ended is
not thereby a run that worked: the result says what it left.

## Reference-level explanation

### 1. Component protocol

The protocol is what crosses between slick and a host: a step goes out with its frames, and
frames come back. slick does not define what a component looks like inside a language. A
component is whatever the host's registry builds from a config.

**The registry.** slick provides the registry and registers nothing itself. A host fills it
when it starts. It exists in Rust, as a map from a type URL to a function from a config to a
component.

**The calls.** They are functions of slick's library. `start` returns the run, and every other
call takes it first; the table leaves it out.

| Call | What it does | Refused when |
|---|---|---|
| `start(flow, given)` | Begins a run of a flow from the frames it is given. | the flow does not pass the check; a name the flow requires has no frame in `given`; a frame in `given` has a name the flow does not require |
| `next()` | Hands out a step that is due, as a `Step`, or nothing when no step is due. When several are due, it hands out the one written first. | |
| `complete(id, attempt, frames)` | Ends the step with the data frames its command wrote. slick adds the frames of the conditions the step achieves. | the step is not handed out; `attempt` is not the one handed out; a frame's name is not one the command provides (`not-provided`); no frame is given and the step achieves no condition |
| `choose(id, attempt, places)` | Ends the step by choosing among the frames it was handed, by their places. The conditions the step achieves carry the values chosen. | the step is not handed out; `attempt` is not the one handed out; a place names no frame (`not-handed`); nothing is chosen or the step achieves no condition |
| `fail(id, attempt)` | Marks the attempt failed. Nothing is added. The step waits for the host. | the step is not handed out; `attempt` is not the one handed out |
| `retry(id)` | Puts the step back as due. The next `next` hands it out as a new attempt, and the attempt before it can no longer answer. | the step is neither handed out nor failed |
| `skip(id)` | Ends the step with nothing added. | the step is neither handed out nor failed |
| `result()` | The run's result so far, a `RunResult`. | |

Every other move is slick's own and needs no call: a step that is not ready is passed over, a
flow, `Loop` or `Parallel` is entered and left, and a loop begins its next round. No call stops
a run: a host makes no further call, and `result` reads the board at any point.

**When `next` returns nothing.** Either the run is finished, or every step that is due is with
the host, handed out or failed. The host holds those steps, so it knows which: a run is
finished when `next` returns nothing and the host holds no step. Several steps are due at once
only in a `Parallel`, one in each branch. A step that has ended, by `complete` or by `skip`,
takes no further call.

**Why `choose`.** A person picking one of three candidates writes nothing new. `complete` would
have them return a copy under a type their command declares. `choose` names the one picked, so the
result is a value that was handed over and cannot be another. It is open to every step and not
only to one that integrates. `Last` and `All` are two choices slick makes itself, so a host is
never handed those steps.

**What a host is handed.**

```protobuf
// One step that is due, handed to a host by `next`.
message Step {
  // Where the step stands in the run, a path joined by `/`: each step around it that uses a
  // flow, outermost first, and then the step. Each is written as its name and, for every loop
  // around it in its own flow, `#r` and the round. `refine/write#r2` is `write` in round 2,
  // inside the flow used by step `refine`. The same in every implementation.
  string id = 1;
  // From 1. `complete` and `fail` name it, so an attempt the host gave up on cannot answer later.
  uint32 attempt = 2;
  // The step as the flow wrote it. The type URL of its config picks what the host runs: the
  // host's registry is filled under that type URL.
  SemanticExtensionConfig use = 3;
  // The step's inputs: every frame of every name it requires, in the order they were added.
  // It sees nothing else of the board.
  repeated Frame frames = 4;
  // For a step that integrates, and no other: the same frames, kept apart as they were made.
  Construct construct = 5;
}
```

A name can have more than one frame: one for each step that wrote it, one for each round of a
loop, and more than one from a single answer, because a command can write several frames of one
name. The step is handed them all.

### 2. Manifest schema

**Names.** A type URL is written as a full protobuf name (`recon.v1.QueryConfig`). Inside a
config or a frame's value it takes the form protobuf's `Any` asks for, a prefix, a `/` and then
that name (`type.googleapis.com/recon.v1.QueryConfig`). Two type URLs are the same when the text
after the last `/` is the same. The prefix carries no meaning: it is there because `Any` asks
for one. That rule holds wherever slick reads a type URL: in a config's `@type`, in a
`requires` or `provides` list, and in the name of a frame a host gives. slick writes the name
without the prefix, on a frame and in a problem. A condition is a name the flow's author makes up, in lowercase words joined by
hyphens, and lists in the flow's index. Every rule in §3 treats a name as opaque: no rule reads
its spelling.

**Text.** A document is YAML or JSON. It is the protobuf message below in its JSON form, with
lowerCamelCase field names. A document is closed: a field slick does not know is refused, so a
misspelt `requires` cannot pass as an absent one. An unknown `apiVersion` or `kind` is refused
before anything else is read (`bad-manifest`).

**Which fields each kind uses.** One `spec` serves every kind.

| `kind` | `spec` fields |
|---|---|
| `Capability`, `Agent` | `description`, `commands` (at least one, each with its own name) |
| `Flow` | `description`, `requires`, `provides`, `conditions`, `steps`, and `config` if the flow is used as a step |
| `Combinator` | `description`, `config` |

The check treats a `Capability` and an `Agent` alike. An agent is general, so its manifest says
only what holds in every use: the
config that picks the agent, and that it writes a response. What an agent waits for is stated
at each use, in the step's `requires`. The agent step's config in this RFC's flows
(`agent: dijkstra, runtime: hardline`) is a placeholder; `hardline` is a model runtime of
matrix's, used as a stand-in name. In matrix the runtime is an extension of its own with its
own typed config, and a step names an agent already bound to one. One manifest of kind `Agent`
describes the agent step, once, and a step's config picks the agent: no manifest is written
for each agent. Today that manifest is the host's.

Every field of a written document, and what reads it:

| Field | What it holds | Read by |
|---|---|---|
| `apiVersion` | `slick/v1` | the reader, first |
| `kind` | `Capability`, `Agent`, `Flow` or `Combinator` | the reader: which `spec` fields apply |
| `metadata.name` | the component's name, a full name in its owner's package | people and models; a run's result |
| `spec.description` | what the component is for | people and models |
| `spec.commands[].name`, `.description` | what the command is called and does, and the fields its config takes | people and models |
| `spec.commands[].config` | the type of the config a use of the command is written with | the check, to find the command a step uses; the registry |
| `spec.commands[].requires`, `.provides` | type URLs: the data the command reads and writes | the check and the run |
| `spec.config` | for a flow or a combinator, the type a step that uses it is written with | the check |
| `spec.requires`, `spec.provides` | for a flow: what it starts from and what it is meant to end with | the check and the run |
| `spec.conditions[].name`, `.description` | the index: each condition and what it means | people and models; the check, for what a step can achieve |
| `spec.steps[]` | the flow itself, in order | the check and the run |

**A step** is a semantic extension config: xDS's typed extension config, a description, and the
two lists. The message `SemanticExtensionConfig` below gives each field. A config is written
as its own message (`@type` and its fields), as in every listing here, or through xDS's
`TypedStruct`, which carries the type URL and the fields as plain JSON, for a reader that does
not hold the message's definition. slick reads the type URL either way.

**The two combinators** are components of kind `Combinator`. slick ships their manifests and
owns their config messages, `slick.v1.Loop` and `slick.v1.Parallel`, which close the listing
below. More are added in slick and not by a host.

```protobuf
// Describes one component, once: one manifest for each component, whatever it can be asked to
// do. It is written in the KRM envelope (`apiVersion`, `kind`, `metadata`, `spec`), and it is one
// type for every component. The YAML a person or a model writes is this message in protobuf's
// JSON form.
message Manifest {
  // `slick/v1`.
  string api_version = 1;
  // `Capability`, `Agent`, `Flow` or `Combinator`.
  string kind = 2;
  Metadata metadata = 3;
  Spec spec = 4;
}

message Metadata {
  // The component's name, a full name in its owner's package (`recon.v1.Recon`).
  string name = 1;
}

message Spec {
  string description = 1;
  // `Capability` and `Agent`: what the component can be asked to do, each command described.
  repeated Command commands = 2;
  // `Flow` and `Combinator`: the type URL of the config a step that uses it is written with.
  string config = 3;
  // `Flow`: what it starts from: its context conditions, and the type URLs of data its commands
  // read that no step writes.
  repeated string requires = 4;
  // `Flow`: what it is meant to end with, its outcomes: conditions, or the type URLs of data
  // its steps write.
  repeated string provides = 5;
  // `Flow`: the index of its conditions.
  repeated Condition conditions = 6;
  // `Flow`: the flow itself, its steps run in the order written.
  repeated SemanticExtensionConfig steps = 7;
}

// One thing a component can be asked to do, described the way an API spec describes an
// operation: what it is configured with, the data it needs and the data it gives.
message Command {
  string name = 1;
  string description = 2;
  // The type URL of the config a use of this command is written with. A step picks the command
  // by it. The config message is the component's to define, not slick's.
  string config = 3;
  // Type URLs: the data it reads, written by earlier steps.
  repeated string requires = 4;
  // Type URLs: the data it writes.
  repeated string provides = 5;
}

// One entry of a flow's index of conditions: where a condition's meaning is kept. A step can
// achieve only a condition that has an entry.
message Condition {
  // The name the flow's `requires` and `provides`, and its steps', use.
  string name = 1;
  string description = 2;
}

// One use of a command in a flow, a step: xDS's typed extension config (a name and a config), a
// description of this use, and the conditions of the flow this use waits for and achieves.
message SemanticExtensionConfig {
  // `name` is the step's name, unique within its flow at every depth. The type URL inside
  // `typed_config` is the `config` of exactly one command, flow or combinator; the value
  // configures this use. slick does not check the value: that is the component's or the host's.
  xds.core.v3.TypedExtensionConfig config = 1;
  string description = 2;
  // What this use waits for, besides the data its command requires: conditions of the flow, or
  // the type URL of data it should wait for. It is handed every frame of each.
  repeated string requires = 3;
  // Conditions this use achieves, besides the data its command provides. Each has an entry in
  // the flow's index.
  repeated string provides = 4;
}

// The config of the combinator `slick.v1.Loop`: the steps, `rounds` times, each round seeing the
// rounds before.
message Loop {
  // At least 1.
  uint32 rounds = 1;
  repeated SemanticExtensionConfig steps = 2;
}

// The config of the combinator `slick.v1.Parallel`: each branch starts from the board the
// Parallel was reached with.
message Parallel {
  message Branch {
    repeated SemanticExtensionConfig steps = 1;
  }
  repeated Branch branches = 1;
}

// The config of the combinator `slick.v1.Integrate`: a step that brings constructs together. It
// requires and provides as any step does. What it is handed is kept apart as it was made, so it
// can tell one round, branch or flow from another.
message Integrate {
  // What does the bringing together: the config of any command, or `slick.v1.Last` or
  // `slick.v1.All`, which slick does itself. Without one it is `Last`.
  google.protobuf.Any with = 1;
}

// Of each name required, the frames of the last step that wrote one.
message Last {}

// Every frame handed.
message All {}
```

### 3. Composition

#### 3.1 What a step requires and provides

For a step that states `Rs` and `Ps` and uses a command that requires `Rc` and provides `Pc`:

- it requires `Rc` together with `Rs`;
- it provides `Pc` together with `Ps`.

A use can ask for more than its command and never for less. A step that integrates is this case, with the command its `with` names. `Last` and `All` require and
provide nothing of their own. `Ps` holds only conditions of the
flow's index: a command provides data, in its manifest, and a step cannot add to that. This is
the index rule. A step that uses a flow, a `Loop` or a `Parallel` states neither list.

The two lists appear at three levels, and hold different things at each:

| Where | `requires` holds | `provides` holds |
|---|---|---|
| A command, in a manifest | type URLs | type URLs |
| A step, in a flow | conditions or type URLs, added to its command's | conditions of the flow's index, added to its command's |
| A flow, in its own manifest | conditions or type URLs | conditions or type URLs |

#### 3.2 The check

The check walks the steps in order, keeping the names available so far, data and conditions
alike. In the table, R is everything a form requires and P everything it provides, as 3.1
gives them for a step.

| Form | Passes when | Then available |
|---|---|---|
| A step (R, P) | every name in R is available, every name in `Ps` is in the index of the flow the step is written in, and P is not empty | P as well |
| A flow used as a step (R, P, body) | every name in R is available, and the flow passes by the last row | P as well |
| `Loop` (n, body) | n is at least 1 and the body passes from what is available | all the body provides |
| `Parallel` (branches) | each branch passes from what was available at the `Parallel` | all the branches provide |
| A flow (R, P, body) | the body passes starting from R alone; the body provides every name in P; P is not empty; some step requires each name in R | nothing more: this is the whole flow |

An `Integrate` is a step to the check, by the first row, and has to require something.

`Loop` and `Parallel` are one rule to the check: each list of steps a combinator holds must
pass from what is available where the combinator stands, and the combinator provides what its
lists provide. They differ only in how a run steps the lists.

"Provides" is counted as available whether or not a run will put it on the board. The check
answers "can the wiring starve this step?" and not "will this step run?".

The last two clauses of the flow rule keep a flow's manifest true to its steps. A flow that
provides nothing leaves a caller nothing to use, and a name it requires that no step requires
would have a caller supply something the flow never reads. For both clauses a step inside a
`Loop` or a `Parallel` counts as a step of the flow, and a flow used as a step counts by its
own lists.

#### 3.3 Problems and their codes

```protobuf
// The answer to a check. The flow passes when there are no problems.
message CheckResult {
  repeated Problem problems = 1;
}

// One thing the check found wrong. A reader matches on `code` and never on `message`.
message Problem {
  // A stable name for the kind of problem. An open set: a reader that meets a code it does not
  // know treats the flow as not passing. Today, about a flow: `not-fed`, `not-a-condition`,
  // `nested-invalid`, `bad-config`, `no-provides`, `exports-not-provided`, `unused-requires`,
  // `stated-twice`, `unknown-component`, `flow-contains-itself`, `duplicate-name`. About the
  // catalog a flow is checked against: `bad-manifest`, `ambiguous-config`.
  string code = 1;
  // The name of the step it is about. Empty when it is about the flow itself.
  string step = 2;
  // The names it is about: type URLs or conditions, such as the ones nothing provides. May be
  // empty.
  repeated string names = 3;
  // What is wrong and what would put it right, for a person or a model.
  string message = 4;
}
```

| Code | When |
|---|---|
| `not-fed` | a step requires a name that is neither given to the flow nor provided by an earlier step |
| `not-a-condition` | a step states in its `provides` a name that is not in its flow's index of conditions |
| `no-provides` | neither the command nor the step provides anything, or the flow provides nothing |
| `exports-not-provided` | the flow provides a name none of its steps provides |
| `unused-requires` | the flow requires a name none of its steps requires |
| `nested-invalid` | a flow used as a step does not pass |
| `bad-config` | a `Loop` of no rounds, an `Integrate` that requires nothing, a field in `Last` or `All`, or a field besides `@type` in the config of a step that uses a flow. slick reads no other config: one a component refuses is the host's to report |
| `stated-twice` | a step that uses a flow, a `Loop` or a `Parallel` states a list of its own |
| `unknown-component` | a step's config type is the `config` of no command, flow or combinator |
| `duplicate-name` | two steps of one flow share a name, at any depth |
| `flow-contains-itself` | directly, or through other flows |
| `bad-manifest` | a document of an unknown `apiVersion` or `kind`, or with a field its kind does not use |
| `ambiguous-config` | two commands, flows or combinators in the catalog have one config type; refused when the second manifest is added, so that adding a component cannot break a flow that passes |

#### 3.4 The run

A run starts from the frames it is given, which are those `start` accepts (§1).

| Form | What it adds to the board |
|---|---|
| A step (R, P) | If every name in R has a frame, the step is handed every frame of those names, in board order, and a frame is added for each name in P it writes or achieves. Otherwise it is skipped and adds nothing. |
| A flow used as a step | If every name in R has a frame, its body runs on a fresh board holding only those frames. It hands back the frames of P that its own steps added, with the flow's step as their writer, and never a frame it was given. Otherwise it is skipped. |
| `Loop` (n, body) | The body, n times. Each round sees what earlier rounds added. |
| `Parallel` (branches) | Each branch starts from the board as the `Parallel` found it. Their frames are added when every branch has ended, in the order the branches are written. A result read before then does not show them. |
| `Integrate` | As a step. What it is handed is also shown as constructs: the board's own, with only the frames of R left in. `Last` ends at once, choosing for each name in R, in order, the frames of the last step that wrote one. `All` chooses every frame. |
| A list of steps | Each in turn, seeing what earlier ones added. |

What a completed step adds (§1 gives the answers `complete` refuses):

- **Data frames,** written by its command, which can write fewer than it provides.
- **Condition frames,** added by slick when the step completes. For each condition the step
  achieves: one frame for each data frame the command wrote, carrying that value, or one frame
  with no value if the command wrote none. The count is proposed and not ruled (Unresolved
  questions).
- **In one order.** First the data frames, as the command gave them. Then, for each condition
  in the order the step lists them, that condition's frames in the order of the data frames.
  slick writes the step's name on every frame, whatever the host put there.

A step ended by `choose` adds condition frames only, one for each value chosen, by the same rule.

The Construct gains one entry for each step that adds something, in this order, and one for each
round or branch that is not empty. Read flat, it is the list of frames the table gives.

A run ends when no step is left, or when the host makes no further call.

#### 3.5 What a pass means

- **Always:** everything a step requires is provided by an earlier step or given to the flow. A
  step moved before its provider, a provider removed, a misspelt name: each fails before
  anything runs.
- **If every step adds all it provides:** every step runs when its turn comes, and every outcome
  of the flow is established.
- **If a command writes one of its possible results:** the step waiting for another is skipped,
  and the result says which outcomes were not established.
- **Not promised:** that a component does what its description says, or that a step achieves
  the condition it states. A condition is the flow author's claim. Whether it held is known from
  runs.

#### 3.6 How far this is established

**Proved, in Lean 4**, for the language of 3.2 and 3.4 over opaque names (fifteen theorems of
the Lean model, eleven more for 3.1):

- a flow the check reports no problem for satisfies the flow rule of 3.2 (its last row), except
  for one clause the Lean rule does not have: that some step requires each name in R;
- a run never puts on the board a name the check did not count on, given that an answer
  outside what a step provides is refused and the run is given no frame the flow does not
  require;
- a run that reaches its end leaves the same board, whatever order the host took and however
  often it retried, if the host skipped no step;
- a run can be completed: when every step provides something and every answer is one
  `complete` accepts, a host that answers each step in turn reaches the end, with exactly the
  result of 3.4;
- in a passing flow given a frame of every name it requires, if every step adds all it
  provides, each step is ready when reached and the flow ends with a frame of every name it
  provides; this holds for a step at any depth: inside a flow used as a step, in every round
  of a `Loop` and in every branch of a `Parallel`;
- a step requires and provides everything its command does, and everything it adds;
- a step the index rule finds no problem with provides only its command's data and names of
  the flow's index;
- in a flow the whole check reports no problem for, every step at any depth provides something
  and achieves only conditions of the index of the flow it is written in.

`start` makes both assumptions about the given frames true.

Not proved: that step names are unique; finding a command by its config type; a flow that
contains itself; that every order of answering reaches the end when the host retries a finite
number of times (one order is shown to). The Lean model does not hold values, so what a frame
carries is outside it. It does not tell a type from a condition either, so an index that lists
a type URL is not refused there.

**The composite Construct, `Integrate` and `choose`** are proved in the newer model,
`formal/`, which holds values:

- the Construct read flat is the board of the run, at every point of it;
- an integrator is shown the frames the rules hand it, in the same order, and no others;
- what `Last` takes of a name is the end of that name's frames, so none was written after it;
- `Last` can choose whenever its step is ready, so slick never has to ask a host;
- what was proved of a run in that model (it ends, it adds only names the flow accounts for, and a
  missing outcome is traced to a step) holds with `choose` among the moves.

The Rust was played against that model on 5,400 generated flows:
4,223 passed the check and ran, with 133,513 calls and no difference in any answer, board or
construct shown. Each of five bugs planted in copies was caught. That is search and not proof, and
every component was a stand-in. No person or agent has integrated anything with it yet.

Four rules of this RFC are in neither the Lean model nor the port: where a type URL's prefix is
dropped, the order and the writer of a completed step's frames, the refusal of a field in the
config of a step that uses a flow, and which due step `next` hands out. The Lean model leaves
that last order free: its theorem on a run that reaches its end holds for every order.

**Tested.** A TypeScript port of the rules and the Lean executable agree on the check and the
run of 12,500 random flows, and of 12,000 more written with steps that state conditions and
flows that have an index. The four proto files lint and build, and five example manifests, a
`Step` and a `RunResult` parse as these messages.

**Tried with a model, as a registered experiment** (run with ix, gnx's experiment runner, on
2026-11-26). Given a spec of the language and the manifests, does an agent write a flow that
passes the check and does what a hand-written reference flow for the task does? One agent
(Claude Sonnet 5.5) with file tools only and no checker in reach, six tasks over nine
components, five sessions a task. No model grades: each flow is checked, then it and the
reference are run on the port and compared by which steps ran, whose frames each step was
handed, and what the flow provided. The threshold, registered before the run, was 0.8.

| Measure | Result |
|---|---|
| Flows that pass the check | 30 of 30 |
| Flows that also do what the reference does | 29 of 30 (0.967; 95% interval 0.833 to 0.994) |
| Verdict against the registered threshold | holds |
| The one miss | a literature-review flow that left the extraction replies out of what the flow provides |
| Cost of one session | about $0.04 |

What the 30 flows show about the design:

- **Where a type says it, nothing is stated.** In the three tasks whose commands are all typed
  (15 flows) no step lists anything. The types order the steps.
- **Conditions appear around general commands.** In the three tasks with an agent step
  (15 flows), steps wait for a condition 31 times and achieve one 13 times, each time one from
  the flow's index. Steps also wait for data by its type 20 times, as `lotfi-score` does, and
  no step states a type URL as something it achieves.
- **Every flow names data in its own `requires` or `provides`.** A flow that starts with a typed
  command has no other way to say what it is given.
- **All five review-panel flows put the three reviewers in a `Parallel`.** The reference
  written by hand for that task lists them in order.

What it does not show. It runs no component, so it says nothing about whether a written flow
does its job. No task called for a `Loop` or a flow as a step, and three of the six tasks are
two or three typed commands in the only order the types allow. The spec shows each way of
writing that the tasks need, so a pass says an agent applies what the spec shows and not that
it finds it unaided. One model was tried.

**Played out on the real flows** (2026-11-28). Four decisions were settled by making an edit an
ordinary author would make to a real flow and running each option on the port, over the six
reference flows and the 30 the agents wrote. The port holds no values and has
no `fail` or `retry`, so a play-out shows which steps ran and whose frames each was handed, and
not what a frame holds.

| Decision | The edit | What the run showed |
|---|---|---|
| Can a step provide data its command does not write? | In the literature review, `convert` is dropped and the `extract` agent is said to provide `fit.v1.ClaimsFile`. | With no rule the check passes, and `verify` is handed a frame named as a claims file from a step whose command writes only an agent response. The rule of 3.1 refuses the edit and none of the 36 flows. |
| Which frames is a command handed? | One agent step is added before the others. | The check passes. `convert` is handed two responses where it had one, and `tally` four where it had three. With the command and its writers in a flow of their own, `convert` is handed one again and `tally` three. |
| Can a run start with less or more than the flow requires? | One required frame is left out; the review panel is also given a `guild.v1.Dispute`. | Without its inquiry config the literature review runs four of its five steps before `verify` is skipped, and reports no error. Given the dispute, the review panel runs both alternatives although every reviewer approves. |
| Can a flow name data, and a step wait for data? | Both are forbidden. | 35 of the 36 flows would have to be rewritten. |

**Not done.** No host has stepped a run with the calls and messages of §1. The alpha implements
an earlier shape of this language. The registry cannot yet be filled from Python or TypeScript.

### 4. Construct

```protobuf
// One thing on the board: a piece of data a command wrote, or a condition a step achieved.
message Frame {
  // A type URL for data, a condition's name for a condition. The check and the run read nothing
  // else of a frame.
  string name = 1;
  // The name of the step that added it. Empty for a frame the flow was given. For a frame a
  // flow used as a step hands back, the name of that step.
  string step = 2;
  // The data. It names its own type. A condition's frame carries what its step's command wrote
  // (ruled 2026-11-26), so a step that waits for the condition is handed it. slick carries a
  // value and never reads it.
  google.protobuf.Any value = 3;
}

// The board, the Construct. It is a composite: what each step added, and a construct for each
// round of a `Loop` and each branch of a `Parallel`. Nothing on it is changed or removed.
//
// Read flat, it is a list of frames: each entry's `frames`, or those of its `construct`, in
// order. A step requires names of that list. The order is part of what a reader may rely on.
message Construct {
  message Entry {
    // The step that added this, by name. Empty for what the flow was given.
    string step = 1;
    // Of a `Loop`, the round, and of a `Parallel`, the branch, from 1. Otherwise 0.
    uint32 index = 2;
    // What the step added to this construct.
    repeated Frame frames = 3;
    // What was added in that round or branch. It is part of this construct.
    Construct construct = 4;
    // For a step that uses a flow: that flow's own board. It is here to be looked at and is not
    // part of this construct: `frames` has what the flow handed back. Only a run's result has it.
    Construct inside = 5;
  }
  repeated Entry entries = 1;
}
```

A frame names the step that added it and not that step's id. The entry it stands in gives the
round or branch.

A run leaves one message:

```protobuf
// The result of a run of a flow.
message RunResult {
  // The flow that was run, by name.
  string flow = 1;
  // The board when the result is read, the frames the flow was given first.
  Construct construct = 2;
  // Of the names the flow provides: those with a frame on the board, and those without. A run
  // that ended is not thereby a run that worked.
  repeated string established = 3;
  repeated string not_established = 4;
}
```

## Drawbacks

- **Order is the author's to get right.** Relisting the steps can fail the check or change what
  a step is handed. The check finds a wrong order before a run, but slick does not find the
  right one.
- **A command is handed every frame of a type it requires.** After a loop, or with two writers
  of one type, a name has more than one frame: two surveys in one flow both write
  `recon.v1.SurveyDocument`, and a query is handed both. A step that waits for a condition says
  which it means. A command that requires the type cannot, short of a flow of its own around it
  and its writer.
- **A step waits on presence, and presence stays.** A frame is never removed, so a condition
  never stops holding. Inside a loop, a step waiting for a condition is ready in every later
  round once the condition has been established, so a loop cannot branch round by round. A loop
  also runs every round it states, even when an early round finished the work.
- **A pass does not mean every step runs.** A command that writes one of its possible results
  leaves the step waiting for another skipped. The run's result says so; the check cannot.
- **A condition is a claim.** Nothing checks that a step achieves what it states. The index
  rule stops a step from claiming data by mistake, and an author who lists a type URL in the
  index as a condition can still claim it.
- **The same data can be on the board twice**, under its type and under a condition.
- **Nothing runs a step once for each item.** A command that works over many items is handed
  them all.
- **Two flows can name one thing differently.** Finding a saved flow by its conditions is the
  catalog's problem.
- **Every step crosses a language boundary.** The stepping logic lives in slick's library,
  which is Rust, and a host may be written in Python or TypeScript. So the frames a step is
  handed and the frames it writes pass between the two languages on each step.

## Rationale and alternatives

Two collaborators wrote this RFC, a person and a model. The person is the principal, accountable
for slick. Each decision carries its standing. **Principal**: it came from the principal.
**Ruled**: the principal's decision on a question put to them. **Agreed**: proposed in review and
accepted by the principal. **Proposed**: not yet put to them, or put and not answered. A standing
says where a decision came from and not how firmly it was said, and a row says so where that is known. "The last revision" is this RFC as it stood before
2026-11-26.

### Why declare so little

The evidence on models leans this way. When structure reaches a model as prose rules to keep
in mind, the behaviour of the code it writes falls: about 27 points across nine capable
configurations in one benchmark study, which scores behaviour by HTTP assertions (Dente et
al., 2026, one API contract, three runs per task). When structure reaches the model as
something to work inside or to check against, behaviour improves (Golatkar et al., 2026, a
preprint; Sharma, 2026, on SWE-bench Lite). So slick keeps structure out of the rules a model
has to remember and in a few declared fields that a program checks. None of these studies
measured flow authoring. The experiment of 3.6 did, for this design and one model.

What is written is small enough to count: a manifest has four envelope fields, a command five,
a flow five and a sixth if it is used as a step, a step four, and the two combinators three
between them. Each is read by a rule or by the person or model composing (§2).

One rule sorted what goes in now from what waits. **A field or a construct can be added later
without breaking a written flow, and can never be removed. A refusal is the reverse: added
later, it breaks the flows written in between.** So what nothing reads today is left out, and a
refusal that every flow written so far already satisfies goes in now.

### Decisions

**Component protocol.**

| Decision | Why | Standing |
|---|---|---|
| slick runs nothing. A host asks for a step, runs it and answers. | Scheduling, retries and time limits are policy and differ by host. slick keeps what must not differ: which step is due and what it is handed. | principal |
| A host finds what to run by the config's type, in a registry slick provides and the host fills. Nothing in a manifest says how a component is reached. | One way to name what a step uses. Whatever is not in the host's process is reached through an adapter component, so a manifest reads the same whatever is behind it. | principal |
| A step is handed only the frames of the names it requires. | A step that saw the whole board could depend on a frame it never declared, and the check would not know. | proposed; the Lean model's rule |
| A run starts with exactly what its flow requires: `start` refuses a missing frame and an extra one. | A flow used as a step already behaves so. Without the rule a run with a missing input runs part of its steps and reports no error (3.6). | agreed, 2026-11-28 |
| A completed step adds at least one frame. | A step that leaves nothing cannot be told from one that was skipped. Allowing an empty answer later is an addition and breaks nothing. | proposed; the alpha has it |
| `retry` puts a step back as due, and the next `next` hands it out. `complete` and `fail` answer only a step that is handed out. | Work reaches a host through one call. An answer for a step that already ended has nothing to end. | agreed, 2026-12-05; the Lean model's rule |
| When several steps are due, `next` hands out the one written first. No flag says a run is finished. | Two implementations hand out the same step, so a run can be replayed and compared. A host holds the steps it was handed, so it knows when none is left. A flag is an addition and can come when something reads it. | agreed, 2026-12-05 |

**Manifest schema.**

| Decision | Why | Standing |
|---|---|---|
| One manifest for each component, in the KRM envelope, and one type for every kind. | A component is a unit of responsibility and gets one description, and people and models already read the envelope. A manifest for each command, as the alpha has, leaves the component with none of its own. | principal |
| A manifest describes each command in type URLs: its config, the data it requires and the data it provides. No condition appears in it. | A manifest says what is true of a command in every use, as an API spec does for an operation. Only a flow knows its situation. | principal: no condition in a manifest, firmly; type URLs for a command, as a "maybe" |
| Requires and provides, and nothing else. | One kind of edge, so one rule for when a step is ready. The case made for an optional input, a step after two alternatives, is covered by a condition both alternatives state. | ruled |
| A flow is a component: it has a manifest, and its steps are its `spec`. | The flow document is the use. It can be run by hand or be a step of another flow, with no second kind of document. | principal |
| A document is closed, and its open sets are strings. | A misspelt field must not pass as an absent one. A new value of a closed set breaks every reader that assumed it closed; with a string, a reader refuses an unknown `kind` and treats an unknown `code` as not passing. | proposed |
| A type URL is compared without its prefix wherever slick reads one. | Protobuf gives a value's type with the prefix, so a host that names a frame from its value passes the prefix. One rule in one place covers it. Refusing the prefix in a list would need a code of its own, and every host would have to strip it. | agreed, 2026-12-05 |

**Composition.**

| Decision | Why | Standing |
|---|---|---|
| A step is a semantic extension config: a name, a typed config and a description. It picks its command by the type of its config. | It is xDS's typed extension config with a description, a shape that exists and that the registry is already keyed by. | principal, in question form |
| Conditions belong to the flow. A step states the ones it waits for and the ones it achieves. | A condition is a fact about one flow's situation, and a manifest describes a command in every use. | principal |
| The flow keeps an index of what each condition means. | Its meaning is written once, for whoever composes with the flow or reads a run of it. | agreed |
| A step achieves only conditions of the flow's index. A command provides data, in its manifest. | The check counts what a step provides as available. A type URL there would have it count data no command wrote, and hand a later command a frame named as one type and carrying another (3.6). The rule refuses none of the 36 flows and catches a misspelt condition where it is written. | agreed, 2026-11-28 |
| A step's lists are added to its command's. | A use can ask for more and never for less. If a step's list replaced its command's, a `deploy` step stated to wait only for the tests would pass with `build` deleted, and then run without the build. | proposed; proved for one step |
| A flow's own lists, and a step's `requires`, can hold a type URL as well as a condition. | A flow that starts with a typed command has to say what data it is given. Forbidding it would have 35 of the 36 flows rewritten (3.6). | agreed, 2026-11-28 |
| Steps run in the order written. | The listed order is what a reader sees and what the check explains. | principal, as an expectation and not a ruling |
| A step that is not ready at its turn is skipped. | A command that writes one of its possible results is ordinary: tests pass or fail. Skipping the step that waits for the other result is all the selection a flow needs. | agreed |
| `Loop` and `Parallel` are slick's two combinators, slick is where combinators are added, and one rule checks both. | A way of stepping is a component, so a flow document needs no field for it and a new combinator needs no new check rule. | agreed |
| `Integrate` is a combinator, and its default is the last. | Work done apart is brought together after a loop, a parallel or separate flows alike, so it belongs to none of them. It is used as a step is, so the check needs no new rule. | principal, 2026-12-31 |
| The result of an `Integrate` has a condition of its own by the author's choice, and slick does not insist. | Under the name it integrates, a later step would be handed the pieces and the result together. Revising a draft wants that, so it is not refused. | proposed |
| An integrator is shown only names it requires, and of a flow only what the flow provides. | It could otherwise depend on something the check never saw. | proposed |
| A loop runs its rounds: no `until`, and no early end when a round writes nothing. | A loop with `until` can end before a later step of its body has written, while the check still counts what that step provides, so a passing flow could hold a step that never runs. The earlier Lean model had that counterexample. | ruled, 2026-11-21 and 2026-11-22 |
| A flow used as a step runs on a board of its own. | The flow can be read and checked alone, and its inner names cannot collide with the outer flow's. | proposed; the Lean model's rule |
| A flow used as a step hands back only frames its own steps added. | A flow that requires and provides one name would otherwise hand its caller a second copy of the frame the caller gave it. | agreed, 2026-12-05; the Lean model's rule |
| A step that uses a flow gives its config no field besides `@type`. | A flow is configured where it is written, in its own steps: what it needs from outside, it requires. Nothing reads such a field, and a refusal added later breaks the flows written in between. | agreed, 2026-12-05 |
| No rule picks which frame a command reads. A flow of its own narrows what a command is handed. | Such a rule is an addition and can come later, and the boundary already does it (3.6). | agreed, 2026-11-28 |
| A pass promises the wiring and not the behaviour. | What a component does is known from runs. The check answers what can be known before one. | principal |

**Construct.**

| Decision | Why | Standing |
|---|---|---|
| The board only grows. A frame is a name, the step that added it and a value. | A name that is available stays available, so the check settles a flow exactly, in one pass over its steps. | principal |
| The Construct is a composite: constructs inside a construct, read flat by the rules. | Whoever integrates has to tell one candidate, round or flow from another, and a flat list had lost it. | principal, 2026-11-02 and 2026-12-31 |
| A run's result holds the inner board of each flow used as a step, marked as not part of the outer one. | Nothing is lost to a person who looks, and no step can depend on it. | proposed |
| A step can end by choosing among what it was handed. | A person who picks a candidate writes nothing new, and the value picked cannot be altered on the way. | proposed |
| A condition's frame carries what its step's command wrote. | A general step states only the conditions it waits for and is handed the data that came with them. A stated property is a more helpful interface than a data representation (Dijkstra, EWD249): the component behind a condition can be replaced and no waiting step is edited. | ruled |
| A run's result is its board and which of the flow's outcomes were established. | Intent is kept apart from what was observed, so the catalog can learn which flows worked, and in which situations. | agreed |
| A completed step's frames go on the board in one order: its data as the command gave it, then each condition's frames in the order the step lists its conditions. slick writes the step's name on each. | The order of the board is part of what a reader relies on, so two implementations have to agree on it. A host cannot name the wrong writer. | agreed, 2026-12-05 |
| A `Parallel`'s frames reach the board when every branch has ended. | A frame's place follows where its step is written, so a branch's frames cannot be placed while a branch written before it is still running. | agreed, 2026-12-05; the Lean model's rule |

### Left out of this revision

"The draft messages" are the protos drafted on 2026-11-23, and "the 10-24 flows" are the flows
of the compose lab of 2026-10-24.

| Left out | Was in | Why it is out |
|---|---|---|
| `remedy` on a problem | the draft messages | A second sentence beside `message`. Nothing writes or reads it. |
| `component` and `command` on a `Step` | the draft messages | The config's type already picks the command, and the registry is filled under it. |
| `requires` and `provides` on a `Step` | the draft messages | Each frame handed carries its name, and slick already refuses an answer outside what the command provides. |
| `Start`, `Answer`, `Completed` and `Status` messages | the draft messages | They are the arguments and returns of calls in slick's library. A wire form for a host in another process would bring them back. |
| a reason on `fail` | the draft messages | The host produced the failure and decides what follows. slick never reads the reason. |
| what became of each step, attempt counts and a digest of the flow, on a run's result | the draft messages | The agreed result is the board and the outcomes. The rest is the host's record. A catalog that learns from runs may want the digest. |
| a stored form of a run under way | the last revision | Not defined here. Its two claims were never proved. |
| the verdict's coverage, and the circuit as an output | the last revision | The check's answer is its problems. The resolved flow is internal. |
| `spec.skill` | the last revision | Open (Unresolved questions). |
| `spec.summary` | the last revision | It is `spec.description`. |
| `reads`; optional inputs | the last revision | Ruled out: requires and provides, and nothing else. |
| `until` on a loop; an early end | the last revision | Ruled out: a loop runs its rounds. |
| `slick.v1.Reference`, a frame that points at a file | the last revision | Not ruled out, and open (Unresolved questions). |
| the command-line verbs | the last revision | Not part of the core API. |
| a step for each item | the 10-24 flows | Proposed out (Unresolved questions). |

### What this revision changes

- **Added.** Commands in a manifest. Conditions, and a flow's index of them. A value on a
  condition's frame. On 2026-11-28, two refusals: a step that states something outside the
  index as achieved (`not-a-condition`), and a run given less or more than its flow requires.
- **Renamed.** A member is a step. `summary` is `description`. A loop's `max` is `rounds`.
- **Removed.** Everything in the table above marked "the last revision".
- **Made precise on 2026-11-28.** When `complete`, `retry` and `skip` are refused. That
  `result` reads the board at any point and no call stops a run. How a step's id is written.
  What 3.6 claims as proved. On 2026-11-29: what an agent's manifest says, and that the agent
  step's config in the listings is a placeholder.
- **Made precise on 2026-12-05,** after a review of this RFC against its goals. What `retry` does, and that `complete` and `fail` answer
  only a step that is handed out. Which due step `next` hands out, and how a host knows a run
  is finished. Where a type URL's prefix is dropped. What a flow used as a step hands back. The
  order of a completed step's frames, and when a `Parallel`'s frames reach the board. That the
  check refuses a step that provides nothing, in 3.2 as in 3.3. What two theorems of 3.6 claim.
  One refusal is new: a field in the config of a step that uses a flow (`bad-config`).
- **Reworded on 2026-12-05.** The shared model describes each thing before it gives its name,
  and a flow is described in the principal's words. What was said twice was cut where one place carries
  it: sentences, and section 2's table of a step's fields. No rule changed.
- **Added on 2026-12-31.** The composite Construct, which the principal asked for on 2026-11-02 and the
  revisions since had flat. The combinator `Integrate`, with `Last` and `All`. The call `choose`.
- **Made precise on 2026-12-14.** What 3.6 claims as proved, after two additions to the Lean
  model: a step at any depth is ready when reached, and the index rule is in the whole check.
  Two questions were added to "Unresolved questions". No rule changed.

### Alternatives not taken

- **Derived order.** slick could order the steps from what they require and provide. Not taken:
  the listed order is what a reader sees and what the check explains, and matrix's derived order
  needs one provider for each kind.
- **Loops found in the wiring** (a cycle among the steps). Not taken: it needs three more
  rules. A step in a cycle requires what a later step provides, so the first round needs an
  exception. A step must run again only when something new has arrived. And each type can have
  only one writer.
- **A branching step, or a component that declares alternatives.** Not taken: skipping the step
  that is not ready already selects.
- **A join field on `Parallel`**, naming what merges the branches. Not taken: the step listed
  after the `Parallel` is its join.
- **A `Sequence` combinator.** Not taken: steps in order are the sequence.
- **An entry point or a protocol field in a manifest.** Not taken: an adapter component reaches
  whatever is not in the host's process.
- **A `stop` call.** Not taken: a host stops by making no further call.

### If this is not done

A reordered flow fails at run time, a general command cannot be wired by anything a check can
read, and a model composing from a catalog has nothing to check its flow against.

## Prior art

- **ACES, and ports and adapters.** slick grew out of ACES (Motivation). ACES is built on
  hexagonal architecture (Cockburn): a
  core behind ports, and an adapter for each protocol or runtime. A manifest describes the core, and an adapter is a
  component.
- **KRM and Istio.** Resources people write in a common envelope, with each `spec` defined by
  a protobuf message, translated into what a data plane runs. Every slick document takes that
  envelope, and what is written is kept apart from what a host runs in the same way.
- **Envoy and xDS.** A typed config picks an extension by its type, and the filter chain is
  configuration. slick's registry and the shape of a step were copied from here.
- **matrix (gnx).** Components wired by what they require and provide, with the board as the
  only medium. matrix 0.8.0 derives the order, allows one provider per kind and refuses
  cycles. This RFC departs from it on all three.
- **arena.** A system the principal built before slick, which computed the plan of a legacy migration.
  Everything in it was a condition, either context or an outcome to achieve. Conditions here
  are taken from it.
- **Planning with conditions that only accumulate.** With positive preconditions and effects,
  whether a plan exists is decidable in polynomial time (Bylander, 1994). The board only grows
  for the same reason: finding a flow is search, and checking one is cheap and exact.
- **Design by contract and behavioural subtyping.** A replacement may require less and provide
  more, never the reverse (Meyer; Liskov and Wing). A step applies the first half: the command
  behind it may require less than the step states, never more.
- **Dijkstra, EWD249.** A stated property is a more helpful interface than a data
  representation. What a condition's frame carries rests on it.
- **API design practice.** When in doubt, leave it out: a thing can be added later and never
  taken away (Bloch). It sorted what this revision leaves out.
- **ADK (Google).** `SequentialAgent`, `ParallelAgent` and `LoopAgent` step sub-agents over
  shared state (adk.dev, "Custom template workflows"). They are the same three ways of
  stepping. Here two are combinators, and the first is a flow's own order.
- **Hoare logic.** Preconditions and results (Hoare, "An Axiomatic Basis for Computer
  Programming", 1969). The check's rule for a step has that shape: what it requires must be
  available before it, and what it can write is available after.
- **Pull, complete, retry, skip.** The stepping logic's calls are primitives that iterators,
  promises, streams and workflow engines share, each under its own names.
- **Cited from memory.** Sequence, selection and iteration as the whole of control flow (Böhm
  and Jacopini; Dijkstra): selection here is the skip. Transition semantics, with progress and
  preservation tying a check to a run (Plotkin; Wright and Felleisen): the Lean model gives a
  run as such moves. Linda's shared tuple space, which is a board (Gelernter and Carriero).
  Blackboard systems, where every specialist reads the whole board and a controller picks the
  next one at run time (Hearsay-II): slick keeps the board as the only medium, fixes the order
  in the flow and hands a step only what it declares. Module interconnection languages, which
  say apart from the code what each module requires and provides (DeRemer and Kron). Named
  conditions as plain text whose meaning is convention: Kubernetes status conditions and
  systemd targets.

## Unresolved questions

The kernel is slick's library: the registry, the check and the stepping logic.
Where an answer is needed to build it, the one this RFC works with is given, so nothing here
blocks it.

**Proposed here and not yet ruled.**

- **Once for each item.** Three of the six real flows ran a step for each item when they were
  first written, in the compose lab of 2026-10-24. Today a command works over everything it is
  handed, and the check cannot tell the two apart. Working answer: leave it to the component. A
  construct for it is an addition and can come later.
- **How many frames a condition gets, and what a given one carries.** Working answer: one frame
  of the condition for each thing its command wrote, one frame with no value when the command
  wrote nothing, and a frame a flow is given carries what the giver put on it. This one cannot
  wait, because it says what something already written means. The Lean model holds no values,
  so none of it is checked there.
- **Whether a frame should name its step's id.** Today it names the step. Working answer: leave
  it. The Construct keeps the rounds of a loop apart, and a step that has to tell them apart
  integrates.
- **A flow as an integrator.** `with` takes a command's config. A flow there would need to be
  handed constructs, and a flow starts from frames. Working answer: refused, as
  `unknown-component`. Allowing it is an addition.
- **A type URL listed in the index.** The index rule keeps a step from saying it provides
  data. An author who lists a type URL in the index as a condition can still claim it
  ("Drawbacks"). Working answer: none yet. If the check is to refuse such an index, the refusal
  goes in before flows are written, by the rule of "Why declare so little".
- **Written order, and the circuit.** Steps run in the order written, which "Decisions" records
  as an expectation and not a ruling. The checked flow is still a graph of steps joined by
  what they require and provide, with each `Loop` a cycle in it, and "Left out of this
  revision" leaves out handing that graph to a host. Working answer: the order is written, and
  the graph is not an output. Giving it out is an addition and can come later.
- **Every decision marked proposed in "Decisions"**, and every call and message of §1.

**Open before this revision.**

- **`spec.skill`.** How a model learns which fields a config takes while it writes a flow.
  Whether a skill is a field, a kind or both is open. Today a command's description names the
  fields, and the host's check, with the registry, is where a wrong config is caught.
- **`slick.v1.Reference`.** Whether slick owns a type for a frame that points at a file. No
  message here defines it, and none of the six reference flows of the experiment needed a type
  slick owns.
- **The agent step.** slick names `Agent` as a kind and ships no component for it, so a flow
  with an agent is tied to its host's agent step. Planned as its own RFC after the kernel:
  slick ships the agent step as it ships the two combinators, owning its config and the
  response it writes, with each runtime's typed config nested inside. That RFC also settles
  whether a use can name a typed output, as matrix's agent step does. Under this RFC a step
  cannot say it provides data, so an agent's typed output goes through a capability that
  converts its response.
- **Kinds.** What an `Agent` is, next to a `Capability`, is in "A
  component and its manifest"; no rule of slick's
  treats the two differently.
- **Authority.** Nothing here says what a step may reach. `provides` is not a permission.
- **Names that are not slick's.** Every `recon.v1`, `matrix.v1` and `guild.v1` name is for
  that component to decide.
- **The signed ledger.** The last revision listed where it departs from `DECISIONS.md`. That
  table has not been redone for this one.

## Future possibilities

- More combinators: `Map`, a run for each item with a construct for each, a fallback to a second step when the first fails.
- A loop that ends early at the end of a round, once a named condition holds. A search over
  20,000 random flows found no flow it breaks, and it needs a proof before it goes in.
- A combinator added by someone other than slick. The check's rule is already general.
- Gating a step on the content of a frame, not only its presence.
- A condition that can stop holding, so that a loop can branch round by round.
- A stored form of a run, so that a host can stop and carry on later.
- Deriving a manifest from annotations on the component's protobuf file, so the declaration
  sits beside the types it names.
- Finding a flow for a situation by search over the catalog, and learning from runs which flows
  worked where.
