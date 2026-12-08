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

from decimal import Decimal
from typing import Annotated, Literal

from pydantic import BaseModel, ConfigDict, Field, StringConstraints, model_validator


class _Model(BaseModel):
    model_config = ConfigDict(extra="forbid", frozen=True)


# ---- shared field types ------------------------------------------------------------------------
UpperCode = Annotated[str, StringConstraints(pattern=r"^[A-Z][A-Z0-9_]*$")]
"""Exam, stage, subject, family and question-type codes: JEE_MAIN, PAPER_1, PHY, MCQ_SINGLE."""

PluginCode = Annotated[str, StringConstraints(pattern=r"^[a-z][a-z0-9_]*$")]
"""Codes for plugins and policies: sympy_numeric, misconception_quiz, nta_cbt, syllabus_bounded."""

LangCode = Annotated[str, StringConstraints(pattern=r"^[a-z]{2}$")]
"""ISO 639-1 language code: en, hi, gu."""

Marks = Annotated[Decimal, Field(max_digits=6, decimal_places=3)]
"""A mark value such as 4.0, -1.0 or -0.333 (fits Postgres NUMERIC(6,3), task F1.3)."""

Count = Annotated[int, Field(gt=0)]
"""A positive whole number: question counts, minutes, days."""

RangeText = Annotated[str, StringConstraints(pattern=r"^\d+(-\d+|\+)?$")]
"""A small range as text: "1-2", "1+" (one or more). A single number is written as an int."""


# ---- written by Claude: leaf models ------------------------------------------------------------
class Display(_Model):
    bilingual: bool = False  # show two languages side by side (needs >= 2 languages, Round 2)


class PyqPractice(_Model):
    enabled: bool  # G-11: switched on per source only after legal clearance


class FreshnessWindow(_Model):
    valid_days: Count  # an item retires this many days after publishing (X-10)
    review_sla_hours: Count  # fast-lane review deadline for new items


Freshness = Literal["static"] | dict[UpperCode, Literal["static"] | FreshnessWindow]
"""X-10: 'static' for the whole exam, or per subject: {GA: {valid_days: 180, ...}, MAT: static}."""


class DifficultyLevel(_Model):
    concepts: int | RangeText
    steps: int | RangeText
    traps: int | RangeText
    target_solve_time_s: tuple[Count, Count]  # [min, max] seconds
    initial_elo: int  # starting Elo for items at this level (learner model, TDD §5.6)

    @model_validator(mode="after")
    def _min_le_max(self) -> DifficultyLevel:
        lo, hi = self.target_solve_time_s
        if lo > hi:
            raise ValueError(f"target_solve_time_s: min {lo} is greater than max {hi}")
        return self


class QualityRubric(_Model):  # X-6
    criteria: list[PluginCode] = Field(min_length=1)
    multi_concept_allowed: bool
    difficulty: dict[PluginCode, DifficultyLevel] = Field(min_length=1)  # easy / medium / hard
    reject_if: list[PluginCode] = Field(default_factory=list)


class ProfileMatch(_Model):
    subject: UpperCode
    question_type: UpperCode | Literal["*"]  # "*" = every question type of the pack
    form: PluginCode | None = None  # optional finer split: numeric, conceptual, organic ...


class AnswerConstraints(_Model):
    integer_only: bool = False
    range: tuple[Decimal, Decimal] | None = None  # [min, max] allowed answer (G-09)


class GenerationProfile(_Model):  # X-5
    match: ProfileMatch
    verifier: PluginCode  # X-3
    distractor_strategy: PluginCode  # X-4
    agents: list[PluginCode] | None = None  # None = the graph's default agents
    answer_constraints: AnswerConstraints | None = None


class PricingIncludes(_Model):
    scope: PluginCode  # e.g. all_mocks_and_practice
    valid_for: PluginCode  # e.g. exam_cycle


class Pricing(_Model):  # G-02; values are placeholders until the owner decides (D-2)
    price_inr: Annotated[Decimal, Field(ge=0, max_digits=10, decimal_places=2)]
    includes: PricingIncludes
    free_allowance: dict[PluginCode, Annotated[int, Field(ge=0)]] = Field(default_factory=dict)


# ---- YOUR PART A: scoring and sections ---------------------------------------------------------
# 1. class ScoringRule(_Model): marks for one question type (TDD §4.1, "scoring:").
#      correct: Marks, must be > 0            hint: Annotated[Marks, Field(gt=0)]
#      wrong: Marks, must be <= 0             (negative marking, or 0.0 for none)
#      unattempted: Marks, default Decimal("0.0")
#      answer_format: Literal["integer", "decimal"] | None = None    (NUMERICAL_VALUE answers)
#      tolerance: Marks | None = None, must be >= 0                  (allowed answer error)
#
# 2. class SectionPart(_Model):  type: UpperCode,  count: Count
#      (JEE style: {type: MCQ_SINGLE, count: 20})
#
# 3. class Section(_Model): one subject's block of questions in a paper. Two shapes exist:
#      JEE:  {subject: PHY, parts: [{type: MCQ_SINGLE, count: 20}, ...]}
#      NEET: {subject: BIO, count: 90, compulsory: true}
#    fields: subject: UpperCode;  parts: list[SectionPart] | None = None;
#            count: Count | None = None;  compulsory: bool = True
#    plus a @model_validator(mode="after") (see DifficultyLevel above for the shape) that raises
#    ValueError("give either parts or count, not both") / ("give parts or count") unless EXACTLY one
#    of parts / count is set. If parts is given it must not be empty.
# ------------------------------------------------------------------------------------------------
class ScoringRule(_Model):
    correct: Annotated[Marks, Field(gt=0)]
    wrong: Annotated[Marks, Field(le=0)]
    unattempted: Marks = Decimal("0.0")
    answer_format: Literal["integer", "decimal"] | None = None
    tolerance: Annotated[Marks, Field(ge=0)] | None = None


class SectionPart(_Model):
    type: UpperCode
    count: Count


class Section(_Model):
    subject: UpperCode
    parts: list[SectionPart] | None = None
    count: Count | None = None
    compulsory: bool = True

    @model_validator(mode="after")
    def _parts_or_count(self) -> Section:
        if self.parts is not None and self.count is not None:
            raise ValueError("give either parts or count, not both")
        if self.parts is None and self.count is None:
            raise ValueError("give parts or count")
        if self.parts is not None and not self.parts:
            raise ValueError("parts must not be empty")
        return self


# ---- YOUR PART B: patterns and stages ----------------------------------------------------------
# 4. class Pattern(_Model): one year's paper pattern (patterns change; each version is kept).
#      version: str, not empty               hint: Annotated[str, StringConstraints(min_length=1)]
#                                            (YAML: write "2025" in quotes; a bare 2025 is an int
#                                             and Pydantic will refuse it, which is what we want)
#      duration_min: Count
#      sections: list[Section], at least 1   hint: Field(min_length=1)
#      scoring: dict[UpperCode, ScoringRule], at least 1   (key = question type)
#
# 5. class Stage(_Model): one sitting of the exam (JEE: PAPER_1; RRB NTPC: CBT_1 and CBT_2).
#      code: UpperCode;  name: str | None = None;  patterns: list[Pattern], at least 1
# ------------------------------------------------------------------------------------------------
class Pattern(_Model):
    version: Annotated[str, StringConstraints(min_length=1)]
    duration_min: Count
    sections: Annotated[list[Section], Field(min_length=1)]
    scoring: Annotated[dict[UpperCode, ScoringRule], Field(min_length=1)]


class Stage(_Model):
    code: UpperCode
    name: str | None = None
    patterns: Annotated[list[Pattern], Field(min_length=1)]


# ---- YOUR PART C: the pack itself --------------------------------------------------------------
# 6. class ExamPack(_Model): the whole pack.yaml. Field names = the YAML keys in TDD §4.1.
#    Required (no default):
#      code: UpperCode;  name: str (min_length=1);  conducting_body: str (min_length=1)
#      subject_family_refs: list[UpperCode], at least 1
#      languages: list[LangCode], at least 1
#      question_types: list[UpperCode], at least 1
#      stages: list[Stage], at least 1
#      quality_rubric: QualityRubric
#      grounding_policy: dict[UpperCode, PluginCode]       (subject -> policy, X-7)
#      freshness: Freshness                                (X-10)
#      prediction: PluginCode                              (X-8)
#      remediation: dict[UpperCode, PluginCode]            (subject -> mode, X-9)
#      player_skin: PluginCode                             (X-12)
#      pricing: Pricing
#    With defaults:
#      display: Display = Field(default_factory=Display)
#      generation_profiles: list[GenerationProfile] = Field(default_factory=list)
#      pyq_practice: PyqPractice = Field(default_factory=lambda: PyqPractice(enabled=False))
#    (Round 2 adds the checks across fields: every subject has a grounding policy, and so on.)
# ------------------------------------------------------------------------------------------------


class ExamPack(_Model):
    code: UpperCode
    name: Annotated[str, Field(min_length=1)]
    conducting_body: Annotated[str, Field(min_length=1)]
    subject_family_refs: Annotated[list[UpperCode], Field(min_length=1)]
    languages: Annotated[list[LangCode], Field(min_length=1)]
    question_types: Annotated[list[UpperCode], Field(min_length=1)]
    stages: Annotated[list[Stage], Field(min_length=1)]
    quality_rubric: QualityRubric
    grounding_policy: dict[UpperCode, PluginCode]
    freshness: Freshness
    prediction: PluginCode
    remediation: dict[UpperCode, PluginCode]
    player_skin: PluginCode
    pricing: Pricing
    display: Display = Field(default_factory=Display)
    generation_profiles: list[GenerationProfile] = Field(default_factory=list)
    pyq_practice: PyqPractice = Field(default_factory=lambda: PyqPractice(enabled=False))
