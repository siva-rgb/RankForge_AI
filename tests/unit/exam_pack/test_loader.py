"""F1.1 tests: the Exam Pack schema (Round 1), its checks across fields (Round 2) and the loader
(Round 3). One test per requirement, named after its ID; the requirement tables are in
docs/BUILD_LOG.md (F1.1). Broken packs are made in tmp_path from the JEE fixture with ONE change
each, so a failing test points at exactly one rule.
"""

from __future__ import annotations

from collections.abc import Callable
from decimal import Decimal
from pathlib import Path
from typing import Any

import pydantic
import pytest
import yaml

from core.exam_pack import ExamPack, PackError, load_pack

FIXTURES = Path(__file__).parent / "fixtures"


def jee() -> dict[str, Any]:
    """A fresh, editable copy of the JEE fixture as plain data (dicts and lists)."""
    data: dict[str, Any] = yaml.safe_load((FIXTURES / "jee_main" / "pack.yaml").read_text("utf-8"))
    return data


def pattern(data: dict[str, Any]) -> dict[str, Any]:
    """The first stage's first pattern: data["stages"][0]["patterns"][0]."""
    pat: dict[str, Any] = data["stages"][0]["patterns"][0]
    return pat


def write(tmp_path: Path, data: dict[str, Any]) -> Path:
    """Save data as tmp_path/pack.yaml and return its path."""
    path = tmp_path / "pack.yaml"
    path.write_text(yaml.safe_dump(data, sort_keys=False, allow_unicode=True), encoding="utf-8")
    return path


def write_raw(tmp_path: Path, content: str | bytes) -> Path:
    """Save content exactly as given (for broken YAML and bad bytes) as tmp_path/pack.yaml."""
    path = tmp_path / "pack.yaml"
    if isinstance(content, bytes):
        path.write_bytes(content)
    else:
        path.write_text(content, encoding="utf-8")
    return path


def problems(path: Path) -> list[str]:
    """Load path, expect a PackError, and return its problems."""
    with pytest.raises(PackError) as caught:
        load_pack(path)
    return caught.value.problems


def problems_of(tmp_path: Path, change: Callable[[dict[str, Any]], object]) -> list[str]:
    """Apply change() to a copy of the JEE pack, load it, and return the problems."""
    data = jee()
    change(data)
    return problems(write(tmp_path, data))


# ---- the fixtures load -------------------------------------------------------------------------
@pytest.mark.parametrize("name", ["jee_main", "neet_ug", "rrb_ntpc"])
def test_every_fixture_loads(name: str) -> None:
    assert isinstance(load_pack(FIXTURES / name), ExamPack)


# ---- Round 1: the models (REQ-EP-101..109) -----------------------------------------------------
def test_req_ep_101_unknown_key_rejected(tmp_path: Path) -> None:
    got = problems_of(tmp_path, lambda d: d.update(conducting_bdy="NTA"))
    assert got == ["conducting_bdy: Extra inputs are not permitted"]


def test_req_ep_102_loaded_pack_is_read_only() -> None:
    pack = load_pack(FIXTURES / "jee_main")
    with pytest.raises(pydantic.ValidationError):
        pack.code = "NEET_UG"


def test_req_ep_103_marks_are_exact_decimals(tmp_path: Path) -> None:
    rrb = load_pack(FIXTURES / "rrb_ntpc")
    rule = rrb.stages[0].patterns[0].scoring["MCQ_SINGLE"]
    assert rule.wrong == Decimal("-0.333")
    assert rule.unattempted == Decimal("0.0") and isinstance(rule.unattempted, Decimal)
    got = problems_of(tmp_path, lambda d: pattern(d)["scoring"]["MCQ_SINGLE"].update(wrong=-0.3333))
    assert got == [
        "stages[0].patterns[0].scoring.MCQ_SINGLE.wrong: "
        "Decimal input should have no more than 3 decimal places"
    ]


@pytest.mark.parametrize(
    ("key", "value", "message"),
    [
        ("correct", 0, "Input should be greater than 0"),
        ("wrong", 1.0, "Input should be less than or equal to 0"),
        ("tolerance", -1, "Input should be greater than or equal to 0"),
    ],
)
def test_req_ep_104_mark_signs(tmp_path: Path, key: str, value: float, message: str) -> None:
    got = problems_of(
        tmp_path, lambda d: pattern(d)["scoring"]["NUMERICAL_VALUE"].update({key: value})
    )
    assert got == [f"stages[0].patterns[0].scoring.NUMERICAL_VALUE.{key}: {message}"]


@pytest.mark.parametrize(
    ("section", "message"),
    [
        ({"subject": "PHY"}, "give parts or count"),
        (
            {"subject": "PHY", "count": 25, "parts": [{"type": "MCQ_SINGLE", "count": 25}]},
            "give either parts or count, not both",
        ),
        ({"subject": "PHY", "parts": []}, "parts must not be empty"),
    ],
)
def test_req_ep_105_section_has_parts_or_count(
    tmp_path: Path, section: dict[str, Any], message: str
) -> None:
    got = problems_of(tmp_path, lambda d: pattern(d)["sections"].__setitem__(0, section))
    assert got == [f"stages[0].patterns[0].sections[0]: {message}"]


def test_req_ep_106_version_must_be_quoted(tmp_path: Path) -> None:
    got = problems_of(tmp_path, lambda d: pattern(d).update(version=2025))
    assert got == ["stages[0].patterns[0].version: Input should be a valid string"]


def test_req_ep_107_code_formats(tmp_path: Path) -> None:
    got = problems_of(tmp_path, lambda d: d.update(languages=["EN"], player_skin="NTA-CBT"))
    assert [p.split(":")[0] for p in got] == ["languages[0]", "player_skin"]


def test_req_ep_108_both_section_shapes_and_two_stages() -> None:
    neet = load_pack(FIXTURES / "neet_ug")
    assert [s.count for s in neet.stages[0].patterns[0].sections] == [45, 45, 45, 45]
    rrb = load_pack(FIXTURES / "rrb_ntpc")
    assert [st.code for st in rrb.stages] == ["CBT_1", "CBT_2"]
    assert rrb.subjects == {"GA", "MAT", "REA"}


def test_req_ep_109_difficulty_time_min_not_above_max(tmp_path: Path) -> None:
    got = problems_of(
        tmp_path,
        lambda d: d["quality_rubric"]["difficulty"]["easy"].update(target_solve_time_s=[90, 45]),
    )
    assert got == [
        "quality_rubric.difficulty.easy: target_solve_time_s: min 90 is greater than max 45"
    ]


# ---- Round 2: checks across fields (REQ-EP-201..211) -------------------------------------------
def test_req_ep_201_duplicates_in_lists(tmp_path: Path) -> None:
    def change(d: dict[str, Any]) -> None:
        d["languages"] = ["en", "en"]
        d["question_types"].append("MCQ_SINGLE")
        d["subject_family_refs"] = ["STEM_PCM", "STEM_PCM"]

    assert problems_of(tmp_path, change) == [
        "languages: en is listed twice",
        "question_types: MCQ_SINGLE is listed twice",
        "subject_family_refs: STEM_PCM is listed twice",
    ]


def test_req_ep_202_stage_code_used_twice(tmp_path: Path) -> None:
    got = problems_of(tmp_path, lambda d: d["stages"].append(d["stages"][0]))
    assert got == ["stages: stage code PAPER_1 is used twice"]


def test_req_ep_203_version_unique_per_stage_only(tmp_path: Path) -> None:
    load_pack(FIXTURES / "rrb_ntpc")  # CBT_1 and CBT_2 both have "2025": allowed
    got = problems_of(tmp_path, lambda d: d["stages"][0]["patterns"].append(pattern(d)))
    assert got == ["stages[0].patterns: version 2025 is listed twice"]


def test_req_ep_204_scoring_for_undeclared_type(tmp_path: Path) -> None:
    def change(d: dict[str, Any]) -> None:
        pattern(d)["scoring"]["MATRIX_MATCH"] = {"correct": 4.0, "wrong": -1.0}

    assert problems_of(tmp_path, change) == [
        "stages[0].patterns[0].scoring: MATRIX_MATCH is not in question_types"
    ]


def test_req_ep_205_part_with_undeclared_type(tmp_path: Path) -> None:
    def change(d: dict[str, Any]) -> None:
        pattern(d)["sections"][1]["parts"][0]["type"] = "MATRIX_MATCH"

    assert problems_of(tmp_path, change) == [
        "stages[0].patterns[0].sections[1]: MATRIX_MATCH is not in question_types",
        "stages[0].patterns[0].scoring: no marks for MATRIX_MATCH",
    ]


def test_req_ep_206_no_marks_reported_once_per_type(tmp_path: Path) -> None:
    got = problems_of(tmp_path, lambda d: pattern(d)["scoring"].pop("NUMERICAL_VALUE"))
    assert got == ["stages[0].patterns[0].scoring: no marks for NUMERICAL_VALUE"]  # 3 sections


def test_req_ep_207_one_entry_per_subject(tmp_path: Path) -> None:
    def change(d: dict[str, Any]) -> None:
        del d["grounding_policy"]["CHE"]
        d["remediation"]["BIO"] = "misconception_quiz"

    assert problems_of(tmp_path, change) == [
        "grounding_policy: no entry for subject CHE",
        "remediation: BIO is not a subject of any paper in this pack",
    ]


def test_req_ep_208_per_subject_freshness(tmp_path: Path) -> None:
    got = problems_of(tmp_path, lambda d: d.update(freshness={"PHY": "static"}))
    assert got == ["freshness: no entry for subject CHE", "freshness: no entry for subject MAT"]


def test_req_ep_209_profile_must_match_the_pack(tmp_path: Path) -> None:
    def change(d: dict[str, Any]) -> None:
        d["generation_profiles"][0]["match"] = {"subject": "BIO", "question_type": "MATRIX"}

    assert problems_of(tmp_path, change) == [
        "generation_profiles[0].match.subject: BIO is not a subject of this pack",
        "generation_profiles[0].match.question_type: MATRIX is not in question_types",
    ]


def test_req_ep_210_bilingual_needs_two_languages(tmp_path: Path) -> None:
    assert load_pack(FIXTURES / "neet_ug").display.bilingual  # [en, hi]: allowed
    got = problems_of(tmp_path, lambda d: d.update(display={"bilingual": True}))
    assert got == ["display.bilingual: needs at least 2 languages"]


def test_req_ep_211_all_problems_in_one_error(tmp_path: Path) -> None:
    def change(d: dict[str, Any]) -> None:
        d["languages"] = ["en", "en"]
        del d["remediation"]["MAT"]
        d["display"] = {"bilingual": True}

    assert problems_of(tmp_path, change) == [
        "languages: en is listed twice",
        "remediation: no entry for subject MAT",
        "display.bilingual: needs at least 2 languages",
    ]


# ---- Round 3: the loader (REQ-EP-301..309) -----------------------------------------------------
def test_req_ep_301_directory_or_file(tmp_path: Path) -> None:
    by_dir = load_pack(FIXTURES / "jee_main")
    by_file = load_pack(str(FIXTURES / "jee_main" / "pack.yaml"))
    assert by_dir == by_file and by_dir.code == "JEE_MAIN"


def test_req_ep_302_missing_file(tmp_path: Path) -> None:
    assert problems(tmp_path / "nothing.yaml") == ["file not found"]
    assert problems(tmp_path) == ["file not found"]  # a directory with no pack.yaml


def test_req_ep_303_invalid_yaml_names_the_line(tmp_path: Path) -> None:
    path = write_raw(tmp_path, "code: JEE_MAIN\nlanguages: [en\n")
    assert problems(path) == ["line 3: expected ',' or ']', but got '<stream end>'"]


def test_req_ep_304_duplicate_key(tmp_path: Path) -> None:
    path = write_raw(tmp_path, "code: JEE_MAIN\nname: x\ncode: NEET_UG\n")
    assert problems(path) == ["line 3: duplicate key 'code' (first on line 1)"]
    path = write_raw(tmp_path, "display: {bilingual: true, bilingual: false}\n")
    assert problems(path) == ["line 1: duplicate key 'bilingual' (first on line 1)"]


@pytest.mark.parametrize(("content", "kind"), [("", "NoneType"), ("- a\n- b\n", "list")])
def test_req_ep_305_top_level_must_be_mapping(tmp_path: Path, content: str, kind: str) -> None:
    path = write_raw(tmp_path, content)
    assert problems(path) == [f"must be a YAML mapping of key: value pairs, got {kind}"]


def test_req_ep_306_one_line_per_problem_with_file_and_field(tmp_path: Path) -> None:
    data = jee()
    pattern(data)["scoring"]["MCQ_SINGLE"]["wrong"] = 1.0
    data["pricing"]["price_inr"] = -5
    path = write(tmp_path, data)
    with pytest.raises(PackError) as caught:
        load_pack(path)
    shown = path.as_posix()
    assert str(caught.value).splitlines() == [
        f"{shown}: stages[0].patterns[0].scoring.MCQ_SINGLE.wrong: "
        "Input should be less than or equal to 0",
        f"{shown}: pricing.price_inr: Input should be greater than or equal to 0",
    ]


def test_req_ep_307_one_error_type_with_path_and_problems(tmp_path: Path) -> None:
    path = tmp_path / "nothing.yaml"
    with pytest.raises(PackError) as caught:
        load_pack(path)
    assert caught.value.path == path.as_posix()
    assert caught.value.problems == ["file not found"]
    assert isinstance(caught.value.__cause__, FileNotFoundError)


def test_req_ep_308_utf8_only(tmp_path: Path) -> None:
    assert problems(write_raw(tmp_path, b"\xff\xfe\x00")) == ["not UTF-8 text"]
    hindi = jee()
    hindi["name"] = "जेईई मेन"
    assert load_pack(write(tmp_path, hindi)).name == "जेईई मेन"


def test_req_ep_309_no_python_objects(tmp_path: Path) -> None:
    path = write_raw(tmp_path, "code: !!python/object/apply:os.system ['echo hacked']\n")
    got = problems(path)
    assert len(got) == 1 and "could not determine a constructor" in got[0]
