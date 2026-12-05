# CLAUDE.md

Project **Залчиња**: an evaluation pipeline for the WIMID dataset (wrist IMU, 11 participants, 159 meals).
The pipeline itself is defined in `wimid_pipeline_plan.md`. The dataset is described in `README.md`.

## Rule 1: one folder per plan step

Each step (stage or gate) in a plan gets its own folder under `steps/`, named `NN_<short_slug>` with the plan's stage number.
For `wimid_pipeline_plan.md` these are:

```text
steps/
├── 01_preprocessing/
├── 01g_gate1_data_qc/
├── 02_calibration/
├── 03_derived_tables/
├── 04_rq2_signal/
├── 05_rq1_utensil/
├── 06_rq3_slowing/
└── 07_robustness/
```

The research questions are RQ1 (utensil effect), RQ2 (signal signature) and RQ3 (within-meal slowing). Steps are numbered in run order, so RQ2 (step 04) runs before RQ1 (step 05).
Shared file names, columns and function contracts between steps are fixed in `steps/INTERFACES.md`.

Each step folder has this layout:

```text
steps/NN_<slug>/
├── STEP.md          # what the step does, plus its status and decisions (see below)
├── research/        # one .md file per research topic (see Rule 2)
├── <notebook>       # the step's notebook or Rmd, e.g. 02_calibration.ipynb
└── outputs/         # anything this step writes: tables, figures, json, reports
```

- Create the folder and its `STEP.md` **before** writing any code for that step.
- A step reads only from `WIMID/`, `wimid_preprocessed/` or earlier steps' `outputs/`, and writes only to its own folder. Never write into another step's folder.
- Files the plan names (such as `rq1_count_decisions.json`, `config_frozen.json`, `results/rq2/...`) go in that step's `outputs/`. Shared files the plan puts in `config/` (`config.json`, `config_frozen.json`) can stay in `config/`, but the step that writes them must say so in its `STEP.md`.
- If a step is split into sub-steps or a new feature is added to a plan, it gets its own folder too (e.g. `04a_rq2_classifier/`), and the plan is updated to list it.
- Do not move the existing `wimid_preprocessing.ipynb` or `wimid_preprocessed/` without asking. `steps/01_preprocessing/STEP.md` points to them instead.

### STEP.md template

```markdown
# Step NN: <name>

**Plan section:** wimid_pipeline_plan.md §<n>
**Status:** not started | in progress | blocked | done
**Inputs:** <files, with paths>
**Outputs:** <files in outputs/>

## Goal
<one paragraph, from the plan>

## Checks / gate criteria
- [ ] <check from the plan> — result: <value>

## Decisions and deviations
- YYYY-MM-DD: <decision or deviation from the plan>, because <reason>. Research: research/<topic>.md

## Research
- [<topic>](research/<topic>.md) — <one-line conclusion>
```

Keep the status, the check results and the decisions log up to date as work progresses.
Every deviation from the plan or from `config_frozen.json` must also be listed in `steps/07_robustness/STEP.md` (the plan's deviations log).

## Rule 2: research is documented in its own .md file

Any research done for the project goes into its **own Markdown file**, never only into chat, code comments or notebook cells.
"Research" covers: literature and method lookups, statistical method choices, library/API behaviour, dataset questions, and exploratory investigations whose result drives a decision.

- **Location:** `steps/NN_<slug>/research/<topic>.md` for research that belongs to a step. Research that spans several steps goes in `research/<topic>.md` at the project root, and each affected `STEP.md` links to it.
- **One topic per file.** Use a lowercase kebab-case name, e.g. `peak-prominence-grid.md` or `nb-glmm-offset.md`. Add to an existing file on the same topic rather than starting a duplicate.
- **File structure:**

  ```markdown
  # <Question being researched>

  **Date:** YYYY-MM-DD · **Step:** NN_<slug> · **Status:** open | answered

  ## Question
  <what needs to be decided and why>

  ## Findings
  <the facts, each with its source>

  ## Conclusion / decision
  <the answer, and what it changes in the step>

  ## Sources
  - <author, title, year, DOI/URL>, or <package docs + version>
  ```

- Prefer primary sources (papers, official package docs, the WIMID README/Zenodo record). Cite every factual claim. Mark anything unverified as such.
- Once research is done, link it from the step's `STEP.md` and record the resulting decision in that step's decisions log.
- `wimid_research_details.md` (the hypotheses and model specifications the plan refers to) is the project-wide research spec. Per-topic research files expand on it and do not replace it.

## Other project rules

- **Never read CSV files directly.** Do not open any `.csv` file (IMU files, `food_diary.csv`, the QC CSVs or any step output) with the Read tool, `cat`, `head`, `tail`, `less`, `type` or `Get-Content`. The IMU files are very large and would flood the context. To inspect one, run a short Python script with pandas (from `.venv/`) that prints only what is needed: `shape`, `dtypes`, `describe()`, value counts, or at most `head(10)`. For large files, use `nrows=` or `usecols=` so the whole file isn't loaded. The same applies to `.parquet` files.
- `WIMID/` and `WIMID.zip` are raw data and read-only. Never modify them.
- Python dependencies: `requirements.txt` (venv in `.venv/`). R dependencies: `renv.lock`.
- Set a seed at the top of each step and write it to that step's outputs.
- Notebooks must run top to bottom in a clean kernel.
- Data licence is CC BY 4.0: cite the WIMID Zenodo record and Stankoski et al. (2021, *Sensors*).
