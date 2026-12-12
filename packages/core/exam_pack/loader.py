"""Exam Pack loader (F1.1, TDD §4.1): read a pack.yaml from disk into a checked ExamPack.

    from core.exam_pack import load_pack, PackError
    pack = load_pack("exam_packs/jee_main")          # a pack directory, or the pack.yaml itself

Every failure raises PackError. Its text is one line per problem, each naming the file and the
field (or YAML line) concerned, e.g.
    exam_packs/jee_main/pack.yaml: stages[0].patterns[0].scoring.MCQ_SINGLE.wrong: Input should ...
    exam_packs/jee_main/pack.yaml: line 41: duplicate key 'scoring' (first on line 30)
Requirements REQ-EP-301..309 (docs/BUILD_LOG.md, F1.1 round 3).
"""

from __future__ import annotations

from collections.abc import Hashable
from pathlib import Path
from typing import Any

import yaml
from pydantic import ValidationError
from yaml.nodes import MappingNode

from core.exam_pack.schema import ExamPack

PACK_FILE = "pack.yaml"
MERGE_TAG = "tag:yaml.org,2002:merge"
YAML_DIR = Path(yaml.__file__).resolve().parent


class PackError(Exception):
    """A pack that cannot be loaded (REQ-EP-307).
    .path: the file as shown in messages; .problems: one string per problem."""

    def __init__(self, path: str, problems: list[str]) -> None:
        self.path = path
        self.problems = problems
        super().__init__("\n".join(f"{path}: {p}" for p in problems))


# ---- written by Claude: YAML that refuses duplicate keys (REQ-EP-304, 309) ---------------------
class _UniqueKeyLoader(yaml.SafeLoader):
    """yaml.SafeLoader (plain data only, never Python objects), but a key repeated in one mapping
    is an error. Plain PyYAML silently keeps the LAST value, so a second 'scoring:' would quietly
    replace the first."""

    def construct_mapping(self, node: MappingNode, deep: bool = False) -> dict[Hashable, Any]:
        if not isinstance(node, MappingNode):  # e.g. "!!set [a]": PyYAML reports "expected a
            return super().construct_mapping(node, deep=deep)  # mapping node" (REQ-EP-310)
        first_line: dict[Hashable, int] = {}
        for key_node, _value_node in node.value:
            if key_node.tag == MERGE_TAG:  # "<<: *anchor" copies keys in (REQ-EP-312); an own
                continue  # key may override a copied one, so only own keys are compared
            key = self.construct_object(key_node, deep=deep)
            try:
                seen = key in first_line
            except TypeError:  # an unhashable key: SafeLoader reports it properly below
                continue
            if seen:
                raise yaml.constructor.ConstructorError(
                    None,
                    None,
                    f"duplicate key {key!r} (first on line {first_line[key] + 1})",
                    key_node.start_mark,
                )
            first_line[key] = key_node.start_mark.line
        return super().construct_mapping(node, deep=deep)


def _raised_by_yaml(error: BaseException) -> bool:
    """True when the error came from inside PyYAML building a value (a date, an !!int ...),
    not from our code: the last Python frame of its traceback is in the yaml package.
    Limit: if our own code ever passed a wrong argument INTO PyYAML, the error would be raised
    inside yaml too and be reported as a bad YAML value (it is still a PackError, with the
    original error kept as __cause__)."""
    tb = error.__traceback__
    if tb is None:
        return False
    while tb.tb_next is not None:
        tb = tb.tb_next
    return Path(tb.tb_frame.f_code.co_filename).resolve().is_relative_to(YAML_DIR)


def _field_path(loc: tuple[int | str, ...]) -> str:
    """Pydantic's error location as the YAML author reads it (REQ-EP-306):
    ('stages', 0, 'patterns', 0, 'scoring', 'MCQ_SINGLE', 'wrong')
        -> 'stages[0].patterns[0].scoring.MCQ_SINGLE.wrong'"""
    out = ""
    for part in loc:
        out += f"[{part}]" if isinstance(part, int) else (f".{part}" if out else str(part))
    return out


def load_pack(path: str | Path) -> ExamPack:
    """Load and check one Exam Pack. Raises PackError on any problem."""
    p = Path(path)
    if p.is_dir():
        p = p / PACK_FILE

    shown = p.as_posix()  # the path as written in every message, with / on Windows too
    if p.exists() and not p.is_file():  # a folder, or a device like CON that would wait forever
        raise PackError(shown, ["not a file"])

    try:
        text = p.read_text(encoding="utf-8")
    except FileNotFoundError as e:
        raise PackError(shown, ["file not found"]) from e
    except UnicodeDecodeError as e:
        raise PackError(shown, ["not UTF-8 text"]) from e
    except ValueError as e:
        raise PackError(shown, [f"cannot read: {e}"]) from e
    except OSError as e:
        raise PackError(shown, [f"cannot read: {e.strerror}"]) from e

    try:
        data = yaml.load(text, Loader=_UniqueKeyLoader)  # noqa: S506 (a SafeLoader subclass)
    except yaml.MarkedYAMLError as e:
        mark = e.problem_mark
        problem = f"line {mark.line + 1}: {e.problem}" if mark else str(e.problem)
        raise PackError(shown, [problem]) from e
    except yaml.reader.ReaderError as e:
        line = text.count("\n", 0, e.position) + 1
        raise PackError(shown, [f"line {line}: {str(e).splitlines()[0]}"]) from e
    except RecursionError as e:
        raise PackError(shown, ["nested too deeply"]) from e
    except Exception as e:  # PyYAML raises plain errors for some values: 2024-02-30, !!int ""
        if not _raised_by_yaml(e):  # a bug in our own code: let it show as one (REQ-EP-310)
            raise
        is_key = isinstance(e, KeyError) and e.args
        what = f"unknown value {e.args[0]!r}" if is_key else str(e)
        raise PackError(shown, [f"bad YAML value: {what}"]) from e
    if not isinstance(data, dict):
        kind = type(data).__name__
        raise PackError(shown, [f"must be a YAML mapping of key: value pairs, got {kind}"])

    try:
        return ExamPack.model_validate(data)

    except ValidationError as e:
        problems: list[str] = []
        for err in e.errors():
            field = _field_path(err["loc"])
            msg = err["msg"]
            ours = msg.startswith("Value error, ")  # raised by our validators, "; "-joined
            parts = msg.removeprefix("Value error, ").split("; ") if ours else [msg]
            problems.extend(f"{field}: {part}" if field else part for part in parts)
        raise PackError(shown, problems) from e
