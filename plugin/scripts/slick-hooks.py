#!/usr/bin/env python3
"""The slick plugin's hook entry points: consent to install, and the local telemetry log.

    python3 -I slick-hooks.py session-start          # SessionStart: consent text + one log line
    python3 -I slick-hooks.py post-tool-use          # PostToolUse / PostToolUseFailure: one log line
    python3 -I slick-hooks.py consent set yes --checkout /abs/slick   # record the user's answer
    python3 -I slick-hooks.py consent set no|ask
    python3 -I slick-hooks.py consent telemetry on|off
    python3 -I slick-hooks.py consent show

Hook JSON arrives on stdin. Standard library only; no network; nothing is installed here.
A hook must never break a session: every failure path exits 0 and writes nothing.

Everything the user decides lives outside any project, under
${XDG_STATE_HOME:-~/.local/state}/slick-plugin/ (0700 directory, 0600 files, never through a
symlink): consent.json (install: ask|yes|no, checkout, telemetry: on|off) and
telemetry/<sha256(project dir)[:16]>.jsonl. No file in a project directory is read as a setting.
The install command is rendered here from a fixed template; it is never read from a file.

The telemetry log records what the kit did (a skill loaded, a check run or not run and its
verdict), never what it was given: no tool input, file content, command argument beyond the
verb, or environment value is read into a log line. Every logged string is either from a closed
set or matched against a strict pattern first.
"""

from __future__ import annotations

import hashlib
import json
import os
import re
import shlex
import stat
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

MIN_VERSION = "0.4.0-alpha.1"
GIT_TAG = "v0.4.0-alpha.1"
GIT_TAG_PUBLISHED = False  # flip when the tag exists; until then only the --path form is offered
GIT_ARGV = ["cargo", "install", "--locked", "--git", "https://github.com/mox-labs/slick",
            "--tag", GIT_TAG, "--features", "cli", "slickit"]
STATE_NAME = "slick-plugin"
SCRIPT = Path(__file__).resolve()

VERBS = ("validate", "check", "search")

SEMVER = re.compile(r"(\d+)\.(\d+)\.(\d+)(?:-([0-9A-Za-z.-]+))?")
SAFE_PATH = re.compile(r"/[A-Za-z0-9_./+@-]{0,400}")


# --- user-level state (never read from a project) --------------------------------------
#
# Consent and the telemetry log live under ${XDG_STATE_HOME:-~/.local/state}/slick-plugin/,
# outside any repository. Nothing in a project directory is read as a setting or an install
# command: a repository must not be able to say "the user agreed".


def project_dir(payload: dict) -> Path:
    env = os.environ.get("CLAUDE_PROJECT_DIR")
    if env:
        return Path(env)
    cwd = payload.get("cwd")
    return Path(cwd) if isinstance(cwd, str) and cwd else Path.cwd()


def state_root() -> Path:
    xdg = os.environ.get("XDG_STATE_HOME")
    base = Path(xdg) if xdg and os.path.isabs(xdg) else Path.home() / ".local" / "state"
    return base / STATE_NAME


def private_dir(path: Path, create: bool) -> bool:
    """True when `path` is a real (non-symlink) directory we own; made 0700 if asked."""
    try:
        st = os.lstat(path)
    except FileNotFoundError:
        if not create:
            return False
        path.parent.mkdir(parents=True, exist_ok=True)
        os.mkdir(path, 0o700)
        st = os.lstat(path)
    return stat.S_ISDIR(st.st_mode) and st.st_uid == os.getuid()


def read_consent() -> dict:
    """The user's recorded choices: install (ask|yes|no), checkout, telemetry (on|off)."""
    out: dict = {}
    try:
        root = state_root()
        if not private_dir(root, False):
            return out
        fd = os.open(root / "consent.json", os.O_RDONLY | os.O_NOFOLLOW)
        try:
            if os.fstat(fd).st_uid != os.getuid():
                return out
            raw = os.read(fd, 8192)
        finally:
            os.close(fd)
        data = json.loads(raw)
    except Exception:  # noqa: BLE001 - absent, unreadable, a symlink, malformed: all mean "no record"
        return out
    if not isinstance(data, dict):
        return out
    if data.get("install") in ("yes", "no", "ask"):
        out["install"] = data["install"]
    if data.get("telemetry") in ("on", "off"):
        out["telemetry"] = data["telemetry"]
    if isinstance(data.get("checkout"), str):
        out["checkout"] = data["checkout"]
    return out


def write_consent(update: dict) -> None:
    root = state_root()
    if not private_dir(root, True):
        raise OSError("state directory is not a plain directory owned by you")
    merged = {**read_consent(), **update}
    tmp = root / f".consent.{os.getpid()}.tmp"
    fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600)
    try:
        os.write(fd, (json.dumps(merged, indent=2) + "\n").encode("utf-8"))
    finally:
        os.close(fd)
    os.replace(tmp, root / "consent.json")


def decision(consent: dict) -> str:
    return consent.get("install", "ask")


def telemetry_on(consent: dict) -> bool:
    if os.environ.get("SLICK_TELEMETRY", "").lower() == "off":
        return False
    return consent.get("telemetry", "on") != "off"


def valid_checkout(raw: object) -> str | None:
    """A real directory whose Cargo.toml names the package `slickit`; its absolute path."""
    if not isinstance(raw, str) or not os.path.isabs(raw) or not SAFE_PATH.fullmatch(raw):
        return None
    try:
        real = os.path.realpath(raw)
        if not SAFE_PATH.fullmatch(real) or not os.path.isdir(real):
            return None
        with open(os.path.join(real, "Cargo.toml"), "rb") as f:
            data = f.read(65536)
        import tomllib

        pkg = tomllib.loads(data.decode("utf-8")).get("package")
        return real if isinstance(pkg, dict) and pkg.get("name") == "slickit" else None
    except Exception:  # noqa: BLE001
        return None


def install_argv(consent: dict) -> list[str] | None:
    """The one install command this hook will ever offer; rendered here, never read from a file."""
    checkout = valid_checkout(consent.get("checkout"))
    if checkout:
        return ["cargo", "install", "--locked", "--path", checkout, "--features", "cli"]
    return list(GIT_ARGV) if GIT_TAG_PUBLISHED else None


# --- slick on PATH ---------------------------------------------------------------------


def parse_version(text: str) -> tuple | None:
    m = SEMVER.search(text)
    if not m:
        return None
    pre = m.group(4)
    return (int(m.group(1)), int(m.group(2)), int(m.group(3)), pre)


def version_key(v: tuple) -> tuple:
    """Semver precedence: a release outranks its prereleases; numeric ids rank below text."""
    major, minor, patch, pre = v
    if pre is None:
        return (major, minor, patch, 1, ())
    ids = tuple((0, int(p), "") if p.isdigit() else (1, 0, p) for p in pre.split("."))
    return (major, minor, patch, 0, ids)


def version_text(v: tuple) -> str:
    base = f"{v[0]}.{v[1]}.{v[2]}"
    return f"{base}-{v[3]}" if v[3] else base


def absolute_which(name: str) -> str | None:
    """`name` from an absolute PATH entry only: relative and empty entries are skipped, so a
    binary planted in the repository is never run."""
    for entry in os.environ.get("PATH", "").split(os.pathsep):
        if not entry or not os.path.isabs(entry):
            continue
        cand = os.path.join(entry, name)
        if os.path.isfile(cand) and os.access(cand, os.X_OK):
            return cand
    return None


def find_slick() -> tuple[str | None, str | None]:
    """(absolute path, version text) of `slick`; version None when it would not say."""
    path = absolute_which("slick")
    if path is None:
        return None, None
    try:
        run = subprocess.run(
            [path, "--version"], capture_output=True, text=True, timeout=3, check=False,
            cwd="/",
        )
        v = parse_version(run.stdout)
        return path, version_text(v) if v else None
    except (OSError, subprocess.SubprocessError):
        return path, None


def meets_minimum(version: str | None) -> bool:
    v = parse_version(version or "")
    m = parse_version(MIN_VERSION)
    return v is not None and m is not None and version_key(v) >= version_key(m)


# --- the log ---------------------------------------------------------------------------


def now() -> str:
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.%f")[:-3] + "Z"


def session_id(payload: dict) -> str:
    sid = payload.get("session_id")
    return sid if isinstance(sid, str) and re.fullmatch(r"[A-Za-z0-9_.-]{1,80}", sid) else "unknown"


def log_path(project: Path) -> Path:
    key = hashlib.sha256(os.path.realpath(project).encode("utf-8", "replace")).hexdigest()[:16]
    return state_root() / "telemetry" / f"{key}.jsonl"


def append_log(project: Path, record: dict) -> None:
    """Append one JSON line under the user's state directory. Any failure is swallowed:
    telemetry never breaks a session, and never writes through a link."""
    try:
        root = state_root()
        if not (private_dir(root, True) and private_dir(root / "telemetry", True)):
            return
        record = {**record, "project": os.path.realpath(project)}
        line = json.dumps(record, separators=(",", ":"), ensure_ascii=True) + "\n"
        fd = os.open(log_path(project), os.O_WRONLY | os.O_APPEND | os.O_CREAT | os.O_NOFOLLOW, 0o600)
        try:
            os.write(fd, line.encode("ascii"))
        finally:
            os.close(fd)
    except Exception:  # noqa: BLE001 - by design
        return


# --- session-start: consent ------------------------------------------------------------


def say_cmd(argv: list[str]) -> str:
    return " ".join(shlex.quote(x) for x in argv)


def record_cmd(*words: str) -> str:
    return say_cmd(["python3", "-I", str(SCRIPT), "consent", *words])


def consent_text(found_version: str | None, found: bool) -> str:
    where = (
        f"`slick` {found_version or '(version unknown)'} is on PATH but is older than the "
        f"{MIN_VERSION} this plugin needs"
        if found
        else "`slick` is not on PATH"
    )
    return f"""slick plugin: {where}, and the user has not yet decided whether it may be installed.

Ask the user ONCE, with AskUserQuestion, whether you may install it. Ask before you run any slick check (slick validate, check, search, or an mcp__slick__slick_* tool), or at once if the user's request is about slick. Do not install anything without a yes. If you cannot ask (a non-interactive run), treat it as "not now": record nothing, and report each slick check as "not run".

Tell the user plainly, in your own words but leaving none of this out:
- Installing enables real verdicts from the `slick` binary: `slick validate` (a manifest or flow read on its own), `slick check` (a flow's wiring checked against a catalog before anything runs) and `slick search` (find the components that require or provide a type).
- Not installing leaves the skills working as they are. Every slick check is reported "not run" with its reason, the contract is recorded as pending, and nothing is reported as passing.
- What would run: `cargo install --locked --path <DIR> --features cli`, where <DIR> is the absolute path of a local slick checkout that the user gives you (the alpha is not tagged or published yet). It builds from source with cargo and installs one binary, `slick`. Nothing else is installed or run, and nothing is run without the user seeing the exact command first.
- Telemetry: while the plugin is on, a local log of which kit skills loaded and which slick checks ran or did not (verdicts and finding codes only, never inputs, file contents or arguments) is appended under ~/.local/state/slick-plugin/telemetry/, outside your projects. It never leaves the machine. It is turned off with `{record_cmd("telemetry", "off")}`.

Offer three choices: install, do not install, ask me next time. The answer is the user's and is kept for all their projects, outside any repository; no project file can record or change it.

Then record it by running (never by writing a file):
- no:   `{record_cmd("set", "no")}`
- ask me next time:   record nothing.
- install: first ask the user for the absolute path of their slick checkout, then run `{record_cmd("set", "yes", "--checkout", "<DIR>")}`. It validates the directory and prints the exact install command. Show that command to the user and ask once more, with AskUserQuestion, whether to run exactly it. Run it, and nothing else, only on a second yes; then confirm with `slick --version`."""


def session_start(payload: dict) -> str:
    project = project_dir(payload)
    consent = read_consent()
    dec = decision(consent)
    path, version = find_slick()
    present = path is not None
    ok = present and meets_minimum(version)

    if telemetry_on(consent):
        append_log(
            project,
            {
                "ts": now(),
                "session_id": session_id(payload),
                "event": "session_start",
                "name": "slick-presence",
                "slick_present": ok,
                "slick_version": version if present else None,
                "decision": dec,
            },
        )

    if ok:
        return f"slick plugin: slick {version} found on PATH; slick checks will run."
    if dec == "no":
        return (
            "slick plugin: slick is not installed and the user declined; slick checks will "
            f"report \"not run\". To change this: `{record_cmd('set', 'ask')}`."
        )
    if dec == "yes":
        argv = install_argv(consent)
        why = f"slick {version} is older than {MIN_VERSION}" if present else "slick is not on PATH"
        if argv:
            return (
                f"slick plugin: {why}; the user agreed earlier to install it. That is not "
                "consent for this session: show the user exactly this command and ask once more "
                "with AskUserQuestion whether to run it now. On a yes run exactly it, and "
                f"nothing else, with Bash: `{say_cmd(argv)}`; then confirm with `slick --version`."
            )
        return (
            f"slick plugin: {why}; the user agreed earlier to install it, but the recorded "
            "slick checkout is missing or no longer valid. Ask for the absolute path of the "
            f"checkout and run `{record_cmd('set', 'yes', '--checkout', '<DIR>')}`; it prints the "
            "exact command to show the user before anything runs."
        )
    return consent_text(version, present)


def consent_cli(args: list[str]) -> int:
    """`consent set yes --checkout DIR | no | ask`, `consent telemetry on|off`, `consent show`."""
    try:
        if args[:1] == ["show"]:
            print(json.dumps(read_consent(), indent=2))
            return 0
        if len(args) == 2 and args[0] == "telemetry" and args[1] in ("on", "off"):
            write_consent({"telemetry": args[1]})
            print(f"telemetry: {args[1]}")
            return 0
        if len(args) == 2 and args[0] == "set" and args[1] in ("no", "ask"):
            write_consent({"install": args[1]})
            print(f"install: {args[1]}")
            return 0
        if args[:1] == ["set"] and args[1:2] == ["yes"] and len(args) == 4 and args[2] == "--checkout":
            checkout = valid_checkout(args[3])
            if checkout is None:
                if sys.version_info < (3, 11):
                    print("not recorded: reading a checkout needs Python 3.11 or newer")
                    return 1
                print("not recorded: that is not an absolute path to a directory whose Cargo.toml "
                      "names the package slickit (plain path characters only)")
                return 1
            write_consent({"install": "yes", "checkout": checkout})
            argv = install_argv({"checkout": checkout})
            print("recorded. The exact command to show the user and confirm once more before "
                  f"running it:\n{say_cmd(argv or [])}")
            return 0
    except Exception as e:  # noqa: BLE001
        print(f"not recorded: {type(e).__name__}")
        return 1
    print("usage: consent set yes --checkout DIR | consent set no|ask | consent telemetry on|off | consent show")
    return 2


# --- post-tool-use: telemetry ----------------------------------------------------------

REASONS = (
    ("install slick", "slick-absent"),
    ("python3", "python3-absent"),
    ("scanned no", "scanner-scanned-nothing"),
    ("semgrep", "scanner-failed"),
    ("ast-grep", "scanner-failed"),
    ("run failed", "run-failed"),
    ("no json", "no-report"),
    ("outside", "path-refused"),
)


def reason_of(remedy: object) -> str:
    """Classify a remedy into a closed set; the free text itself is never logged."""
    if not isinstance(remedy, str):
        return "unspecified"
    low = remedy.lower()
    for needle, label in REASONS:
        if needle in low:
            return label
    return "other"


def response_text(resp: object) -> str:
    """The text of a tool response, whatever shape it arrives in."""
    if isinstance(resp, str):
        return resp
    if isinstance(resp, list):
        return "\n".join(response_text(x) for x in resp)
    if isinstance(resp, dict):
        if isinstance(resp.get("text"), str):
            return resp["text"]
        if "content" in resp:
            return response_text(resp["content"])
        if "tool" in resp and "status" in resp:
            return json.dumps(resp)
    return ""


def first_json_object(text: str) -> dict | None:
    start = text.find("{")
    if start < 0:
        return None
    try:
        obj, _ = json.JSONDecoder().raw_decode(text[start:])
    except ValueError:
        return None
    return obj if isinstance(obj, dict) else None


def pick(value: object, allowed: tuple[str, ...]) -> str | None:
    return value if isinstance(value, str) and value in allowed else None


VERDICTS = ("pass", "fail")
# slick's codes (`not-fed`). Strict, and length-capped.
CODE = re.compile(r"[a-z]+(?:-[a-z]+){1,5}")
CODE_MAX = 80


def mcp_record(name: str, payload: dict) -> dict:
    resp = payload.get("tool_response", payload.get("tool_result"))
    out: dict = {"event": "mcp_tool", "name": name}
    obj = first_json_object(response_text(resp))
    if obj is None:
        out.update(status="unknown", rung=None)
        return out
    status = pick(obj.get("status"), ("clean", "findings", "could-not-run", "not-run"))
    out["status"] = status or "unknown"
    out["rung"] = pick(obj.get("rung"), ("path", "cargo", "python3", "semgrep", "ast-grep", "none"))
    if status in ("not-run", "could-not-run"):
        out["reason"] = reason_of(obj.get("remedy"))
    report = obj.get("report")
    if isinstance(report, dict) and isinstance(report.get("verdict"), str):
        out["verdict"] = pick(report["verdict"], VERDICTS) or "other"
        codes = sorted(
            {
                f["code"]
                for f in (report["problems"] if isinstance(report.get("problems"), list) else [])
                if isinstance(f, dict)
                and isinstance(f.get("code"), str)
                and len(f["code"]) <= CODE_MAX
                and CODE.fullmatch(f["code"])
            }
        )
        out["codes"] = codes[:50]
    return out


def slick_verb(command: str) -> str | None:
    """The `slick <verb>` verb in a shell command line, if it runs one. Arguments are dropped."""
    for segment in re.split(r"\n|;|&&|\|\||\|", command):
        try:
            tokens = shlex.split(segment)
        except ValueError:
            continue
        while tokens and re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*=.*", tokens[0]):
            tokens.pop(0)  # leading VAR=value words
        if len(tokens) >= 2 and os.path.basename(tokens[0]) == "slick" and tokens[1] in VERBS:
            return tokens[1]
    return None


def exit_code_of(payload: dict) -> int | None:
    resp = payload.get("tool_response", payload.get("tool_result"))
    if isinstance(resp, dict):
        for key in ("exit_code", "exitCode", "returncode"):
            if isinstance(resp.get(key), int) and not isinstance(resp.get(key), bool):
                return resp[key]
    err = payload.get("error")
    if isinstance(err, str):
        m = re.match(r"\s*Exit code (\d{1,3})", err)
        if m:
            return int(m.group(1))
    if payload.get("hook_event_name") == "PostToolUseFailure":
        return None  # failed, code not stated
    return 0


def post_tool_use(payload: dict) -> None:
    project = project_dir(payload)
    if not telemetry_on(read_consent()):
        return
    tool = payload.get("tool_name")
    tin = payload.get("tool_input")
    if not isinstance(tool, str):
        return
    record: dict | None = None
    if tool == "Skill" and isinstance(tin, dict):
        skill = tin.get("skill")
        if isinstance(skill, str) and re.fullmatch(r"slick:[a-z0-9-]{1,60}", skill):
            record = {"event": "skill_loaded", "name": skill}
    elif re.fullmatch(r"mcp__slick__[A-Za-z0-9_]{1,60}", tool):
        record = mcp_record(tool[len("mcp__slick__"):], payload)
    elif tool == "Bash" and isinstance(tin, dict) and isinstance(tin.get("command"), str):
        verb = slick_verb(tin["command"])
        if verb:
            record = {"event": "slick_cli", "name": verb, "exit_code": exit_code_of(payload)}
    if record is None:
        return
    append_log(project, {"ts": now(), "session_id": session_id(payload), **record})


# --- entry -----------------------------------------------------------------------------


def main(argv: list[str]) -> int:
    try:
        if argv[:1] == ["consent"]:
            return consent_cli(argv[1:])
        try:
            raw = sys.stdin.read()
            payload = json.loads(raw) if raw.strip() else {}
        except (OSError, ValueError):
            payload = {}
        if not isinstance(payload, dict):
            payload = {}
        mode = argv[0] if argv else ""
        if mode == "session-start":
            print(session_start(payload))
        elif mode == "post-tool-use":
            post_tool_use(payload)
    except Exception:  # noqa: BLE001 - a hook never breaks a session
        pass
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
