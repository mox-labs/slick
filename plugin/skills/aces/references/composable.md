# Composable: a part can be taken out

Contents: the idea · why now · what it means in different settings · what it makes possible · one component followed through
four changes · weaker and stronger code · when the plainer design wins · what it does not promise

The exact form of the claim, its conditions and its tests are in `aces-claims.md`. Where nobody is named, the reasoning is ours.

## The idea

A part is composable when it can be replaced, removed or used alone, because nothing connects it to the rest but what its port
says. The test is an act and not a look at the diagram: take the part out, put a stand-in there, and see what else has to change.

## Why it matters more now

Claude and the person each hold only part of a system in view. If a part's port tells the truth, that is enough: the part can be
worked on with the rest left closed. If something else passes between the parts, an error type, a shared file format, an order
of calls nobody wrote down, then the view is wrong and neither of them can tell. Claude fills such a gap with a likely
guess. So what crosses a boundary unsaid costs more than it used to, since more is now built by someone who will not
notice it is missing.

## What it means in different settings

| Setting | The part taken out | What gives it away |
|---|---|---|
| a library | the store, the clock, the network | the rules cannot be tested without them |
| a system of plugins | one plugin | another imported it directly |
| a flow slick checks | one member, for another with the same needs and results | something the first one did and never declared |
| a team | whoever wrote it | the part cannot be changed without asking them |

## What it makes possible

Tests with nothing real attached. Two people, or two agents, working on two parts at once. A part reused somewhere its author
never thought of. And a check before anything runs: when each part states what it requires and provides,
a program can settle whether they fit.

## One component, followed through four changes

Claude was asked several times for a small job log on SQLite that would later move to Postgres. Without this skill, none of three builds
could run its rules without SQLite, and all three let SQLite's own errors out of the store. With it, all six could run the rules
alone, and five of six kept the errors in. The builds are real; the changes below were walked on paper.

| The change | SQLite's error is caught in the command line | The store turns it into the log's own error |
|---|---|---|
| Move to Postgres | The store, and every `except` that names SQLite. One that is missed shows itself only when the database fails | One new adapter, which must pass the store's tests |
| Test the rules | A database in every test | A stand-in in memory |
| Use the log from a scheduled job | The job must know about SQLite too | The job knows the log's two errors |
| Retry when the store is busy | Decided wherever somebody caught it | Decided once, in the core, on an error with a name |

Both stores were behind a tidy class. Looking at the method names would not have told them apart, which is why the
errors are worth reading first.

## Weaker and stronger code

### An error that gets through (builds by Claude)

```python
# weaker: in the command line
    except (SettingsError, sqlite3.Error) as error:
        print(error, file=sys.stderr)

# stronger: in the storage adapter, and nowhere else
        except sqlite3.Error as error:
            raise StoreError(f"{self._path}: {error}") from error
```

Every method of the weaker store may be behind a tidy port, and the command line still works only with
SQLite. Errors are part of the conversation. So are limits, order and what is true after a failure.

**Ask:** if the technology were replaced, which `except` lines would change?

### A domain that chooses for itself (sketch)

```python
# weaker
class JobBook:
    def __init__(self, settings: Settings):
        self._store = SqliteStore(settings.database)
        self._clock = datetime.now

# stronger
class JobBook:
    def __init__(self, store: RunStore, clock: Callable[[], datetime]):
        self._store, self._clock = store, clock
```

The weaker one cannot be run without a database or tested at a chosen time. In the stronger one the root
builds the store and hands it in, and a test hands in another.

**Ask:** can the rules run with nothing real attached?

### An optional member nobody declared (ix, which asks a runtime for its warnings)

```python
# weaker
warnings = getattr(runtime, "warnings", ())

# stronger
@runtime_checkable
class SupportsWarnings(Protocol):
    """... Without it: none."""
    @property
    def warnings(self) -> tuple[Problem, ...]: ...

if isinstance(runtime, SupportsWarnings): ...
```

An author reading the port cannot learn that the first member exists, and if they misspell it nothing
complains. The second is declared, can be found by a type checker, and says what its absence means.

**Ask:** would someone who has only the port know this is possible?

## When the plainer design wins

Two things that always change together are one part, and a port between them only adds a place to look. Cutting a small
component into many pieces makes each one clear and the whole hard to follow. A function that touches nothing outside needs
no port at all.

## What it does not promise

Parts that fit are not yet a system that works. A check of the wiring says that each part is given what it asked for. Whether the
whole does what was wanted has to be seen by running it (`aces-claims.md` §5). For flows that
nest, loop or retry, see the `composing-flows` skill.
