# slickit

**Semantic, LLM-Interpretable Component Kit.** A component says, once, what it needs and what it gives. A
flow is a composition of components set up for one specific case, usually written by a model. slick checks
the flow before anything runs, and then says which step of a run is due. Your program builds the components
and runs them: slick runs nothing. That program is called the **host**.

> **Alpha (0.4.0-alpha.1, `slick/v1alpha1`), not released.** Any of it may change. 0.3 manifests do not
> parse, and there is no migration. Most of the channel is a proposal the alpha is there to try.

One Rust kernel, with the same names in Rust, Python and TypeScript.

## A flow

This step asks [recon](tests/manifests/recon.v1.Recon.json) for the open issues:

```json
{
  "config": {
    "name": "open-issues",
    "typedConfig": {"@type": "recon.v1.QueryConfig", "sql": "SELECT number, title FROM issues WHERE state = 'open'"}
  },
  "description": "Select the open issues.",
  "provides": ["open-issues-selected"]
}
```

The type of the config picks the component and what it is asked to do. `open-issues-selected` is a
**condition**: a name that belongs to this flow, which a later step can wait for. recon knows nothing of it.
Data is named by its type (`recon.v1.QueryRows`), and what a command reads and writes is in the component's
manifest, so a flow does not repeat it.

Steps run in the order written. Three configs are slick's own:

| Config | What it does |
|---|---|
| `slick.v1alpha1.Parallel` | its branches are due at once, and none sees what another made |
| `slick.v1alpha1.Loop` | its steps run the given number of rounds, each seeing what the earlier ones made |
| `slick.v1alpha1.Integrate` | a step that brings together what rounds, branches or flows made, and is handed it kept apart |

A flow that names a config type can be a step of another flow.

## Use

```python
import asyncio, json, pathlib
from slickit import Catalog, CheckFailed, Frame, TypedExtensionRegistry, check, drive, typed_struct

manifests = pathlib.Path("tests/manifests")
catalog = Catalog((manifests / "recon.v1.Recon.json").read_text(), (manifests / "matrix.v1.model-step.json").read_text())
flow = json.loads(pathlib.Path("examples/issue-digest/flow.json").read_text())

try:
    checked = check(catalog, json.dumps(flow))
except CheckFailed as failed:                     # every problem at once, each with what would put it right
    raise SystemExit("\n".join(p.message for p in failed.problems))

def stand_in(provides):                           # a stand-in: it writes an empty value of the type it gives
    return lambda config: lambda frames, construct: [Frame(name=provides, value=typed_struct(provides, {}))]

typed = TypedExtensionRegistry()                  # what builds a component from each type of config
typed.register("recon.v1.SurveyConfig", stand_in("recon.v1.SurveyDocument"))
typed.register("recon.v1.QueryConfig", stand_in("recon.v1.QueryRows"))
typed.register("matrix.v1.ModelStepConfig", stand_in("matrix.v1.model-call"))

result = asyncio.run(drive(checked, typed))
print(list(result.established), list(result.not_established))
```

[`examples/issue-digest`](examples/issue-digest) runs the same flow on the real recon and the real matrix,
with matrix's mock in place of a model.

`drive` is a loop over seven calls, which a host can make itself: `start`, `next`, `complete`, `choose`,
`retry`, `skip` and `result`. `drive_channel` does the same for flows live on a **channel**: things are
posted there, and when everything a flow requires is there and belongs together it is work for that flow.

The same check from the command line, for manifests and flows in JSON or YAML:

```bash
cargo install --locked --path . --features cli
slick check examples/issue-digest/flow.json --catalog tests/manifests
slick --skill        # how to write a manifest and a flow, for whoever or whatever writes them
```

The answer is JSON. [`plugin/`](plugin) is a Claude Code plugin that gives Claude the same checks as tools, with skills
for designing components and composing flows.

## What a host has to do

- **Check first.** A run starts only from a checked flow.
- **Answer every step by its id and its attempt**, with `complete`, `choose`, `retry` or `skip`. An answer
  from an attempt that was given up on is refused, so a slow worker cannot overwrite a retry.
- **Give up with a reason**: `failed`, `unanswered` or `stopped`, and a message. slick goes on past the steps
  that needed what is missing, and the result says what was not established and why.
- **Set the time limits.** slick has no clock. `drive` waits for a component as long as it takes.
- **Read a refusal by its code.** A refused call changes nothing.
- **Do not count on a run surviving the process.** A run lives in memory and there is no call that stores it.

## Layout

| | |
|---|---|
| `api/proto/slick/v1alpha1` | the documents and messages. The types in all three languages are generated from them |
| `src/` | the kernel (`Catalog`, `check`, `Run`, `Channel`) and the Rust host's part |
| `crusts/python`, `crusts/wasm` | the Python and TypeScript bindings, each with its host's part |
| `tests/` | the kernel's tests, the manifests they use, and 45 cases with the formal model's answers, played in all three languages |
| `handbook/` | the documentation: what slick is, each piece with a figure that runs it, and why it is this way |
| `plugin/` | the Claude Code plugin |
| `rfcs/` | the design: documents and calls (0002), composition (0003), coordination (0004) |
| `formal/` | the semantics in Lean. `RESULTS.md` says what is proved, and what is not |
| `lab/` | an experiment that looks for an input the Python binding gets wrong |

Commands for building and testing are in
[CONTRIBUTING.md](CONTRIBUTING.md).

## License

Apache-2.0.
