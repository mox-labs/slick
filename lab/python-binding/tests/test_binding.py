"""What a Python user relies on: a component gets its config as the flow has it, and bad text is an ordinary error."""

import asyncio
import json

from hypothesis import given
from hypothesis import strategies as st
from slickit import Catalog, CheckFailed, Frame, TypedExtensionRegistry, check, drive, typed_struct

MANIFEST = {
    "apiVersion": "slick/v1alpha1",
    "kind": "Capability",
    "metadata": {"name": "mock.v1.Echo"},
    "spec": {"commands": [{"name": "echo", "config": "mock.v1.EchoConfig", "provides": ["mock.v1.Said"]}]},
}


def flow(config):
    return {
        "apiVersion": "slick/v1alpha1",
        "kind": "Flow",
        "metadata": {"name": "mock.v1.Flow"},
        "spec": {"provides": ["mock.v1.Said"], "steps": [{"config": {"name": "echo", "typedConfig": config}}]},
    }


# protobuf holds no lone surrogate, and a config without a proto keeps its numbers as doubles.
text = st.text(st.characters(codec="utf-8"), max_size=40)
number = st.integers(-(2**53), 2**53) | st.floats(allow_nan=False, allow_infinity=False)
any_json = st.recursive(
    st.none() | st.booleans() | number | text,
    lambda inner: st.lists(inner, max_size=4) | st.dictionaries(text, inner, max_size=4),
)
configs = st.dictionaries(text.filter(lambda name: name != "@type"), any_json, max_size=4)
# Near misses reach further than noise: a good document with one field replaced by anything.
documents = st.sampled_from([MANIFEST, flow({"@type": "mock.v1.EchoConfig"})])
near_miss = st.builds(
    lambda good, key, value: json.dumps({**good, key: value}),
    documents,
    st.sampled_from(["apiVersion", "kind", "metadata", "spec", "extra"]),
    any_json,
)


@given(configs)
def test_a_component_is_built_from_the_config_as_written(config):
    built = []
    typed = TypedExtensionRegistry()
    typed.register(
        "mock.v1.EchoConfig",
        lambda given: built.append(given) or (lambda frames, construct: [Frame(name="mock.v1.Said", value=typed_struct("mock.v1.Said", {}))]),
    )
    carried = {"@type": "type.googleapis.com/xds.type.v3.TypedStruct", "typeUrl": "mock.v1.EchoConfig", "value": config}
    result = asyncio.run(drive(check(Catalog(json.dumps(MANIFEST)), json.dumps(flow(carried))), typed))
    assert built == [config]
    assert list(result.established) == ["mock.v1.Said"]


@given(near_miss | st.text(max_size=40) | any_json.map(json.dumps))
def test_bad_text_is_a_failed_check(document):
    for read in (Catalog, lambda text: check(Catalog(json.dumps(MANIFEST)), text)):
        try:
            read(document)
        except (CheckFailed, ValueError):
            pass
