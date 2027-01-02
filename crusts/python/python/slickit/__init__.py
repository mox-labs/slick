"""slickit: the Semantic, LLM-Interpretable Component Kit.

A component declares the conditions it requires and provides. A flow composes components.
slick checks a flow before anything runs and says which step of a run is due; a host builds the
components and runs them. Flows can also be live on a channel, where they pick up what others put
there. This module is the kernel (`Catalog`, `check`, `Run`, `Channel`) and what a Python host needs
around it (`TypedExtensionRegistry`, `SemanticExtensionRegistry`, `drive`, `drive_channel`).

API `slick/v1alpha1`: it can still change.
"""

from __future__ import annotations

import asyncio
import functools
import inspect
import json
import logging
from collections.abc import Awaitable, Callable, Iterable
from importlib.resources import files
from typing import Any

from google.protobuf import any_pb2, descriptor_pb2, descriptor_pool, duration_pb2, message_factory, struct_pb2, timestamp_pb2  # noqa: F401  what the protos import
from google.protobuf.json_format import MessageToDict, MessageToJson, Parse, ParseDict

from . import _native

API = "slick/v1alpha1"


def bare(type_url: str) -> str:
    """A type URL without its prefix: two type URLs are the same when this is the same."""
    return type_url.rsplit("/", 1)[-1]


def _generated() -> None:
    """Adds what the protos define to protobuf's default pool, where a component's own messages
    are too, so a config or a value written as its own message is read when the host has it."""
    for file in descriptor_pb2.FileDescriptorSet.FromString(files(__name__).joinpath("protos.binpb").read_bytes()).file:
        if not file.name.startswith("google/"):
            descriptor_pool.Default().AddSerializedFile(file.SerializeToString())


def _message(name: str) -> Any:
    return message_factory.GetMessageClass(descriptor_pool.Default().FindMessageTypeByName(name))


# The messages, generated from the protos (`api/proto/slick/v1alpha1`), where each field is
# described. They are built by keyword: `Frame(name=..., value=...)`.
_generated()
Manifest = _message("slick.v1alpha1.Manifest")
SemanticExtensionConfig = _message("slick.v1alpha1.SemanticExtensionConfig")
Frame = _message("slick.v1alpha1.Frame")
Construct = _message("slick.v1alpha1.Construct")
Due = _message("slick.v1alpha1.Due")
RunResult = _message("slick.v1alpha1.RunResult")
Problem = _message("slick.v1alpha1.Problem")
Refusal = _message("slick.v1alpha1.Refusal")
Entry = _message("slick.v1alpha1.Entry")
Work = _message("slick.v1alpha1.Work")
Ending = _message("slick.v1alpha1.Ending")
Skipped = _message("slick.v1alpha1.Skipped")
TypedStruct = _message("xds.type.v3.TypedStruct")


class CheckFailed(Exception):
    """A manifest was not read, or a flow did not pass the check."""

    def __init__(self, problems: list[Problem]):
        super().__init__("; ".join(f"{p.code}: {p.message}" for p in problems))
        self.problems = problems


class Refused(Exception):
    """A call of a run was refused. A refused call changes nothing in the run."""

    def __init__(self, refusal: Refusal):
        super().__init__(f"{refusal.code}: {refusal.message}")
        self.refusal = refusal


STRUCT = "xds.type.v3.TypedStruct"


def _known(json: Any) -> Any:
    """protobuf reads an `Any` only when this process has its message, and only under a type URL with a
    prefix. slick asks for neither, so a config or a value of any other type is read as the `TypedStruct`
    that says the same."""
    if isinstance(json, list):
        return [_known(item) for item in json]
    if not isinstance(json, dict):
        return json
    if "@type" not in json:
        return {name: _known(field) for name, field in json.items()}
    type_url, fields = bare(json["@type"]), {name: field for name, field in json.items() if name != "@type"}
    if type_url.startswith("slick."):
        fields = _known(fields)
    elif type_url != STRUCT:
        try:
            descriptor_pool.Default().FindMessageTypeByName(type_url)
        except KeyError:
            type_url, fields = STRUCT, {"typeUrl": type_url, "value": fields}
    return {"@type": f"type.googleapis.com/{type_url}", **fields}


def _read(json: Any, message: Any) -> Any:
    return ParseDict(_known(json), message())


def typed_struct(type_url: str, value: dict[str, Any]) -> any_pb2.Any:
    """A config, or a frame's value, of a type that has no proto: xDS's `TypedStruct`. A frame's
    value that has one is an `Any` holding the message."""
    packed = any_pb2.Any()
    packed.Pack(ParseDict({"typeUrl": type_url, "value": value}, TypedStruct()))
    return packed


def _whole(value: Any) -> Any:
    """A `Struct` holds every number as a double. A whole one is given back as an `int`, so that a
    component's `limit: 3` is not `3.0`. An integer above 2**53 does not survive: write it as a string."""
    if isinstance(value, dict):
        return {k: _whole(v) for k, v in value.items()}
    if isinstance(value, list):
        return [_whole(v) for v in value]
    return int(value) if isinstance(value, float) and value.is_integer() else value


def config_of(typed: any_pb2.Any) -> tuple[str, dict[str, Any]]:
    """The type URL, without its prefix, and the fields of a typed config or a frame's value,
    written as its own message or through a `TypedStruct`. A message this process has is given as
    protobuf writes it in JSON, with the fields that have their default."""
    struct = TypedStruct()
    if typed.Unpack(struct):
        return bare(struct.type_url), _whole(MessageToDict(struct.value))
    fields = MessageToDict(typed, always_print_fields_with_no_presence=True)
    return bare(fields.pop("@type", "")), fields


def flat(construct: Construct) -> list[Frame]:
    """A construct read flat: every frame of it, in the order they were added."""
    return [f for p in construct.parts for f in (flat(p.construct) if p.HasField("construct") else p.frames)]


def _frames(frames: Iterable[Frame]) -> str:
    return json.dumps([MessageToDict(f) for f in frames])


def _checked(call, *args):
    try:
        return call(*args)
    except _native.Problems as e:
        raise CheckFailed([ParseDict(p, Problem()) for p in json.loads(e.args[0])]) from None
    except _native.Refusal as e:
        raise Refused(Parse(e.args[0], Refusal())) from None


class Catalog:
    """The manifests a flow is checked against."""

    def __init__(self, *manifests: str):
        self._native = _native.Catalog()
        for text in manifests:
            self.add(text)

    def add(self, manifest: str) -> None:
        """Adds one manifest, as JSON text. Raises `CheckFailed`."""
        _checked(self._native.add, manifest)


class Checked:
    """A flow that passed the check."""

    def __init__(self, native: _native.Checked):
        self._native = native

    @property
    def steps(self) -> list[SemanticExtensionConfig]:
        """Every step a host will be handed, at any depth."""
        return [_read(use, SemanticExtensionConfig) for use in json.loads(self._native.steps())]


def check(catalog: Catalog, flow: str) -> Checked:
    """Checks a flow, as JSON text, against a catalog. Raises `CheckFailed`."""
    return Checked(_checked(_native.check, catalog._native, flow))


class Run:
    """One run of a flow: the component protocol. Each call that changes something raises
    `Refused`."""

    def __init__(self, flow: Checked, given: list[Frame] = ()):
        """`start`: begins a run from the frames the flow is given."""
        self._native = _checked(_native.Run.start, flow._native, _frames(given))

    def next(self) -> Due | None:
        """Hands out a step that is due, the one written first, or None when no step is due."""
        text = self._native.next()
        return None if text is None else _read(json.loads(text), Due)

    def complete(self, due: Due, wrote: list[Frame]) -> None:
        """Ends the step with the data frames its command wrote. slick adds the frames of the
        conditions the step achieves."""
        _checked(self._native.complete, due.id, due.attempt, _frames(wrote))

    def choose(self, due: Due, places: list[int]) -> None:
        """Ends the step by choosing among `due.frames`, by their places. The conditions the step
        achieves carry the values chosen."""
        _checked(self._native.choose, due.id, due.attempt, places)

    def retry(self, due: Due) -> None:
        """Puts the step back as due. The attempt before it can no longer answer."""
        _checked(self._native.retry, due.id, due.attempt)

    def skip(self, due: Due, reason: str, message: str = "") -> None:
        """Gives the step up: it ends with nothing added. `reason` is `failed`, `unanswered` or
        `stopped`, and `message` what the host says about it. Both are kept in the result."""
        _checked(self._native.skip, due.id, due.attempt, reason, message)

    @property
    def is_done(self) -> bool:
        """Whether the run is over: every step has ended or been passed over."""
        return self._native.is_done()

    def result(self) -> RunResult:
        return _read(json.loads(self._native.result()), RunResult)


class Channel:
    """A channel with flows live on it. It keeps every entry put on it. What belongs together is work
    for a flow, once, and what the flow provides goes on the channel. The calls of a run take the work
    first. Each call that changes something raises `Refused`."""

    def __init__(self, flows: dict[str, Checked]):
        """Opens flows on a new channel, each under its name here. Raises `CheckFailed`."""
        self._native = _checked(_native.Channel.open, [(name, flow._native) for name, flow in flows.items()])

    def post(self, author: str, name: str, value: any_pb2.Any | None = None, about: Iterable[int] = ()) -> int:
        """Puts an entry on the channel for anyone who is not a flow here, and gives its place.
        `about` has the places of the entries it is about."""
        return _checked(self._native.post, author, name, None if value is None else json.dumps(MessageToDict(value)), list(about))

    @property
    def entries(self) -> list[Entry]:
        return [_read(e, Entry) for e in json.loads(self._native.entries())]

    @property
    def endings(self) -> list[Ending]:
        """How every step that ended did so, in order."""
        return [_read(e, Ending) for e in json.loads(self._native.endings())]

    @property
    def waiting(self) -> list[Work]:
        """The work that is waiting to be started, oldest first."""
        return [ParseDict(w, Work()) for w in json.loads(self._native.waiting())]

    @property
    def circular(self) -> list[str]:
        """The flows that feed each other in a circle, and those that get something from them: these may not stop by themselves."""
        return self._native.circular()

    @property
    def hints(self) -> list[Problem]:
        """Names a flow requires before the one they come from. Nothing is refused for it."""
        return [ParseDict(p, Problem()) for p in json.loads(self._native.hints())]

    @property
    def steps(self) -> list[SemanticExtensionConfig]:
        return [_read(use, SemanticExtensionConfig) for use in json.loads(self._native.steps())]

    def start(self, work: Work) -> None:
        _checked(self._native.start, MessageToJson(work))

    def next(self, work: Work) -> Due | None:
        text = _checked(self._native.next, MessageToJson(work))
        return None if text is None else _read(json.loads(text), Due)

    def complete(self, work: Work, due: Due, wrote: Iterable[Frame]) -> None:
        _checked(self._native.complete, MessageToJson(work), due.id, due.attempt, _frames(wrote))

    def choose(self, work: Work, due: Due, places: list[int]) -> None:
        _checked(self._native.choose, MessageToJson(work), due.id, due.attempt, places)

    def retry(self, work: Work, due: Due) -> None:
        _checked(self._native.retry, MessageToJson(work), due.id, due.attempt)

    def skip(self, work: Work, due: Due, reason: str, message: str = "") -> None:
        _checked(self._native.skip, MessageToJson(work), due.id, due.attempt, reason, message)


Component = Callable[[Iterable[Frame], "Construct | None"], "Iterable[Frame] | Awaitable[Iterable[Frame]] | None"]
"""What a host runs for a step, built from the step's config. It is always called with two
arguments: the frames the step requires, and their construct if the step integrates or None if it
does not. It returns the data frames its command wrote. One that integrates and hands back only
frames it was handed has chosen them, and nothing is made anew. Plain or async. PROPOSED, not settled:
slick's API does not define what a component is in a language."""


class TypedExtensionRegistry:
    """A config's type URL to what builds an extension from a typed extension config."""

    def __init__(self) -> None:
        self._builders: dict[str, Callable[[dict[str, Any]], Any]] = {}

    def register(self, type_url: str, build: Callable[[dict[str, Any]], Any]) -> None:
        self._builders[bare(type_url)] = build

    def create(self, typed_config: any_pb2.Any) -> Any:
        """Builds from a typed config, written as its own message or through a `TypedStruct`.
        Whatever the builder raises for a config it refuses is raised here."""
        type_url, fields = config_of(typed_config)
        if type_url not in self._builders:
            raise LookupError(f"nothing is registered for the config type {type_url}")
        return self._builders[type_url](fields)


class SemanticExtensionRegistry:
    """The components a host has: what each one is, in its manifest's words, and what builds it.
    It is Envoy's registry with a different lookup. A `TypedExtensionRegistry` is asked by a
    config's type URL, when a step is built. This one is asked by description, by whoever
    composes a flow, and composes the typed one: a config written for a component that was found
    is built through `typed`."""

    def __init__(self, catalog: Catalog | None = None, typed: TypedExtensionRegistry | None = None) -> None:
        self.catalog = catalog or Catalog()
        self.typed = typed or TypedExtensionRegistry()

    def find(self, description: str = "") -> list[Manifest]:
        """The manifests of the components whose descriptions, the component's and its
        commands', hold every word of `description`, in any case, in the order they were added.
        With no word, all of them.

        PROPOSED (12-20), not settled. Settled: the lookup is by description now and by semantic
        similarity later. Not settled: what is handed back, and how a description is matched."""
        return [_read(m, Manifest) for m in json.loads(self.catalog._native.find(description))]


def _key(step: SemanticExtensionConfig) -> str:
    return MessageToJson(step, sort_keys=True)  # the bytes of a map inside an `Any` have no fixed order


def _build(steps: list[SemanticExtensionConfig], typed: TypedExtensionRegistry) -> dict[str, Any]:
    return {_key(step): typed.create(step.config.typed_config) for step in steps}


def _chosen(due: Due, wrote: list[Frame]) -> list[int] | None:
    """The places of the frames a step that integrates handed back, when all it answered with are frames
    it was handed. Of two that say the same, the older."""
    if not due.HasField("construct") or not wrote:
        return None
    left, places = list(range(len(due.frames))), []
    for frame in wrote:
        at = next((p for p in left if due.frames[p] == frame), None)
        if at is None:
            return None
        left.remove(at)
        places.append(at)
    return places


async def _steps(built: dict[str, Any], retries: int, next, complete, choose, retry, skip) -> None:
    """Runs the steps of one run until none is due. Those that are due at once run together."""

    async def one(due: Due) -> None:
        component = built[_key(due.step)]
        try:
            wrote = component(due.frames, due.construct if due.HasField("construct") else None)
            if inspect.isawaitable(wrote):
                wrote = await wrote
            places = _chosen(due, wrote := list(wrote or ()))
            complete(due, wrote) if places is None else choose(due, places)
        except Exception as why:
            again = due.attempt <= retries
            logging.getLogger("slickit").warning("step %s failed on attempt %d; %s", due.id, due.attempt, "retrying" if again else "skipping", exc_info=True)
            retry(due) if again else skip(due, "failed", str(why) or repr(why))

    while all_due := list(iter(next, None)):
        await asyncio.gather(*(one(due) for due in all_due))


async def drive(flow: Checked, typed: TypedExtensionRegistry, given: Iterable[Frame] = (), *, retries: int = 0) -> RunResult:
    """Runs a checked flow to its result. Every step's component is built from its config before
    anything runs, so a config type nothing is registered for fails here. The steps that are due
    at once run together. A step whose component raises, or answers with what
    the step cannot take, is retried up to `retries` times and then skipped as `failed`, with the
    error's text; the error goes to the `slickit` logger."""
    built = _build(flow.steps, typed)
    run = Run(flow, list(given))
    await _steps(built, retries, run.next, run.complete, run.choose, run.retry, run.skip)
    return run.result()


async def drive_channel(channel: Channel, typed: TypedExtensionRegistry, *, most: int, retries: int = 0) -> int:
    """Does the work that is waiting on a channel until none is, and says how many runs that took.
    All the work that waits at once runs together. Flows that feed each other may never stop, so it
    starts no more than `most` runs. A step that fails is retried and then skipped, as in `drive`. A call that
    is cancelled leaves its runs where they are, and another call does not take them up."""
    built, runs = _build(channel.steps, typed), 0
    while runs < most and (waiting := channel.waiting[: most - runs]):
        runs += len(waiting)
        for work in waiting:
            channel.start(work)
        await asyncio.gather(*(
            _steps(built, retries, *(functools.partial(call, work) for call in (channel.next, channel.complete, channel.choose, channel.retry, channel.skip)))
            for work in waiting))
    return runs
