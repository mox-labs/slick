"""Runs the issue digest on two real components, recon and matrix, through their command lines.

    PATH=<where recon and matrix are>:$PATH python run.py            # from this folder
    ... python run.py --fail stale-issues                            # one query with SQL recon refuses

recon is real: it takes the snapshot and answers the SQL. The issues are made up. THE MODEL IS A MOCK:
matrix really runs its model step and records it, on its own `mock` runtime, which calls no model and
repeats a fixed reply. Neither component knows of slick. The adapter is the three functions below.
"""

import asyncio
import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from slickit import Catalog, Frame, TypedExtensionRegistry, check, config_of, drive, flat, typed_struct

HERE = Path(__file__).parent
MANIFESTS = HERE / "../../tests/manifests"


def call(where, *args):
    """A command's answer. Its own words are the error when it ends badly."""
    done = subprocess.run(args, cwd=where, capture_output=True, text=True)
    if done.returncode:
        raise RuntimeError(f"{args[0]} {args[1]} ended with {done.returncode}: {(done.stderr or done.stdout).strip()}")
    return json.loads(done.stdout)


def frame(type_url, fields):
    return Frame(name=type_url, value=typed_struct(type_url, fields))


def value(f):
    return config_of(f.value)[1]


def registry(where):
    """What builds the component for each type of config. `where` is the folder they work in."""

    def survey(config):
        def run(frames, _):
            return [frame("recon.v1.SurveyDocument", {"mission": config["mission"], "archive": call(where, "recon", "survey", config["mission"], "--json")["archive"]})]
        return run

    def query(config):
        def run(frames, _):
            [document] = frames
            snapshot = value(document)
            answer = call(where, "recon", "query", snapshot["mission"], config["sql"], "--archive", snapshot["archive"], "--json")
            return [frame("recon.v1.QueryRows", {"archive": answer["archive"], "rows": answer["rows"]})]
        return run

    def model_step(config):
        def run(frames, _):
            rows, settings = where / "rows.jsonl", where / "matrix.json"
            rows.write_text("".join(json.dumps(value(f)["rows"]) + "\n" for f in frames))
            settings.write_text(json.dumps({"matrix": {
                "model_runtimes": {"offline": {"type": "mock", "default": "[the mock runtime's fixed reply: no model was called]"}},
                "inputs": ["recon.v1.query-rows"],
                "components": [{"name": "call", "type": "matrix.v1.model-step", "config": {
                    "runtime": "offline", "inputs": {"rows": "recon.v1.query-rows"}, "prompt": config["prompt"] + "\n{rows}"}}]}}))
            report = call(where, "matrix", "run", "--only", str(settings), "--input", f"recon.v1.query-rows={rows}", "--json")
            return [frame("matrix.v1.model-call", json.loads((where / ".matrix/runs" / report["run_id"] / "matrix.v1.model-call.jsonl").read_text()))]
        return run

    typed = TypedExtensionRegistry()
    typed.register("recon.v1.SurveyConfig", survey)
    typed.register("recon.v1.QueryConfig", query)
    typed.register("matrix.v1.ModelStepConfig", model_step)
    return typed


def main(fail=None):
    flow = json.loads((HERE / "flow.json").read_text())
    for step in flow["spec"]["steps"]:
        if step["config"]["name"] == fail:
            step["config"]["typedConfig"]["sql"] = "SELECT nothing FROM nowhere"
    catalog = Catalog(*((MANIFESTS / f"{name}.json").read_text() for name in ("recon.v1.Recon", "matrix.v1.model-step")))
    checked = check(catalog, json.dumps(flow))
    with tempfile.TemporaryDirectory() as folder:
        where = Path(folder)
        (where / "data").mkdir()
        shutil.copy(HERE / "issues.jsonl", where / "data")
        call(where, "recon", "init", "issues", "-c", str(HERE / "mission.yaml"), "--json")
        result = asyncio.run(drive(checked, registry(where)))
    for f in flat(result.construct):
        print(f"{f.author:13} {f.name:24} {json.dumps(value(f))[:300]}")
    print("established:", list(result.established), " not established:", list(result.not_established))
    for s in result.skipped:
        print(f"{s.id} was given up on: {s.reason}, attempt {s.attempt}: {s.message[:300]}")
    return result


if __name__ == "__main__":
    main(sys.argv[2] if sys.argv[1:2] == ["--fail"] else None)
