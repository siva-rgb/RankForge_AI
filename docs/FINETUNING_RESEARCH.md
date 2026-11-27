# RankForge AI — Fine-Tuning & Optimization Research

| Field | Value |
|---|---|
| Document version | 0.2 (Research draft) |
| Date | 2026-11-27 |
| Related | `docs/TDD.md` §3, §5.4 (LLM Gateway, fine-tuning gate), `docs/gap_analysis.md` |

> **JEE Main is the first exam built. RankForge is multi-exam by design: new exams are onboarded through Exam Packs and plugins (see TDD §4), with no core changes.** Datasets and adapters below are organised by task and subject family, so they serve later exams too.

**Change log**
- 0.2 (2026-11-27):
  - §8 infrastructure rewritten in portable terms per the cloud-agnostic definition (G-21, D-5).
  - All dataset-size gates are tentative, decided at implementation (G-24, D-9).
  - D9 classifier is a later fallback: the wrong-answer map covers numerical diagnosis at launch (G-05).
  - Item templates/families added as a data source (D10) (G-12).
  - Multi-exam header (G-25).
- 0.1 (2026-11-14): Initial research draft.

> **Shelf life warning.** The open-weight model landscape changes roughly every quarter. The model names below reflect what was public around November 2026. Several benchmark figures come from vendor or secondary sources. Treat every model as a *candidate*, and decide only after running our own eval harness (§7).

---

## 1. Key Conclusions

1. **Don't fine-tune first. Optimize the API pipeline first.** Prompt caching, batch generation, per-agent effort tuning, and pool reuse cut cost substantially with zero ML risk. Fine-tuning only pays off once we have high volume **and** a few tens of thousands of SME-approved items. All dataset-size thresholds in this document are **indicative and decided at implementation time** (D-9).
2. **Fine-tune narrow, high-volume tasks before the whole generator.** In order of value: (a) syllabus/topic tagging and difficulty classification, (b) SymPy verifier-code writing, (c) distractor/misconception generation, (d) full question generation last.
3. **Don't build the training set from Claude outputs without written approval.** Anthropic's Commercial Terms restrict using the services to build competing products, *including training competing AI models*, unless Anthropic expressly approves. Whether a narrow exam-question model counts as "competing" is a legal question we should not guess at. The safe default:
   - SME-authored and SME-edited content is ours to train on.
   - Synthetic data comes from **open-weight teachers with permissive licences** (MIT / Apache 2.0).
   - Claude stays in the production pipeline (critic, hard items), not in the training-data loop, unless approval is obtained.
4. **Our sandbox verifier is the biggest training advantage.** Because a correct answer can be checked by code, we can use *reinforcement learning with verifiable rewards* (RLVR, e.g. GRPO). It is cheaper and more reliable than collecting human preferences for everything.
5. **One base model with many LoRA adapters** fits the Exam Pack design: one base model, and one adapter per task (and later per exam family), served together with multi-LoRA inference.

---

## 2. Optimization Ladder (Do in This Order)

| Step | Lever | Expected effect | Effort |
|---|---|---|---|
| 1 | **Pool reuse.** Generate once, serve to many students (already in the TDD) | The largest cost lever. Per-student AI cost drops close to zero for mocks | Done by design |
| 2 | **Batch API** for pool-filler jobs | About 50% off per token on non-urgent work | Low |
| 3 | **Prompt caching.** Stable system prompt, rubric, exam-pack instructions and few-shots first; job-specific content last | Large input-token savings on repeated agent calls | Low |
| 4 | **Effort tuning per agent.** E.g. lower effort for synthesis, higher for critic and verifier | Fewer thinking tokens where quality holds | Low (needs eval) |
| 5 | **Model routing.** Cheaper model (Haiku-tier) for tagging, extraction and OCR clean-up | Large savings on bulk ingestion | Low |
| 6 | **Early rejection.** Run cheap checks (schema, dedup, sandbox) *before* the expensive critic call | Fewer wasted critic calls | Low |
| 7 | **Retrieval trimming.** Send only the chunks the blueprint needs; cap few-shots at 3 | Smaller prompts | Medium |
| 8 | **Fine-tuned small models** for narrow tasks (§5) | Lower per-call cost and latency at high volume | High |
| 9 | **Fine-tuned generator** (§5, Stage C) | Replaces most API generation calls | Very high |

**Measure before and after each step** with the same metric: *cost per SME-approved published question*, not cost per API call. A cheaper call that lowers the approval rate is not cheaper.

---

## 3. Dataset Types We Need

Each dataset maps to a specific model capability. All of them are by-products of the pipeline already designed in the TDD (review console, sandbox, student telemetry), so collection starts from day one of slice S2.

### 3.1 Training datasets

| # | Dataset | Format (input → output) | Source | Used for | Target size for first fine-tune |
|---|---|---|---|---|---|
| D1 | **Syllabus tagging** | question or chunk text → `{node_ids, bloom_level, difficulty}` | Ingested PYQs + chunks, SME-corrected tags | SFT of a small classifier/tagger | 10k–30k labelled items |
| D2 | **Question generation (SFT)** | `(exam, type, node(s), difficulty, Bloom, context chunks)` → `(stem, options, answer, solution)` | SME-approved items (both AI-drafted and SME-authored); licensed PYQs only if the rights allow training | SFT of the generator | 20k–50k approved items (indicative, TBD at implementation) |
| D3 | **Solution / explanation** | question → step-by-step solution in exam style | SME-approved solutions | SFT (combined with D2 or separate) | Same as D2 |
| D4 | **Verifier code** | question + draft solution → SymPy script whose output matches the key | Every sandbox run that passed and whose item was later approved | SFT + RLVR of the verifier model | 10k–30k scripts |
| D5 | **Distractor / misconception** | (question, correct solution, misconception code) → (wrong value or text, rationale) | Agent 4 outputs on approved items + the SME misconception library | SFT + DPO | 10k+ distractors |
| D6 | **Preference pairs (DPO/KTO)** | (prompt, chosen, rejected) | (a) **SME edits: original draft = rejected, edited version = chosen** (the highest-quality signal); (b) approved vs. rejected items for the same blueprint; (c) critic pass vs. fail | DPO on the generator and distractor model | 5k–20k pairs |
| D7 | **Student-choice data** | (question, distractors) → selection rate per option, by ability band | Platform telemetry (`responses`), anonymised and with consent | Ranks distractor plausibility; source of better DPO pairs (§4.3) | Builds up after launch |
| D8 | **Critic / judge labels** | full item → rubric scores + pass/fail + reason | SME review decisions with reason codes + a curated known-bad set | Train or evaluate a cheaper critic; regression-test the real one | 5k+ labelled items |
| D9 | **Response diagnosis** | (question, student's wrong option or numeric answer) → misconception code | Distractor tags + SME labels for numerical answers that match no entry in the wrong-answer map | Small classifier for **unmatched** numerical answers only. At launch, numerical diagnosis uses the per-item wrong-answer map (`question_wrong_answer_map`) built by Agent 4's code mutations, so D9 is a **later fallback**, not a launch dependency (G-05) | 5k+ (indicative) |
| D10 | **Item templates & families** | template (parameter schema + verifier code) → verified variants; family-level approval and response data | `item_templates` approved by SMEs; variants and their responses grouped by `item_family_id` | SFT for template authoring; family-level difficulty priors; licence-clean (T7) data | Grows with template approvals |

### 3.2 Evaluation datasets (never trained on)

| Dataset | What it is | Licence (verify before use) | Use |
|---|---|---|---|
| **Internal golden set** | SME-validated items per exam × subject × type, frozen per quarter | Ours | Primary go/no-go gate |
| **Internal known-bad set** | Ambiguous, wrong-key and out-of-syllabus items | Ours | Critic recall test |
| **JEEBench** (IIT Delhi, EMNLP 2023) | 515 JEE Advanced problems, 2016–2023 | HF mirror tagged MIT; check the GitHub LICENSE | Reasoning ceiling of candidate base models |
| **Reja1/jee-neet-benchmark** | Image-based NEET / JEE Main / JEE Advanced questions with an eval runner | Tagged MIT | Multimodal/diagram capability check |
| **NalandaJEENEETBench** | JEE/NEET benchmark (only a 10-row public sample checked) | Unverified | Optional |

> **Contamination:** public JEE/NEET benchmarks may already be in base models' pre-training data. Use them to compare base models, not as proof that our fine-tune works. Our own frozen golden set is the real gate.

### 3.3 General public datasets (optional warm-up)

General math/science reasoning corpora (e.g. MATH, GSM8K, NuminaMath-style competition sets, medical/biology MCQ sets such as MedMCQA) can serve as **light mix-in data** to preserve general reasoning during SFT. Each one needs a licence check before use. They do not teach NTA exam style; only D2/D3 do that.

### 3.4 Data hygiene rules

- Every training row carries `source`, `licence_tier`, `consent_scope` and `question_version_id`. Training exports check `tier_purpose_policy` (see `DATA_SOURCES.md` §3, §5.3). T2/T3/T4/T5 rows are allowed only with the controls described there: pattern-learning tasks preferred, memorisation test before deployment, internal-only weights.
- Deduplicate against the eval sets (embedding similarity ≥ threshold → drop) to prevent leakage.
- Minors' data (D7) is used only aggregated and anonymised, under the consent purpose recorded in `consent_records` (DPDP Act).
- Balance by exam × subject × type × difficulty. Otherwise the model over-learns easy Physics numericals, which are the easiest items to verify and therefore the most common.

---

## 4. Training Methods

### 4.1 SFT with LoRA / QLoRA

- **What:** teach format, exam tone, and the task (D1–D5).
- **How:** LoRA adapters on a frozen base model; QLoRA (4-bit base) when GPU memory is tight.
- **Tools:** Hugging Face TRL (`SFTTrainer`), Unsloth (faster, lower memory, good for single-GPU work), Axolotl (config-driven).
- **Tip:** use "completion-only" loss (train only on the output tokens), and keep 10–20% general-reasoning mix-in data to avoid catastrophic forgetting.

### 4.2 RLVR with GRPO (strongest fit for us)

- **What:** reinforcement learning where the reward is computed by code, not by a human or a judge model.
- **Why it fits:** we already have a sandbox verifier. For numerical questions we can automatically reward:

  | Reward component | Check |
  |---|---|
  | Correctness | Verifier script runs and its output matches the item's key |
  | Schema validity | Output parses against the Pydantic schema |
  | Distractor validity | 3 distractors, all ≠ the key, all mutually distinct beyond tolerance, same unit and order of magnitude |
  | Novelty | Embedding similarity to the pool and PYQs below the dedup threshold |
  | Syllabus | Tagged nodes ⊆ the allowed nodes for the exam |
  | Length penalty | Discourages long-winded "reward hacking" |

- **Tools:** TRL `GRPOTrainer` (single GPU / small models; pairs with vLLM generation); **verl** for multi-GPU clusters and larger models; Unsloth's GRPO support for low-VRAM experiments.
- **Caveat:** the model can only be as good as the verifier. RLVR suits numerical Physics, Chemistry and Maths. NEET Biology (factual, non-numeric) still needs SFT + DPO with grounding checks.

### 4.3 DPO (preference optimization)

- **What:** learn "better vs. worse" from pairs (D6), mainly for wording quality, ambiguity and distractor plausibility, which code cannot check.
- **Evidence from research:**
  - *Overgenerate-and-rank* (BEA 2024): a fine-tuned 7B model with a DPO-trained ranker approached GPT-4 + chain-of-thought on math distractor quality. Human distractors were still better at reflecting real misconceptions.
  - *Student-choice prediction* (ACL 2025): DPO pairs built from predicted student selection rates gave more plausible distractors. This maps directly to our D7 dataset.
  - *LookAlike* (2025): DPO with consistency regularisation, so each distractor matches its stated error. This is exactly our misconception-tag requirement. The paper also notes DPO instability after a few epochs.
- **Practice:** 1–3 epochs; monitor a held-out set every epoch; stop at the first regression.

### 4.4 Distillation from a permissive teacher

- Run the same LangGraph pipeline with a large **MIT/Apache-licensed open-weight model** as the generator. Keep only items that pass the sandbox, the critic and SME sampling, and use them to grow D2–D5 beyond what SMEs alone can produce.
- Unlike using Claude outputs, this avoids the terms-of-service question. The teacher's own licence still needs a check for any output-use clauses.

### 4.5 What we are *not* doing

- **Continued pre-training** on textbooks: expensive, and copyright exposure is highest.
- **Training from scratch:** not justified.

---

## 5. Recommended Model Candidates

### 5.1 Fine-tune targets ("student" models we would own and serve)

| Model | Type / size | Licence | Why consider | Use in RankForge |
|---|---|---|---|---|
| **Qwen3.6-27B** | Dense, 27B | Apache 2.0 | Strong open reasoning lineage (Qwen-Math, QwQ); dense models are easiest to LoRA/QLoRA; fits one 80 GB GPU with QLoRA | **Primary candidate** for the generator (Stage C) and verifier-code model |
| **Qwen3.6-35B-A3B** | MoE, 35B total / ~3B active | Apache 2.0 | Very cheap inference per token | Serving-cost option *after* the dense model proves the recipe (MoE fine-tuning is trickier) |
| **Gemma 4 31B** | Dense, 31B | Apache 2.0 (new for Gemma 4) | Strong alternative family; multimodal | Second candidate for A/B on the golden set |
| **Gemma 4 26B MoE** | MoE, ~3.8B active | Apache 2.0 | Cheap inference | Like the Qwen MoE option |
| **Gemma 4 E4B / E2B** | ~4.5B / ~2.3B effective | Apache 2.0 | Tiny, cheap, can run on CPU/edge | **Classifiers:** D1 tagging, D9 response diagnosis; possibly on-device in the future Android app |
| **Sarvam 30B** | ~30B, Indic-focused | Apache 2.0 (reported) | Indic tokenizer and language focus; Indian sovereign-AI ecosystem | **Hindi / regional-language expansion** (Release 2). Weaker reasoning claims than the above; verify on our eval |

### 5.2 Teacher models (for synthetic data, §4.4), not for serving

| Model | Size | Licence | Note |
|---|---|---|---|
| **DeepSeek V4 (Pro / Flash)** | Pro ~1.6–1.7T MoE (~49B active); Flash 284B MoE (~13B active) | MIT (reported) | Strong reasoning; Flash is the more practical teacher |
| **GLM-5 / 5.1 (Z.ai)** | 744B MoE (~40B active) | MIT (reported) | Strong vendor-reported math scores (AIME 2026) |
| **Kimi K-series (Moonshot)** | Very large MoE | Custom licence; read carefully | Ranked highly on some math leaderboards; licence less permissive |

These teachers are too large to self-host cheaply. Access them through an inference provider that hosts open weights, and choose one whose data-handling terms and hosting region we are comfortable with. Also check each model card for **output-use clauses** in its licence, and record the teacher model and version in `question_provenance` for every synthetic row.

### 5.3 Supporting models

- **Embeddings:** `bge-m3` (already in the TDD): multilingual, matters for Indic expansion.
- **Reranker (optional):** a cross-encoder reranker for chunk retrieval, if retrieval precision becomes a bottleneck.

### 5.4 Selection procedure

1. **Shortlist:** Qwen3.6-27B, Gemma 4 31B (and Sarvam 30B for Indic).
2. **Zero-shot baseline:** run each base model inside our pipeline on 200 golden blueprints, and record verifier pass rate, critic pass rate and SME approval on a sample.
3. **Pick the best two**, run the same SFT recipe on both, and compare again.
4. **Pick one base model** and standardise on it, so every adapter shares the base.

---

## 6. Phased Fine-Tuning Plan

All gates below are **indicative; final thresholds are decided at implementation time** (D-9).

| Stage | When (gate, indicative) | What we train | Dataset | Method | Replaces |
|---|---|---|---|---|---|
| **A: Classifiers** | After public launch, ~10k tagged items | Syllabus/Bloom/difficulty tagger; response-diagnosis classifier for unmatched numerical answers | D1, D9 | SFT (LoRA) on Gemma 4 E4B-class | Haiku-tier tagging calls |
| **B: Specialists** | ~10k approved verifier scripts and distractors | Verifier-code writer; distractor engineer; template author | D4, D5, D6, D7, D10 | SFT → GRPO (verifier) / DPO (distractors) on the chosen ~27–31B base | Opus calls for Agents 3 and 4 |
| **C: Generator** | ~30–50k approved items (**TBD at implementation**) **and** Stage B shipped **and** licence/terms cleared | Stem synthesizer + solution writer | D2, D3, D6, D10 | SFT → DPO → GRPO on numerics | Most Agent 2 calls |
| **Kept on API** | Always (until proven otherwise) | Critic (Agent 5), hardest multi-concept items, new exam packs in cold start | — | — | — |

The critic stays on a strong frontier model longest. It is the last line of defence, and quality failures there are the most expensive to the business.

---

## 7. Evaluation & Go/No-Go Gates

A fine-tuned model replaces an API call **only if**, on the frozen golden set and in a shadow run on live traffic:

| Metric | Gate |
|---|---|
| Verifier pass rate (numerics) | ≥ the API baseline |
| Critic pass rate | ≥ 95% of the API baseline |
| SME approval rate (blind sample of 300) | Not lower than the API baseline by more than 2 points |
| Post-publish report rate | Not higher after 2 weeks in production |
| Duplicate rate | ≤ the API baseline |
| Cost per approved item | ≤ 60% of the API baseline (otherwise not worth the ops burden) |
| p95 latency (micro-quiz path) | ≤ 15 s. Applies only if on-demand generation is re-enabled; in the MVP micro-quizzes are served from the pool (TDD §5.2) |

**Rollout:** shadow mode (generate, don't publish) → 10% of pool-filler jobs → 50% → default. The LLM Gateway routing config can switch back instantly.

---

## 8. Infrastructure for Training & Serving

All choices below follow the cloud-agnostic definition (D-5): portable building blocks on any provider (AWS, GCP, Azure or other), including that provider's managed equivalents. No provider-proprietary APIs in application code.

| Need | Recommendation |
|---|---|
| Training compute | Rented GPUs on demand from whichever provider is cheapest at the time (no reserved capacity until Stage C). QLoRA on a 27–31B dense model fits one 80 GB GPU (A100/H100 class); classifier fine-tunes fit a single 24 GB GPU. Training jobs run from portable container images |
| Training stack | TRL + PEFT (+ Unsloth for speed); verl for multi-GPU GRPO; experiment tracking in MLflow (self-hostable) or Weights & Biases |
| Dataset store | Versioned exports from Postgres to Parquet in **S3-compatible object storage** (the cluster's own store or the provider's S3/GCS/Blob equivalent), with DVC or bucket versioning; one manifest per training run |
| Serving | **vLLM** with **multi-LoRA**: one base model, adapters per task and subject family loaded together. FP8 or AWQ 4-bit quantisation for cost |
| Hosting | Start with a **managed GPU inference endpoint** in an Indian region (data residency), allowed as long as it serves a standard OpenAI-compatible or vLLM API so it can be swapped. At Stage C scale, move to a **GPU node pool on the chosen Kubernetes cluster** (managed or self-managed), using the same Helm charts (matches the TDD §3 trigger) |
| Gateway | `llm_gateway` gets a `SelfHostedClient` behind the same `LLMClient` interface; routing per task stays in config |

> GPU memory figures are rule-of-thumb estimates. Validate them with a short dry run before booking capacity.

---

## 9. Risks Specific to Fine-Tuning

| Risk | Mitigation |
|---|---|
| Provider terms violation (training on Claude outputs) | Default to SME and permissive-teacher data; legal sign-off before any exception |
| Copyright in training data (textbooks, coaching material, PYQs) | Licence gate on every row (§3.4); no continued pre-training on books |
| Reward hacking in GRPO | Multiple rewards, length penalty, manual inspection of samples each run, critic + SME sampling after training |
| DPO instability / regression | Few epochs, per-epoch eval, early stopping (as seen in the LookAlike results) |
| Benchmark contamination misleading us | Frozen private golden set is the only go/no-go gate |
| Fast-moving model landscape | Standardise on one base per year; re-run §5.4 only when a new base shows a large gain on our own eval |
| Teacher-model data handling (provider region and terms) | Use providers with acceptable terms and regions; no student PII ever sent to teachers |

---

## 10. Next Actions

1. Add `training_export` views and the provenance/licence columns (§3.4) to the data model in slice S2, so data collection starts with the first generated item.
2. Make sure the review console stores **pre-edit and post-edit versions** of every SME edit (the most valuable D6 source), and records template approvals (D10).
3. Include in the pre-ingestion legal opinion (BRD §10.1): (a) Anthropic Commercial Terms for our fine-tuning plan, (b) teacher-model licences, (c) training rights for licensed content.
4. After public launch, run the zero-shot base-model comparison (§5.4) on Qwen3.6-27B, Gemma 4 31B and Sarvam 30B.

---

## Sources

- Anthropic Commercial Terms (Use Restrictions): https://www.anthropic.com/legal/commercial-terms
- Qwen3.6-35B-A3B model card (Apache 2.0): https://huggingface.co/Qwen/Qwen3.6-35B-A3B/raw/main/README.md
- Qwen overview: https://en.wikipedia.org/wiki/Qwen
- Gemma 4 announcement (Google): https://blog.google/innovation-and-ai/technology/developers-tools/gemma-4/
- Gemma 4 licence change: https://the-decoder.com/googles-gemma-4-is-now-available-with-apache-2-0-licensing-for-the-first-time/ ; https://www.theregister.com/2026/04/02/googles_gemma_4_open_weights/
- DeepSeek V4 (MIT): https://lilting.ch/en/articles/deepseek-v4-preview-1m-context-csa-hca-moe ; https://aiweekly.co/alerts/deepseek-v4-pro-exits-preview-with-mit-licensed-17t-weights
- GLM-5 (MIT): https://the-decoder.com/chinese-ai-lab-zhipu-releases-glm-5-under-mit-license-claims-parity-with-top-western-models/ ; https://rits.shanghai.nyu.edu/ai/glm-5-zhipu-ai-ships-a-744b-open-weight-frontier-model/
- Sarvam 30B / 105B: https://www.drishtiias.com/daily-updates/daily-news-analysis/sarvam-30b-and-sarvam-105b/print_manually ; https://inc42.com/features/sarvam-ai-open-source-bet-faces-early-adoption-hurdles/
- Open-weight math rankings (secondary, inconsistent): https://benchlm.ai/math ; https://www.siliconflow.com/articles/en/best-open-source-LLM-for-math
- JEEBench: https://github.com/dair-iitd/jeebench ; https://arxiv.org/abs/2305.15074v3 ; https://huggingface.co/datasets/daman1209arora/jeebench/raw/main/README.md
- JEE/NEET benchmark datasets: https://huggingface.co/datasets/Reja1/jee-neet-benchmark ; https://huggingface.co/datasets/Nalandadata/NalandaJEENEETBench-sample
- Distractor generation research: https://arxiv.org/abs/2505.01903 (LookAlike) ; https://arxiv.org/abs/2501.13125v2 (student choice prediction) ; https://aclanthology.org/2024.bea-1.19.pdf (overgenerate-and-rank)
- GRPO/RLVR tooling: https://unsloth.ai/docs/get-started/reinforcement-learning-rl-guide ; https://towardsdatascience.com/how-grpo-trains-small-language-models-with-verifiable-rewards/ ; https://blog.nilenso.com/blog/2026/01/28/reinforcement-learning-with-grpo/
