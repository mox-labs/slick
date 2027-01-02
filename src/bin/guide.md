# Writing a manifest and a flow for this version of slick

A component says once what it needs and what it gives, in its **manifest**. A **flow** composes
components for one specific case. `slick check` says whether a flow's wiring holds, before anything
runs. slick runs no component: a program called the host does.

Both are documents with `apiVersion: slick/v1alpha1`, `kind`, `metadata.name` and `spec`, in JSON or
YAML. An unknown or repeated field is refused, so a misspelt `requires` cannot pass as an absent one.
Say only what is there: a manifest for a component that does not exist makes the check pass on a fiction.

## A manifest

One for each component (`kind: Capability`, or `Agent`), with a command for each thing it can be asked
to do. Type names (`mock.v1.Draft`) name kinds of data. The manifest says nothing of any flow.

```json
{
  "apiVersion": "slick/v1alpha1",
  "kind": "Capability",
  "metadata": {"name": "mock.v1.Writer"},
  "spec": {
    "description": "Writes and revises a text.",
    "commands": [
      {
        "name": "write",
        "description": "Writes a draft for a ticket. The config has one field, `tone`.",
        "config": "mock.v1.WriteConfig",
        "requires": ["mock.v1.Ticket"],
        "provides": ["mock.v1.Draft"]
      },
      {
        "name": "publish",
        "description": "Publishes what it is handed. The config has one field, `channel`.",
        "config": "mock.v1.PublishConfig",
        "provides": ["mock.v1.Receipt"]
      }
    ]
  }
}
```

`config` is the type that picks this command, and no other command may use it. `requires` and
`provides` are the data it reads and writes.

## A flow

```json
{
  "apiVersion": "slick/v1alpha1",
  "kind": "Flow",
  "metadata": {"name": "mock.v1.AnswerTicket"},
  "spec": {
    "description": "Drafts an answer three times, keeps the last draft and publishes it.",
    "config": "mock.v1.AnswerTicketConfig",
    "requires": ["mock.v1.Ticket"],
    "provides": ["answer-published"],
    "conditions": [
      {"name": "draft-chosen", "description": "One draft has been chosen for publishing."},
      {"name": "answer-published", "description": "The customer can read the answer."}
    ],
    "steps": [
      {
        "config": {
          "name": "rounds",
          "typedConfig": {
            "@type": "slick.v1alpha1.Loop",
            "rounds": 3,
            "steps": [
              {
                "config": {"name": "draft", "typedConfig": {"@type": "mock.v1.WriteConfig", "tone": "plain"}},
                "description": "Draft an answer, seeing the drafts before it."
              }
            ]
          }
        }
      },
      {
        "config": {"name": "choose", "typedConfig": {"@type": "slick.v1alpha1.Integrate"}},
        "description": "Keep the last draft.",
        "requires": ["mock.v1.Draft"],
        "provides": ["draft-chosen"]
      },
      {
        "config": {"name": "publish", "typedConfig": {"@type": "mock.v1.PublishConfig", "channel": "help"}},
        "description": "Publish the chosen draft.",
        "requires": ["draft-chosen"],
        "provides": ["answer-published"]
      }
    ]
  }
}
```

- **Steps run in the order written.** A step's name is unique in the flow, at any depth, and has no `/`
  or `#`. The `@type` of its `typedConfig` picks the command; the other fields configure this use.
- **A step does not repeat** the data its command requires and provides. It adds the conditions it waits
  for and the ones it achieves. It is handed every item under each name it waits for.
- **A condition** is a name that belongs to this flow: something true of the situation, such as
  `draft-chosen`. It has no `.` or `/`, which tells it from a type of data. One that a step achieves has an
  entry in `conditions`.
- **The flow's own `requires`** is what it starts from, and `provides` what it is meant to end with.

## Combining steps

| `@type` | Fields | What it does |
|---|---|---|
| `slick.v1alpha1.Parallel` | `branches`, each with `steps` | The branches start from the same things, and none sees what another made. |
| `slick.v1alpha1.Loop` | `rounds`, `steps` | The steps run that many rounds, with no early end. Each round sees what the earlier ones made. |
| `slick.v1alpha1.Integrate` | `with`, a config | Brings together what rounds, branches or flows made, kept apart. `with` is any command's config, or `slick.v1alpha1.Last` (the default) or `slick.v1alpha1.All`, which slick does itself and which take exactly one name in `requires`. |

A `Parallel`, a `Loop` and a flow used as a step state no `requires` or `provides`: theirs come from what
is inside. An `Integrate` states them as any step does.

**A flow as a step.** Give the flow a `config`, put it in the catalog folder, and write a step whose
`@type` is that config, with no other field. A flow cannot contain itself.

## Check, fix, check again

```
slick validate FILE                  one document on its own; a flow's steps are not looked at
slick check FLOW --catalog DIR       the flow, against every manifest in DIR
slick search --catalog DIR --kind mock.v1.Draft --role provides
```

The answer is JSON: `verdict` (`pass` or `fail`) and `problems`. Each problem has a `code`, the `step` it is
about, the `names` it is about, the `file`, and a `message` that says what would put it right. Exit 0 is a
pass, 1 is problems, 2 means nothing was judged.

A pass says the wiring holds: each step is preceded by what it requires. It does not say that a
component will succeed, or that what it writes is right, and it does not look inside a component's config.
