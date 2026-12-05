# Залчиња: evaluation pipeline for the WIMID dataset

This project analyses **WIMID v1.0** (Wrist IMU Meals and Intakes Dataset): wrist-worn accelerometer and gyroscope recordings from 11 participants in free-living conditions, about 528 h in total, with 159 diary-logged meals, 75 of them with self-counted intakes. The dataset is described [below](#the-wimid-dataset).

The pipeline is defined in [`wimid_pipeline_plan.md`](wimid_pipeline_plan.md). The files, columns and function contracts shared between steps are fixed in [`steps/INTERFACES.md`](steps/INTERFACES.md). Working rules for the repo are in [`CLAUDE.md`](CLAUDE.md).

## Research questions

| RQ | Question | Primary outcome | Step |
|---|---|---|---|
| **RQ1** | How does the eating utensil (hand, fork, spoon, mixed) change the intake rate? | Diary intake count per meal, with meal duration as offset | `05_rq1_utensil` |
| **RQ2** | Which wrist-signal features separate eating from non-eating, and how well? | 15-s window features, eating vs non-eating sedentary | `04_rq2_signal` |
| **RQ3** | Does eating slow down within a meal? | Gesture rate and inter-gesture intervals across the meal | `06_rq3_slowing` |

The research questions were renumbered on 2026-12-05, when the scope was narrowed: RQ1–RQ3 were formerly RQ3, RQ4 and RQ6. The former RQ2 (diary reliability) and RQ5 (rate estimation) are out of scope. The parts of the former RQ2 that RQ1 needs, the missing-count model and the rounding check, now run as a first step inside RQ1.

## Pipeline

Steps are numbered in run order. RQ2 runs before RQ1 because its per-utensil detection recall feeds RQ1 and RQ3.

| Step | Folder / notebook | Language | What it does | Status |
|---|---|---|---|---|
| 01 | `wimid_preprocessing.ipynb` (docs in `steps/01_preprocessing/`) | Python | Raw IMU + diary → cleaned diary, 25 Hz streams, 15-s windows, gestures, per-meal signal summary | First pass done; trimmed to the new scope, rerun pending |
| 01g | `steps/01g_gate1_data_qc/` | Python | Gate 1 data QC (totals, clocks, units, label agreement, coverage); writes the exclusions table | Written, not run |
| 02 | `steps/02_calibration/` | Python | Calibration subset (2 participants); freezes thresholds into `config/config_frozen.json` | Written, not run |
| 03 | `steps/03_derived_tables/` | Python | Analysis tables: `meals_analysis`, `windows_analysis`, `gesture_intervals`, `bouts`, `rq3_bins` | Written, not run |
| 04 | `steps/04_rq2_signal/` | Python | RQ2: effect sizes, mixed models, PCA, leave-one-participant-out classifier, per-utensil recall | Written, not run |
| 05 | `steps/05_rq1_utensil/` | R | RQ1: count-quality step, then negative-binomial GLMMs, multiple imputation, bootstrap, brms | Written, not run |
| 06 | `steps/06_rq3_slowing/` | R | RQ3: phase GLMM, Kissileff fits, GAMM, hazard model, bout decomposition | Written, not run |
| 07 | `steps/07_robustness/` | R | Leave-one-participant-out refits, sensitivity grid, Holm / BH correction, final tables; central deviations log | Written, not run |

Each step folder holds a `STEP.md` (goal, checks, decisions and deviations), a `research/` folder with one Markdown file per method question, the notebook, and an `outputs/` folder. Every deviation from the plan is logged in [`steps/07_robustness/STEP.md`](steps/07_robustness/STEP.md).

## Repository layout

```text
.
├── README.md                    # this file
├── CLAUDE.md                    # working rules for the repo
├── wimid_pipeline_plan.md       # the pipeline plan
├── wimid_preprocessing.ipynb    # stage 01
├── requirements.txt             # Python dependencies
├── setup_r_env.R                # installs R packages (renv) and registers the R kernel
├── steps/
│   ├── INTERFACES.md            # contract between steps
│   └── 01_preprocessing/ … 07_robustness/
├── config/                      # config_frozen.json (written by step 02)
├── WIMID/                       # raw data, read-only (not in git)
└── wimid_preprocessed/          # stage 01 outputs (not in git)
```

`WIMID/`, `WIMID.zip`, `wimid_preprocessed/` and `.venv/` are excluded by `.gitignore`.

## Setup

**Data.** Download WIMID v1.0 from its Zenodo record and unzip it so the raw files sit at `WIMID/WIMID/data/` (`smartwatch_measurements/PXX/*.csv` and `food_diary/food_diary.csv`). The raw data is never modified.

**Python** (3.13 tested):

```bash
python -m venv .venv
.venv/Scripts/python -m pip install -r requirements.txt   # Windows; on Linux/macOS use .venv/bin/python
```

**R** (4.5 tested). The R steps are Jupyter notebooks that use the IRkernel. Run once from the project root:

```bash
"C:\Program Files\R\R-4.5.0\bin\Rscript.exe" setup_r_env.R
```

This installs the packages with `renv`, writes `renv.lock` and registers the `ir` kernel. `brms` also needs a C++ toolchain (Rtools on Windows).

## Running the pipeline

Run from the project root, in this order. Each notebook must run top to bottom in a clean kernel:

```bash
jupyter nbconvert --to notebook --execute --inplace <notebook>
```

1. `wimid_preprocessing.ipynb` (default config)
2. `steps/01g_gate1_data_qc/01g_gate1_data_qc.ipynb`
3. `steps/02_calibration/02_calibration.ipynb`
4. `wimid_preprocessing.ipynb` again, with the frozen values (manual step, see `steps/02_calibration/STEP.md`), then Gate 1 again
5. `steps/03_derived_tables/03_derived_tables.ipynb`
6. `steps/04_rq2_signal/04_rq2_signal.ipynb`
7. `steps/05_rq1_utensil/05_rq1_utensil.ipynb`
8. `steps/06_rq3_slowing/06_rq3_slowing.ipynb`
9. `steps/07_robustness/07_robustness.ipynb`

Long R notebooks may need `--ExecutePreprocessor.timeout=-1`. Every step after 02 stops if `config/config_frozen.json` does not match the hash recorded by step 02. Each step writes its seed and session info to its `outputs/`.

## Known issues

- `wimid_preprocessed/` was produced before the 2026-12-05 scope change and still contains columns the trimmed notebook no longer writes. Downstream steps select their columns explicitly, but stage 01 should be rerun.
- The raw diary's participant column is `Subject`, not `Subjects` as the dataset description below says. See `steps/01g_gate1_data_qc/research/diary-participant-column.md`.
- `wimid_research_details.md`, which the plan cites for the hypothesis and model specifications, does not exist yet. Model choices are documented in each step's `research/` folder, and the confirmatory tests are flagged in each step's headline table.

## Citation and licence

The data are released under CC BY 4.0. If you use this work, cite the WIMID dataset via its Zenodo record and the related publication:

- Stankoski, S., Jordan, M., Gjoreski, H., and Luštrek, M. "Smartwatch-Based Eating Detection: Data Selection for Machine Learning from Imbalanced Data with Imperfect Labels." *Sensors*, 2021.

---

## The WIMID dataset

*The text below is the dataset description from the WIMID v1.0 release (`WIMID/WIMID/README.md`).*

WIMID (Wrist IMU Meals and Intakes Dataset) is a dataset of wrist-worn inertial measurement unit (IMU) signals collected in free-living conditions during eating and non-eating activities. The dataset contains triaxial accelerometer and gyroscope measurements acquired from a smartwatch worn on the dominant hand, together with annotations related to meal occurrence, dietary intakes, and intake type.

Version: 1.0
Release date: 2026-01-14

The data were collected from 11 participants during their everyday lives and comprise approximately 528 hours of recordings, including 159 meals. For 75 meals, participants additionally reported the number of dietary intakes, enabling both intake-level and meal-level analysis. In this dataset, a dietary intake corresponds to a wrist gesture consisting of moving the hand toward the mouth, inserting food, and then moving the hand back. Intakes may be performed directly by hand or using a fork, spoon, or chopsticks. Liquid consumption is not regarded as eating.

The smartwatch was configured to record IMU data at a nominal sampling frequency of 100 Hz. However, the recordings were not always acquired at exactly this frequency.
For this reason, the recordings of each accelerometer and gyroscope axis were linearly interpolated to a fixed sampling frequency of 100 Hz. Subsequently, a median filter with a window size of 5 samples was applied to each axis in order to smooth the signals. The dataset provides IMU data preprocessed as described above.

WIMID builds on data collected and analyzed in earlier work. The dataset has since been extended, reorganized, and supplemented with updated documentation.

The data were collected by researchers at the Department of Intelligent Systems, Jožef Stefan Institute.

The WIMID dataset has the following structure:

```text
WIMID/
├── README.md
├── LICENSE.txt
└── data/
    ├── smartwatch_measurements/
    │   ├── P01/
    │   │   ├── <subject-specific IMU CSV files>
    │   │   └── ...
    │   ├── P02/
    │   │   ├── <subject-specific IMU CSV files>
    │   │   └── ...
    │   └── ...
    └── food_diary/
        └── food_diary.csv
```

### Smartwatch IMU measurements

IMU data are provided as CSV files organized by participant under `data/smartwatch_measurements/PXX/`. Each participant folder (P01, P02, …) contains CSV files with IMU measurements collected using a smartwatch.

**CSV columns (IMU files)**

- `Timestamp`: timestamp in milliseconds.
- `Acc_x`, `Acc_y`, `Acc_z`: triaxial accelerometer measurements expressed in gravitational units (g).
- `Gyro_x`, `Gyro_y`, `Gyro_z`: triaxial gyroscope angular velocity measurements expressed in degrees per second (deg/s).
- `Label`: binary indicator of eating activity: 1 = participant is eating, 0 = participant is not eating.

Timestamps are expressed in milliseconds and are aligned across accelerometer, gyroscope, and label signals.

### Food diary

Food diary information is provided in `data/food_diary/food_diary.csv`. This file contains self-reported meal and intake information for all participants.

**CSV columns (food_diary.csv)**

- `Subjects`: participant identifier (P01, P02, …). Identifiers correspond directly to folder names in `smartwatch_measurements`. *(The actual file header is `Subject`; see Known issues above.)*
- `Meal_start`: start time of a meal in milliseconds.
- `Meal_end`: end time of a meal in milliseconds.
- `Intake_count`: count of dietary intakes associated with the meal. If the subject did not count the intakes, the value is recorded as "/".
- `Intake_type`: type of dietary intake performed during the meal: H = hand, F = fork, S = spoon, Chopsticks = chopsticks. Combined notation (e.g. H-F) indicates that multiple intake types occurred during the meal. Use of a knife is omitted, since dietary intakes were not performed with a knife.

### Relationship between IMU labels and food diary

Participant identifiers (P01, P02, …) are consistent across IMU measurements and the food diary. `Meal_start` and `Meal_end` timestamps correspond to eating periods indicated by the `Label` column in IMU CSV files. Eating activity can thus be identified either directly from the `Label` column in IMU data or indirectly from meal intervals provided in `food_diary.csv`.

### Licence

This dataset is released under the Creative Commons Attribution 4.0 International (CC BY 4.0) license. See `WIMID/WIMID/LICENSE.txt` for full terms.
