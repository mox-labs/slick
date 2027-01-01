"""What a Python user relies on: a manifest keeps its fields, and bad input is an ordinary error."""

import json

from hypothesis import given
from hypothesis import strategies as st
from slickit import Manifest

text = st.text(max_size=40)
urls = st.lists(text, max_size=5)
fields = st.fixed_dictionaries(
    {
        "type_url": text,
        "source": text,
        "requires": urls,
        "provides": urls,
        "relations": st.dictionaries(text, urls, max_size=4),
    }
)
any_json = st.recursive(
    st.none() | st.booleans() | st.integers() | st.floats() | text,
    lambda inner: st.lists(inner, max_size=4) | st.dictionaries(text, inner, max_size=4),
)
# Near misses reach further than noise: a good manifest with one field replaced by anything.
near_miss = st.builds(
    lambda good, key, value: json.dumps({**good, key: value}),
    fields,
    st.sampled_from(["type_url", "source", "requires", "provides", "relations", "extra"]),
    any_json,
)


@given(fields)
def test_a_manifest_survives_json(given_fields):
    read_back = Manifest.from_json(Manifest(**given_fields).to_json())
    assert {name: getattr(read_back, name) for name in given_fields} == given_fields


@given(near_miss | text | any_json.map(json.dumps))
def test_bad_text_is_a_value_error(document):
    try:
        manifest = Manifest.from_json(document)
    except ValueError:
        return
    assert Manifest.from_json(manifest.to_json()).type_url == manifest.type_url
