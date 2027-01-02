# Extensible: a stranger can add, and nobody is surprised

Contents: the idea · why now · what it means in different settings · what it makes possible · one component followed through
four changes · weaker and stronger code · when the plainer design wins

The exact form of the claim, its conditions and its tests are in `aces-claims.md`. How to build an extension point is
`extensions.md`. Where nobody is named, the reasoning is ours.

## The idea

A component is extensible when someone who was not there can add to it from its text alone, without changing it, and when
everyone already using it finds it behaving as before. Adding is the easy half. Most of the work goes
into the second.

## Why it matters more now

Each new session of Claude is a stranger. It has the text and none of the conversation that produced it, like an outside
team. A component that only its author can extend therefore stops being extensible the moment the session ends. And since
additions come quickly, the surprising kind do too: a second entry that takes the first one's place, a misspelt setting that is
ignored. The person hears nothing of either.

## What it means in different settings

| Setting | Who adds | What they need from the text |
|---|---|---|
| one team's library | the same team, later | often nothing more than a port; the point can wait |
| a product with plugins | other teams, strangers | how theirs is chosen, what it may assume, what happens when it fails |
| a tool a model extends | Claude, in a later session | a worked example, and a refusal that names the mistake |
| a catalog | many authors who never meet | one meaning for each type, and nobody replaced in silence |

## What it makes possible

Work that goes on without the core's author. Growth in one direction that never touches the rest. Built-ins and outside
additions treated alike, so that the outside door is tested every day. Each addition that is checked on its own, and
leaves the others as they were.

## One component, followed through four changes

Claude was asked six times for a watcher that reads feeds and mails a digest. Two other teams would bring
sources, and nobody would bring ways of sending. All six builds, with this skill and without, opened the sources and nothing
else, so here the skill made no difference. The builds are real; the changes below were walked on paper, against two designs that are easy to
fall into.

| The change | An `if` for each source | A registry that takes the last comer | A registry that refuses a duplicate |
|---|---|---|---|
| A team adds a source | They edit the core | They add a file | They add a file |
| Two teams both call theirs `calendar` | Someone notices the clash in the code | The first team's digests go quiet | It fails at the start and names both |
| A setting is misspelt | Depends on the branch | Ignored, if the config is open | Refused, naming the field, if the config is closed |
| Every source must now report a count | Every branch | Every source anyone has written | The same |

The last row costs the same everywhere. An extension point makes new *kinds* cheap and new *operations* dear (Wadler 1998), so
it belongs where the kinds are what keeps growing.

## Weaker and stronger code

### A registry that replaces in silence (slick)

```rust
// weaker
self.factories.insert(type_url.to_owned(), factory);

// stronger
if self.factories.contains_key(type_url) {
    return Err(RegistryError::Duplicate(type_url.to_owned()));
}
self.factories.insert(type_url.to_owned(), factory);
```

With the first, which extension runs depends on the order they were loaded, and the one that lost is not
told. If replacing a built-in is a real need, it gets its own name, `replace`, so that it is seen in the
code that does it. The weaker lines are from slick's own registry. The stronger are a sketch of the repair.

**Ask:** what happens to the first one when a second arrives with its name?

### A config that ignores what it does not know (sketch)

```python
# weaker
class RetryConfig(BaseModel):
    max_attempts: int = 3

# stronger
class RetryConfig(BaseModel):
    model_config = ConfigDict(extra="forbid")
    max_attempts: int = 3
```

Given `max_attemps: 10`, the weaker one tries three times and says nothing. The stronger one names the
field it did not know. The price is that readers must be updated before anyone writes a new field.

**Ask:** if this were misspelt, who would find out, and when?

### A new operation that everybody owes (sketch)

```python
# weaker: a required member, added to a port others implement
class Source(Protocol):
    def read(self, since: Cursor) -> list[Item]: ...
    def count(self) -> int: ...            # new; yesterday's sources no longer fit

# stronger: a protocol of its own, with what its absence means
@runtime_checkable
class SupportsCount(Protocol):
    """How many items are waiting. Without it: progress is shown with no total."""
    def count(self) -> int: ...
```

A new source costs only itself. A new operation on `Source` is owed by every source anyone has written. It can be
optional here because leaving it out changes nothing that another part computes. Where the absence would change a
result, as with a check that must run before any work, the member has to be required, and then it is a breaking
change and is announced as one.

**Ask:** who wrote an implementation last month, and what do they owe today?

slick also has `register_unique`, which refuses a duplicate by panicking. The plain `register` is the one that replaces.

## When the plainer design wins

### An extension point with nobody to extend it (sketch, after builds by Claude)

```python
# weaker
class Notifier(Protocol):
    def notify(self, digest: Digest) -> None: ...
NOTIFIERS: dict[type, Callable[..., Notifier]] = {SmtpConfig: SmtpNotifier}
notifier = NOTIFIERS[type(config.notifier)](config.notifier)   # in the root

# stronger
class Notifier(Protocol):
    def notify(self, digest: Digest) -> None: ...
notifier = SmtpNotifier(config.smtp)        # in the root
```

Two other teams were bringing sources and nobody was bringing ways of sending. The port is worth keeping in both, since how mail is sent
may change and a test needs a stand-in. The table, and the config that picks from it, are a promise
to authors who do not exist, and everyone who reads the root pays for it. It can be added the day one of them appears.

**Ask:** who, by name, is going to write the second one?
