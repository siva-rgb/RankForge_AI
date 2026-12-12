"""F1.1 tests: the Exam Pack schema (Round 1), its checks across fields (Round 2) and the loader
(Round 3). One test per requirement, named after its ID; the requirement tables are in
docs/BUILD_LOG.md (F1.1). Broken packs are made in tmp_path from the JEE fixture with ONE change
each, so a failing test points at exactly one rule.
"""

from __future__ import annotations

import copy
import pickle
import random
import sys
import threading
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


# ---- Round 5: fixes from the independent review (REQ-EP-110..112, 212, 310..313) ---------------
def test_req_ep_110_read_only_all_the_way_down() -> None:
    pack = load_pack(FIXTURES / "jee_main")
    with pytest.raises(AttributeError):
        pack.languages.append("hi")  # type: ignore[attr-defined]
    with pytest.raises(TypeError):
        pack.grounding_policy["PHY"] = "anything"  # type: ignore[index]
    with pytest.raises(TypeError):
        pack.stages[0].patterns[0].scoring["MCQ_SINGLE"] = None  # type: ignore[index]
    with pytest.raises(AttributeError):
        pack.stages[0].patterns[0].sections[0].parts.clear()  # type: ignore[union-attr]
    assert pack.model_dump()["grounding_policy"] == {
        "PHY": "syllabus_bounded",
        "CHE": "syllabus_bounded",
        "MAT": "syllabus_bounded",
    }


@pytest.mark.parametrize(
    ("change", "expected"),
    [
        (
            lambda d: pattern(d)["sections"][0]["parts"][0].update(count=True),
            "stages[0].patterns[0].sections[0].parts[0].count: Input should be a valid integer",
        ),
        (
            lambda d: pattern(d)["sections"][0]["parts"][0].update(count="20"),
            "stages[0].patterns[0].sections[0].parts[0].count: Input should be a valid integer",
        ),
        (
            lambda d: pattern(d).update(duration_min=180.0),
            "stages[0].patterns[0].duration_min: Input should be a valid integer",
        ),
        (
            lambda d: d.update(display={"bilingual": "no"}),
            "display.bilingual: Input should be a valid boolean",
        ),
        (
            lambda d: d.update(pyq_practice={"enabled": 1}),
            "pyq_practice.enabled: Input should be a valid boolean",
        ),
        (
            lambda d: pattern(d)["scoring"]["MCQ_SINGLE"].update(correct="4.0"),
            "stages[0].patterns[0].scoring.MCQ_SINGLE.correct: must be a number, e.g. 4.0",
        ),
        (
            lambda d: d["pricing"].update(price_inr="50"),
            "pricing.price_inr: must be a number, e.g. 4.0",
        ),
    ],
    ids=[
        "count-true",
        "count-text",
        "minutes-decimal",
        "bool-text",
        "bool-int",
        "marks-text",
        "price-text",
    ],
)
def test_req_ep_111_no_quiet_type_changes(
    tmp_path: Path, change: Callable[[dict[str, Any]], object], expected: str
) -> None:
    assert problems_of(tmp_path, change) == [expected]


def test_req_ep_112_values_within_limits(tmp_path: Path) -> None:
    got = problems_of(
        tmp_path, lambda d: pattern(d)["scoring"]["MCQ_SINGLE"].update(unattempted=5.0)
    )
    assert got == [
        "stages[0].patterns[0].scoring.MCQ_SINGLE: "
        "unattempted: must be at least wrong and less than correct"
    ]
    got = problems_of(
        tmp_path,
        lambda d: d["generation_profiles"][0]["answer_constraints"].update(range=[9999, 0]),
    )
    assert got == [
        "generation_profiles[0].answer_constraints: range: min 9999 is greater than max 0"
    ]
    got = problems_of(
        tmp_path,
        lambda d: d["quality_rubric"]["difficulty"]["easy"].update(initial_elo=-1300),
    )
    assert got == ["quality_rubric.difficulty.easy.initial_elo: Input should be greater than 0"]
    got = problems_of(tmp_path, lambda d: pattern(d).update(version="  "))
    assert got == ["stages[0].patterns[0].version: String should have at least 1 character"]
    # concepts/steps/traps are "a number or a range": Pydantic reports both readings, so check
    # only that each line names the field and that the real reason is among them.
    for value, reason in ((-1, "greater than or equal to 0"), ("9-2", "low end is above")):
        data = jee()
        data["quality_rubric"]["difficulty"]["easy"]["steps"] = value
        got = problems(write(tmp_path, data))
        assert all(p.startswith("quality_rubric.difficulty.easy.steps") for p in got)
        assert any(reason in p for p in got)


def test_req_ep_212_count_sections_need_marks_for_every_type(tmp_path: Path) -> None:
    neet: dict[str, Any] = yaml.safe_load((FIXTURES / "neet_ug" / "pack.yaml").read_text("utf-8"))
    neet["question_types"].append("MATCH_LIST")
    assert problems(write(tmp_path, neet)) == [
        "stages[0].patterns[0].scoring: no marks for MATCH_LIST"
    ]


def test_req_ep_310_any_yaml_error_is_a_pack_error(tmp_path: Path) -> None:
    path = write_raw(tmp_path, "code: JEE_MAIN\nname: JEE\x07\n")
    assert problems(path) == [
        "line 2: unacceptable character #x0007: special characters are not allowed"
    ]


def test_req_ep_311_deep_nesting_is_a_pack_error(tmp_path: Path) -> None:
    path = write_raw(tmp_path, "code: " + "[" * 1000 + "]" * 1000 + "\n")
    assert problems(path) == ["nested too deeply"]


def test_req_ep_312_yaml_merge_keys_work(tmp_path: Path) -> None:
    text = (FIXTURES / "jee_main" / "pack.yaml").read_text("utf-8")
    text = text.replace(
        "MCQ_SINGLE:      {correct: 4.0", "MCQ_SINGLE: &four {correct: 4.0", 1
    ).replace(
        "NUMERICAL_VALUE: {correct: 4.0, wrong: -1.0, unattempted: 0.0,",
        "NUMERICAL_VALUE: {<<: *four, wrong: -2.0,",  # an own key may override a merged one
        1,
    )
    rule = load_pack(write_raw(tmp_path, text)).stages[0].patterns[0].scoring["NUMERICAL_VALUE"]
    assert (rule.correct, rule.wrong, rule.answer_format) == (
        Decimal("4.0"),
        Decimal("-2.0"),
        "integer",
    )
    path = write_raw(tmp_path, "base: &b {x: 1}\nm: {<<: *b, y: 2, y: 3}\n")
    assert problems(path) == ["line 2: duplicate key 'y' (first on line 2)"]


def test_req_ep_313_unusable_path_is_a_pack_error() -> None:
    assert problems(Path("bad\x00name.yaml")) == ["cannot read: embedded null character"]


# ---- Round 6: fixes from review pass 2 (REQ-EP-110, 112 extended; 113, 212, 310, 314) ----------
ALL_FIXTURES = ["jee_main", "neet_ug", "rrb_ntpc"]


def test_req_ep_110_per_subject_freshness_map_is_read_only() -> None:
    rrb = load_pack(FIXTURES / "rrb_ntpc")
    assert not isinstance(rrb.freshness, str)
    with pytest.raises(TypeError):
        rrb.freshness["GA"] = "static"  # type: ignore[index]
    for refused in ("clear", "popitem"):
        with pytest.raises(TypeError):
            getattr(rrb.freshness, refused)()


@pytest.mark.parametrize("name", ALL_FIXTURES)
def test_req_ep_113_copy_pickle_and_json_keep_the_pack(name: str) -> None:
    pack = load_pack(FIXTURES / name)
    assert pickle.loads(pickle.dumps(pack)) == pack  # noqa: S301 (our own bytes)
    assert copy.deepcopy(pack) == pack
    assert pack.model_copy(deep=True) == pack
    assert ExamPack.model_validate_json(pack.model_dump_json()) == pack  # F1.3 stores JSON
    assert ExamPack.model_validate(pack.model_dump(mode="json")) == pack
    copied = copy.deepcopy(pack)
    with pytest.raises(TypeError):
        copied.grounding_policy["X"] = "y"  # type: ignore[index]  # copies stay read-only


def test_req_ep_113_json_keeps_marks_exact() -> None:
    rrb = load_pack(FIXTURES / "rrb_ntpc")
    pattern_json = rrb.stages[0].patterns[0].model_dump_json()
    assert '"wrong":-0.333' in pattern_json  # a JSON number, not the text "-0.333"
    back = type(rrb.stages[0].patterns[0]).model_validate_json(pattern_json)
    assert back.scoring["MCQ_SINGLE"].wrong == Decimal("-0.333")


def test_req_ep_112_unattempted_not_below_wrong(tmp_path: Path) -> None:
    got = problems_of(
        tmp_path, lambda d: pattern(d)["scoring"]["MCQ_SINGLE"].update(unattempted=-2.0)
    )
    assert got == [
        "stages[0].patterns[0].scoring.MCQ_SINGLE: "
        "unattempted: must be at least wrong and less than correct"
    ]
    data = jee()
    pattern(data)["scoring"]["MCQ_SINGLE"]["unattempted"] = -1.0  # equal to wrong: allowed
    assert load_pack(write(tmp_path, data)).code == "JEE_MAIN"


@pytest.mark.parametrize("key", ["name", "conducting_body"])
def test_req_ep_112_no_blank_names(tmp_path: Path, key: str) -> None:
    got = problems_of(tmp_path, lambda d: d.update({key: "   "}))
    assert got == [f"{key}: String should have at least 1 character"]


def test_req_ep_112_single_number_is_not_a_range(tmp_path: Path) -> None:
    got = problems_of(
        tmp_path, lambda d: d["quality_rubric"]["difficulty"]["easy"].update(traps="3")
    )
    assert all(p.startswith("quality_rubric.difficulty.easy.traps") for p in got)
    assert any("should match pattern" in p for p in got)


def test_req_ep_212_parts_only_pattern_needs_marks_only_for_used_types(tmp_path: Path) -> None:
    data = jee()
    data["question_types"].append("MATRIX_MATCH")  # declared, unused, no marks: fine here
    assert load_pack(write(tmp_path, data)).question_types[-1] == "MATRIX_MATCH"


@pytest.mark.parametrize(
    ("content", "expected"),
    [
        ("code: 2024-02-30\n", "bad YAML value: day is out of range for month"),
        ("code: !!int abc\n", "bad YAML value: invalid literal for int() with base 10: 'abc'"),
        ("code: !!bool maybe\n", "bad YAML value: unknown value 'maybe'"),
    ],
    ids=["date", "int-tag", "bool-tag"],
)
def test_req_ep_310_bad_yaml_values_are_pack_errors(
    tmp_path: Path, content: str, expected: str
) -> None:
    assert problems(write_raw(tmp_path, content)) == [expected]


def test_req_ep_314_not_a_file(tmp_path: Path) -> None:
    (tmp_path / "pack.yaml").mkdir()  # a folder whose pack.yaml is itself a folder
    assert problems(tmp_path) == ["not a file"]


@pytest.mark.skipif(sys.platform != "win32", reason="Windows device names")
def test_req_ep_314_windows_device_name_does_not_hang() -> None:
    # Reading CON waits for keyboard input, so load in a background thread and fail after
    # 5 s instead of hanging the whole test run (a daemon thread doesn't block pytest's exit).
    result: list[BaseException] = []

    def attempt() -> None:
        try:
            load_pack("CON")
        except BaseException as e:
            result.append(e)

    worker = threading.Thread(target=attempt, daemon=True)
    worker.start()
    worker.join(timeout=5)
    assert result, "load_pack('CON') hung (it tried to read the console)"
    assert isinstance(result[0], PackError) and result[0].problems == ["not a file"]


# ---- Round 7: fixes from review pass 3 (REQ-EP-110, 112, 113, 310 extended) --------------------
MAP_CHANGES: list[tuple[str, tuple[Any, ...]]] = [
    ("__setitem__", ("X", "y")),
    ("__delitem__", ("GA",)),
    ("clear", ()),
    ("pop", ("GA",)),
    ("popitem", ()),
    ("setdefault", ("X", "y")),
    ("update", ({"X": "y"},)),
    ("__ior__", ({"X": "y"},)),
    ("__init__", ({"X": "y"},)),
]


@pytest.mark.parametrize(("method", "args"), MAP_CHANGES, ids=[m for m, _ in MAP_CHANGES])
def test_req_ep_110_every_way_of_changing_a_map_is_refused(
    method: str, args: tuple[Any, ...]
) -> None:
    rrb = load_pack(FIXTURES / "rrb_ntpc")
    for loaded_map in (rrb.grounding_policy, rrb.freshness, copy.deepcopy(rrb).remediation):
        assert not isinstance(loaded_map, str)
        before = dict(loaded_map)
        with pytest.raises(TypeError):
            getattr(loaded_map, method)(*args)
        assert dict(loaded_map) == before


def test_req_ep_110_no_new_attributes_on_a_map() -> None:
    pack = load_pack(FIXTURES / "jee_main")
    with pytest.raises(AttributeError):
        pack.grounding_policy.note = "x"  # type: ignore[attr-defined]


def test_req_ep_112_no_blank_stage_name(tmp_path: Path) -> None:
    got = problems_of(tmp_path, lambda d: d["stages"][0].update(name="   "))
    assert got == ["stages[0].name: String should have at least 1 character"]


def test_req_ep_113_answer_range_survives_json_or_is_refused(tmp_path: Path) -> None:
    def set_range(d: dict[str, Any], high: object) -> None:
        d["generation_profiles"][0]["answer_constraints"] = {"range": [0, high]}  # decimals ok

    data = jee()
    set_range(data, 999_999_999.999)  # the largest allowed: 9 digits, 3 decimals
    pack = load_pack(write(tmp_path, data))
    assert ExamPack.model_validate_json(pack.model_dump_json()) == pack
    got = problems_of(tmp_path, lambda d: set_range(d, 9_007_199_254_740_993))
    assert got == [
        "generation_profiles[0].answer_constraints.range[1]: "
        "Decimal input should have no more than 12 digits in total"
    ]


def test_req_ep_310_a_bug_in_our_code_is_not_called_bad_yaml(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    from core.exam_pack import loader

    def broken(self: object, node: object, deep: bool = False) -> object:
        raise AttributeError("a typo in our own code")

    monkeypatch.setattr(loader._UniqueKeyLoader, "construct_mapping", broken)
    with pytest.raises(AttributeError, match="a typo in our own code"):
        load_pack(write_raw(tmp_path, "code: JEE_MAIN\n"))


# ---- Round 8: fixes from review pass 4 (REQ-EP-112, 113, 310 extended) -------------------------
@pytest.mark.parametrize(
    "content",
    ['code: !!int ""\n', "code: 1" + ":0" * 200 + ".5\n"],
    ids=["empty-int", "huge-base60-float"],
)
def test_req_ep_310_any_error_inside_pyyaml_is_a_pack_error(tmp_path: Path, content: str) -> None:
    # The text after the prefix is Python's own wording and may change between versions.
    [problem] = problems(write_raw(tmp_path, content))
    assert problem.startswith("bad YAML value: ")


@pytest.mark.parametrize(
    ("high", "reason"),
    [
        (1_000_000_000, "no more than 9 digits before the decimal point"),
        (0.0005, "no more than 3 decimal places"),
        (9_007_199_254_740_993, "no more than 12 digits in total"),
    ],
    ids=["just-past-the-limit", "four-decimals", "huge"],
)
def test_req_ep_113_range_bounds_past_the_limit_are_refused(
    tmp_path: Path, high: object, reason: str
) -> None:
    def change(d: dict[str, Any]) -> None:
        d["generation_profiles"][0]["answer_constraints"] = {"range": [0, high]}

    assert problems_of(tmp_path, change) == [
        f"generation_profiles[0].answer_constraints.range[1]: Decimal input should have {reason}"
    ]


def test_req_ep_112_integer_only_needs_whole_bounds(tmp_path: Path) -> None:
    def set_range(d: dict[str, Any], integer_only: bool) -> None:
        d["generation_profiles"][0]["answer_constraints"] = {
            "integer_only": integer_only,
            "range": [0, 9999.5],
        }

    assert problems_of(tmp_path, lambda d: set_range(d, True)) == [
        "generation_profiles[0].answer_constraints: "
        "range: bounds must be whole numbers when integer_only is true"
    ]
    data = jee()
    set_range(data, False)  # decimal answers allowed: 9999.5 is fine
    assert load_pack(write(tmp_path, data)).code == "JEE_MAIN"


# ---- Round 9: fixes from review pass 5 (REQ-EP-112, 310 extended, 315) -------------------------
@pytest.mark.parametrize(
    ("content", "found"),
    [
        ("code: !!set [a]\n", "sequence"),
        ("code: !!set 0x\n", "scalar"),
        ("code: !!set\n  - x\n", "sequence"),
    ],
    ids=["flow-sequence", "scalar", "block-sequence"],
)
def test_req_ep_310_set_tag_on_a_non_mapping_is_a_pack_error(
    tmp_path: Path, content: str, found: str
) -> None:
    assert problems(write_raw(tmp_path, content)) == [
        f"line 1: expected a mapping node, but found {found}"
    ]


def test_req_ep_304_duplicate_inside_a_set_is_still_caught(tmp_path: Path) -> None:
    [problem] = problems(write_raw(tmp_path, "code: !!set {a, b, a}\n"))
    assert problem == "line 1: duplicate key 'a' (first on line 1)"


def test_req_ep_112_backwards_and_not_whole_reports_both(tmp_path: Path) -> None:
    def change(d: dict[str, Any]) -> None:
        d["generation_profiles"][0]["answer_constraints"] = {
            "integer_only": True,
            "range": [5.5, 1],
        }

    where = "generation_profiles[0].answer_constraints"
    assert problems_of(tmp_path, change) == [
        f"{where}: range: min 5.5 is greater than max 1",
        f"{where}: range: bounds must be whole numbers when integer_only is true",
    ]


# REQ-EP-315: whatever text is in pack.yaml, load_pack returns an ExamPack or raises PackError;
# no other exception escapes. Inputs are generated, not hand-picked: every YAML tag on every
# value shape, plus seeded random edits of the three real fixtures.
YAML_TAGS = [
    "!!str", "!!int", "!!float", "!!bool", "!!null", "!!binary", "!!timestamp",
    "!!seq", "!!map", "!!set", "!!omap", "!!pairs", "!!merge", "!!value", "!!yaml",
    "!!python/object", "!custom",
]  # fmt: skip
VALUE_SHAPES = ["", " x", " 0x", " 1:2:3.5", " []", " [a]", " {}", " {a}", " {a: 1}",
                "\n  - x", "\n  a: 1", ' ""', " ~", " -1e999"]  # fmt: skip
EDIT_PIECES = [":", "-", "[", "]", "{", "}", "!", "&a ", "*a", "#", "|", ">", "'", '"', "%",
               "@", "`", ",", "?", "\t", "\n", "  ", "<<: *a\n", "\\", "\x00", "\ufeff",
               *(tag + " " for tag in YAML_TAGS)]  # fmt: skip
FUZZ_CASES_PER_FIXTURE = 300


def _random_edit(rng: random.Random, text: str) -> str:
    for _ in range(rng.randint(1, 4)):
        at = rng.randrange(len(text) + 1)
        kind = rng.randrange(4)
        if kind == 0:  # insert a YAML-significant piece
            text = text[:at] + rng.choice(EDIT_PIECES) + text[at:]
        elif kind == 1:  # delete a few characters
            text = text[:at] + text[at + rng.randint(1, 5) :]
        elif kind == 2:  # duplicate or drop a line
            lines = text.split("\n")
            i = rng.randrange(len(lines))
            lines[i : i + 1] = [lines[i]] * rng.randint(0, 2)
            text = "\n".join(lines)
        else:  # cut the file short
            text = text[:at]
    return text


def _generated_inputs() -> list[str]:
    inputs = [f"code: {tag}{shape}\n" for tag in YAML_TAGS for shape in VALUE_SHAPES]
    for fixture in ALL_FIXTURES:
        base = (FIXTURES / fixture / "pack.yaml").read_text(encoding="utf-8")
        rng = random.Random(f"REQ-EP-315/{fixture}")  # noqa: S311 - fixed seed, not security
        inputs += [_random_edit(rng, base) for _ in range(FUZZ_CASES_PER_FIXTURE)]
    return inputs


def test_req_ep_315_no_input_escapes_as_anything_but_a_pack_error(tmp_path: Path) -> None:
    inputs = _generated_inputs()
    assert len(inputs) == len(YAML_TAGS) * len(VALUE_SHAPES) + 3 * FUZZ_CASES_PER_FIXTURE
    escaped: list[str] = []
    outcomes = {"loaded": 0, "PackError": 0}
    for content in inputs:
        file = write_raw(tmp_path, content)
        try:
            load_pack(file)
            outcomes["loaded"] += 1
        except PackError as e:
            assert e.problems, f"PackError with no problems for {content[:80]!r}"
            outcomes["PackError"] += 1
        except Exception as e:  # noqa: BLE001 - the point of the test is to catch anything
            escaped.append(f"{type(e).__name__}: {e} <- {content[:80]!r}")
    assert escaped == [], f"{len(escaped)} inputs escaped:\n" + "\n".join(escaped[:20])
    assert outcomes["loaded"] > 0 and outcomes["PackError"] > 0  # both paths were exercised
