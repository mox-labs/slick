**Try:** Follow one digest all the way through. Then tap a piece you are unsure about.

::figure Whole

## Each in a line

| Piece | What it does | Remember |
|---|---|---|
| [[Component]] | Is handed frames, gives back data | It never writes on the Construct |
| [[Manifest]] | Says what a component is, needs and gives | One for each component |
| [[Config]] | Says what you want from it this time | Its type finds the component |
| [[Step]] | One use of a component, with a config | Its name is its own within the flow |
| [[Type]] | What a piece of data is | The component states it |
| [[Condition]] | What holds in this flow: something is there, or something has happened | The flow states it |
| [[Precondition]], [[outcome]] | What a step needs before it starts, what holds when it is done | `requires` and `provides` in a flow |
| [[Flow]] | Steps, and what they promise together | Can be used as a step |
| One after another | Runs in the written order | A failure stops only what needed it |
| [[Parallel]] | Branches side by side | A branch can't see its neighbours |
| [[Loop]] | The same steps, a fixed number of rounds | A round sees all earlier rounds |
| [[Integrate]] | Brings together what branches and rounds made | The integrator inside it is Last, All, or any component |
| [[Frame]] | One thing on the record: a name, who made it, the data | Added once, never changed |
| [[Construct]] | The record of a run | Keeps rounds and branches apart |
| [[Check]] | Finds wiring mistakes before a run | Compares names. Runs nothing |
| [[Host]] | The program that calls the components | Keeps the time. Decides whether to try again |
| [[Channel]] | Where flows and people leave things for each other | Only grows. A first version, inside one program |
| [[About]] | Which earlier entries an entry speaks of | Decides what belongs together |
| [[Circuit]] | A flow kept open on a channel | One run for each set that belongs together |
| [[Monitor]] | A component that says when something holds | What waits for it starts then |
| [[Timeout]] | The moment you stop waiting | It means no answer yet, and not that it failed |

## A few habits

- Start a flow from what has to be true at the end.
- Name a condition after what it claims and what it is about: `fixed-draft-tested`, not `done`.
- Wait for a type when any of them will do, and for a condition when it has to be this one.
- Where a *no* must count, use a part that fails, or one that leaves something out.
- Put steps that rely on each other within a round in a flow of their own.
- Give outside work a number, so that doing it twice does no harm.
