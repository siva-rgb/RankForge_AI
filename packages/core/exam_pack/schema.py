"""Exam Pack schema (F1.1, TDD §4.1): the Pydantic models a pack.yaml must match.

An Exam Pack is one exam's whole configuration: its stages and paper patterns, decimal scoring,
languages, and the extension points X-1..X-12 (TDD §4.0.1). Core code reads only these models,
never exam names, so a new exam is a new pack.yaml, not a code change.

Rules for every model here:
  - extra="forbid": an unknown or misspelt key is an error (a typo must not quietly become "unset");
  - frozen=True: a loaded pack is read-only;
  - marks are Decimal, never float or int (R-5): -0.333 stays exactly -0.333 (NUMERIC(6,3));
  - plugin codes are plain strings here; the plugin registry (F1.2) checks that each one exists.
"""

from __future__ import annotations

from collections.abc import Iterable, Mapping, Sequence
from decimal import Decimal
from typing import Annotated, Any, Literal, NoReturn, Self

from pydantic import (
    AfterValidator,
    BaseModel,
    BeforeValidator,
    ConfigDict,
    Field,
    PlainSerializer,
    StrictBool,
    StrictInt,
    StringConstraints,
    model_validator,
)


class _Model(BaseModel):
    model_config = ConfigDict(extra="forbid", frozen=True)


# ---- shared field types ------------------------------------------------------------------------
UpperCode = Annotated[str, StringConstraints(pattern=r"^[A-Z][A-Z0-9_]*$")]
"""Exam, stage, subject, family and question-type codes: JEE_MAIN, PAPER_1, PHY, MCQ_SINGLE."""

PluginCode = Annotated[str, StringConstraints(pattern=r"^[a-z][a-z0-9_]*$")]
"""Codes for plugins and policies: sympy_numeric, misconception_quiz, nta_cbt, syllabus_bounded."""

LangCode = Annotated[str, StringConstraints(pattern=r"^[a-z]{2}$")]
"""ISO 639-1 language code: en, hi, gu."""


def _number(value: Any) -> Any:
    """Marks and money must be written as numbers: 4.0, -1, -0.333 (not "4.0", not true)."""
    if isinstance(value, bool) or not isinstance(value, int | float | Decimal):
        raise ValueError("must be a number, e.g. 4.0")
    return value


Number = Annotated[Decimal, BeforeValidator(_number), PlainSerializer(float, when_used="json")]
"""Any number written as a number (never as text or true/false), kept as an exact Decimal.
In JSON it is written as a number too (Pydantic would write "4.0"), so a pack saved as JSON
loads back (REQ-EP-113); a 3-decimal mark like -0.333 comes back exact."""

Marks = Annotated[Number, Field(max_digits=6, decimal_places=3)]
"""A mark value such as 4.0, -1.0 or -0.333 (fits Postgres NUMERIC(6,3), task F1.3)."""

RangeBound = Annotated[Number, Field(max_digits=12, decimal_places=3)]
"""An answer bound such as 9999 or -0.5: up to 999,999,999.999. JSON stores numbers as floats,
which hold about 15 digits exactly, so anything longer would come back changed (REQ-EP-113)."""

Count = Annotated[StrictInt, Field(gt=0)]
"""A positive whole number: question counts, minutes, days."""


def _low_le_high(text: str) -> str:
    low, _, high = text.partition("-")
    if high and int(low) > int(high):
        raise ValueError(f"{text}: the low end is above the high end")
    return text


RangeText = Annotated[
    str, StringConstraints(pattern=r"^\d+(-\d+|\+)$"), AfterValidator(_low_le_high)
]
"""A small range as text: "1-2", "1+" (one or more). A single number is written as an int,
not as text: traps: 3, never traps: "3" (REQ-EP-112)."""

Text = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1)]
"""Text that must not be empty or only spaces: names, versions."""

Small = Annotated[StrictInt, Field(ge=0)] | RangeText
"""A small count (0 or more) or a range: concepts, steps, traps."""


class FrozenDict[K, V](dict[K, V]):
    """A dict that refuses changes (REQ-EP-110) but still copies and pickles (REQ-EP-113).
    A read-only view (MappingProxyType) can't be pickled, so it can't be used here."""

    __slots__ = ("_sealed",)  # no other attributes can be added

    def __init__(self, *args: Any, **kwargs: Any) -> None:
        if getattr(self, "_sealed", False):  # fd.__init__({...}) would refill a built map
            self._refuse()
        super().__init__(*args, **kwargs)
        self._sealed = True

    def _refuse(self, *args: object, **kwargs: object) -> NoReturn:
        raise TypeError("a loaded Exam Pack is read-only")

    __setitem__ = __delitem__ = _refuse
    clear = pop = popitem = setdefault = update = _refuse

    def __ior__(self, other: Iterable[Any]) -> Self:  # type: ignore[override,misc]
        self._refuse()

    def __reduce__(self) -> tuple[type[Self], tuple[dict[K, V]]]:
        return (type(self), (dict(self),))  # rebuild in one step, never item by item


def _freeze[K, V](value: Mapping[K, V]) -> FrozenDict[K, V]:
    return FrozenDict(value)


type FrozenMap[K, V] = Annotated[Mapping[K, V], AfterValidator(_freeze), PlainSerializer(dict)]
"""A read-only dict: assigning to it raises TypeError (REQ-EP-110)."""

type Frozen[T] = Annotated[Sequence[T], AfterValidator(tuple)]
"""A read-only list (stored as a tuple): written in YAML as a list, as before (REQ-EP-110)."""


# ---- written by Claude: leaf models ------------------------------------------------------------
class Display(_Model):
    bilingual: StrictBool = False  # show two languages side by side (needs >= 2 languages, Round 2)


class PyqPractice(_Model):
    enabled: StrictBool  # G-11: switched on per source only after legal clearance


class FreshnessWindow(_Model):
    valid_days: Count  # an item retires this many days after publishing (X-10)
    review_sla_hours: Count  # fast-lane review deadline for new items


Freshness = Literal["static"] | FrozenMap[UpperCode, Literal["static"] | FreshnessWindow]
"""X-10: 'static' for the whole exam, or per subject: {GA: {valid_days: 180, ...}, MAT: static}."""


class DifficultyLevel(_Model):
    concepts: Small
    steps: Small
    traps: Small
    target_solve_time_s: tuple[Count, Count]  # [min, max] seconds
    initial_elo: Count  # starting Elo for items at this level (learner model, TDD §5.6)

    @model_validator(mode="after")
    def _min_le_max(self) -> DifficultyLevel:
        lo, hi = self.target_solve_time_s
        if lo > hi:
            raise ValueError(f"target_solve_time_s: min {lo} is greater than max {hi}")
        return self


class QualityRubric(_Model):  # X-6
    criteria: Frozen[PluginCode] = Field(min_length=1)
    multi_concept_allowed: StrictBool
    difficulty: FrozenMap[PluginCode, DifficultyLevel] = Field(min_length=1)  # easy/medium/hard
    reject_if: Frozen[PluginCode] = ()


class ProfileMatch(_Model):
    subject: UpperCode
    question_type: UpperCode | Literal["*"]  # "*" = every question type of the pack
    form: PluginCode | None = None  # optional finer split: numeric, conceptual, organic ...


class AnswerConstraints(_Model):
    integer_only: StrictBool = False
    range: tuple[RangeBound, RangeBound] | None = None  # [min, max] allowed answer (G-09)

    @model_validator(mode="after")
    def _min_le_max(self) -> AnswerConstraints:
        if self.range is None:
            return self
        low, high = self.range
        problems = []
        if low > high:
            problems.append(f"range: min {low} is greater than max {high}")
        if self.integer_only and (low % 1 or high % 1):
            problems.append("range: bounds must be whole numbers when integer_only is true")
        if problems:
            raise ValueError("; ".join(problems))
        return self


class GenerationProfile(_Model):  # X-5
    match: ProfileMatch
    verifier: PluginCode  # X-3
    distractor_strategy: PluginCode  # X-4
    agents: Frozen[PluginCode] | None = None  # None = the graph's default agents
    answer_constraints: AnswerConstraints | None = None


class PricingIncludes(_Model):
    scope: PluginCode  # e.g. all_mocks_and_practice
    valid_for: PluginCode  # e.g. exam_cycle


class Pricing(_Model):  # G-02; values are placeholders until the owner decides (D-2)
    price_inr: Annotated[Number, Field(ge=0, max_digits=10, decimal_places=2)]
    includes: PricingIncludes
    free_allowance: FrozenMap[PluginCode, Annotated[StrictInt, Field(ge=0)]] = Field(
        default_factory=FrozenDict
    )


class ScoringRule(_Model):
    correct: Annotated[Marks, Field(gt=0)]
    wrong: Annotated[Marks, Field(le=0)]
    unattempted: Marks = Decimal("0.0")
    answer_format: Literal["integer", "decimal"] | None = None
    tolerance: Annotated[Marks, Field(ge=0)] | None = None

    @model_validator(mode="after")
    def _unattempted_between(self) -> ScoringRule:
        if not self.wrong <= self.unattempted < self.correct:
            raise ValueError("unattempted: must be at least wrong and less than correct")
        return self


class SectionPart(_Model):
    type: UpperCode
    count: Count


class Section(_Model):
    subject: UpperCode
    parts: Frozen[SectionPart] | None = None
    count: Count | None = None
    compulsory: StrictBool = True

    @model_validator(mode="after")
    def _parts_or_count(self) -> Section:
        if self.parts is not None and self.count is not None:
            raise ValueError("give either parts or count, not both")
        if self.parts is None and self.count is None:
            raise ValueError("give parts or count")
        if self.parts is not None and not self.parts:
            raise ValueError("parts must not be empty")
        return self


class Pattern(_Model):
    version: Text
    duration_min: Count
    sections: Annotated[Frozen[Section], Field(min_length=1)]
    scoring: Annotated[FrozenMap[UpperCode, ScoringRule], Field(min_length=1)]


class Stage(_Model):
    code: UpperCode
    name: Text | None = None
    patterns: Annotated[Frozen[Pattern], Field(min_length=1)]


# ---- written by Claude: helpers for the checks across fields (Round 2) --------------------------
def _duplicates(items: Sequence[str]) -> list[str]:
    """The values that occur more than once, in first-seen order: ['A', 'B', 'A'] -> ['A']."""
    seen: set[str] = set()
    dupes: list[str] = []
    for item in items:
        if item in seen and item not in dupes:
            dupes.append(item)
        seen.add(item)
    return dupes


def _check_keys(field: str, keys: set[str], subjects: set[str], problems: list[str]) -> None:
    """A per-subject map must name exactly the pack's subjects: none missing, none unknown."""
    for missing in sorted(subjects - keys):
        problems.append(f"{field}: no entry for subject {missing}")
    for unknown in sorted(keys - subjects):
        problems.append(f"{field}: {unknown} is not a subject of any paper in this pack")


class ExamPack(_Model):
    code: UpperCode
    name: Text
    conducting_body: Text
    subject_family_refs: Annotated[Frozen[UpperCode], Field(min_length=1)]
    languages: Annotated[Frozen[LangCode], Field(min_length=1)]
    question_types: Annotated[Frozen[UpperCode], Field(min_length=1)]
    stages: Annotated[Frozen[Stage], Field(min_length=1)]
    quality_rubric: QualityRubric
    grounding_policy: FrozenMap[UpperCode, PluginCode]
    freshness: Freshness
    prediction: PluginCode
    remediation: FrozenMap[UpperCode, PluginCode]
    player_skin: PluginCode
    pricing: Pricing
    display: Display = Field(default_factory=Display)
    generation_profiles: Frozen[GenerationProfile] = ()
    pyq_practice: PyqPractice = Field(default_factory=lambda: PyqPractice(enabled=False))

    @property
    def subjects(self) -> set[str]:
        """Every subject code that appears in a section of any stage's pattern."""
        return {s.subject for st in self.stages for p in st.patterns for s in p.sections}

    @model_validator(mode="after")
    def _consistent(self) -> ExamPack:
        problems: list[str] = []

        for field, value in (
            ("languages", self.languages),
            ("question_types", self.question_types),
            ("subject_family_refs", self.subject_family_refs),
        ):
            for d in _duplicates(value):
                problems.append(f"{field}: {d} is listed twice")

        for d in _duplicates([st.code for st in self.stages]):
            problems.append(f"stages: stage code {d} is used twice")
        for i, st in enumerate(self.stages):
            for d in _duplicates([pat.version for pat in st.patterns]):
                problems.append(f"stages[{i}].patterns: version {d} is listed twice")

        declared = set(self.question_types)
        for i, st in enumerate(self.stages):
            for j, pat in enumerate(st.patterns):
                where = f"stages[{i}].patterns[{j}]"
                for qt in pat.scoring:
                    if qt not in declared:
                        problems.append(f"{where}.scoring: {qt} is not in question_types")
                used: set[str] = set()
                if any(sec.count is not None for sec in pat.sections):
                    used |= declared  # a count section may hold any declared type (REQ-EP-212)
                for k, sec in enumerate(pat.sections):
                    for part in sec.parts or []:
                        used.add(part.type)
                        if part.type not in declared:
                            problems.append(
                                f"{where}.sections[{k}]: {part.type} is not in question_types"
                            )
                for qt in sorted(used - set(pat.scoring)):  # once per type, not once per section
                    problems.append(f"{where}.scoring: no marks for {qt}")

        subjects = self.subjects
        _check_keys("grounding_policy", set(self.grounding_policy), subjects, problems)
        _check_keys("remediation", set(self.remediation), subjects, problems)
        if not isinstance(self.freshness, str):
            _check_keys("freshness", set(self.freshness), subjects, problems)
        for k, profile in enumerate(self.generation_profiles):
            where = f"generation_profiles[{k}].match"
            m = profile.match
            if m.subject not in subjects:
                problems.append(f"{where}.subject: {m.subject} is not a subject of this pack")
            if m.question_type != "*" and m.question_type not in declared:
                problems.append(
                    f"{where}.question_type: {m.question_type} is not in question_types"
                )

        if self.display.bilingual and len(set(self.languages)) < 2:
            problems.append("display.bilingual: needs at least 2 languages")
        if problems:
            raise ValueError("; ".join(problems))
        return self
