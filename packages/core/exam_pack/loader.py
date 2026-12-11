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
        first_line: dict[Hashable, int] = {}
        for key_node, _value_node in node.value:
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

    # ---- YOUR PART A: read the file (REQ-EP-302, 308) ------------------------------------------
    # text = p.read_text(encoding="utf-8"), but turn each failure into a PackError(shown, [...]):
    #   FileNotFoundError  -> "file not found"
    #   UnicodeDecodeError -> "not UTF-8 text"
    #   OSError (anything else, e.g. permission denied) -> f"cannot read: {e.strerror}"
    # Order matters: FileNotFoundError is a kind of OSError, so catch it first.
    # Use "raise PackError(...) from e" so the original error stays attached for debugging.
    # ---------------------------------------------------------------------------------------------
    try:
        text = p.read_text(encoding="utf-8")
    except FileNotFoundError as e:
        raise PackError(shown, ["file not found"]) from e
    except UnicodeDecodeError as e:
        raise PackError(shown, ["not UTF-8 text"]) from e
    except OSError as e:
        raise PackError(shown, [f"cannot read: {e.strerror}"]) from e

    # ---- YOUR PART B: parse the YAML (REQ-EP-303, 304, 305) ------------------------------------
    # data = yaml.load(text, Loader=_UniqueKeyLoader)       (never yaml.load without a Loader)
    #   - yaml.MarkedYAMLError e (bad syntax, and our duplicate key): it has e.problem (text) and
    #     e.problem_mark.line (0-based, may be None):
    #       -> f"line {line + 1}: {e.problem}"    (or just str(e.problem) when there is no mark)
    #   - then: if data is not a dict (an empty file gives None; a list gives list):
    #       -> f"must be a YAML mapping of key: value pairs, got {type(data).__name__}"
    # ---------------------------------------------------------------------------------------------
    try:
        data = yaml.load(text, Loader=_UniqueKeyLoader)  # noqa: S506 (a SafeLoader subclass)
        if not isinstance(data, dict):
            kind = type(data).__name__
            raise PackError(shown, [f"must be a YAML mapping of key: value pairs, got {kind}"])

    except yaml.MarkedYAMLError as e:
        mark = e.problem_mark
        problem = f"line {mark.line + 1}: {e.problem}" if mark else str(e.problem)
        raise PackError(shown, [problem]) from e

    # ---- YOUR PART C: check it against the schema (REQ-EP-306, 301) ----------------------------
    # return ExamPack.model_validate(data), but on ValidationError e build the problem list from
    # e.errors() (a list of dicts with "loc" and "msg"):
    #   - field = _field_path(err["loc"]);  msg = err["msg"].removeprefix("Value error, ")
    #   - field empty (the Round 2 checks run on the whole pack, so they have no location):
    #       their msg is the problems joined by "; " -> add each one: msg.split("; ")
    #   - otherwise add f"{field}: {msg}"
    # then raise PackError(shown, problems) from e
    # ---------------------------------------------------------------------------------------------
    try:
        return ExamPack.model_validate(data)

    except ValidationError as e:
        problems: list[str] = []
        for err in e.errors():
            field = _field_path(err["loc"])
            msg = err["msg"].removeprefix("Value error, ")
            if field:
                problems.append(f"{field}: {msg}")
            else:
                problems.extend(msg.split("; "))
        raise PackError(shown, problems) from e
