# Verification report: CALIBER Wave 2 (+ Wave 2.1 pooled)

- **Date:** 2026-12-01
- **Notebooks verified:** `6 - Data Analysis/2- Wave 2/CALIBER_Wave2_1_Cleaning.ipynb`, `CALIBER_Wave2_2_Analysis.ipynb` (+ `CALIBER_Wave2_2_Analysis.R`), `CALIBER_Wave1_vs_Wave2_Comparison.ipynb`; plus `answer_level_metrics.py` (exploratory) and the Google Sheet "Proposed changes - answers", columns S:AF
- **Originals compared against:** `Results/` from Olga's run of 1 Dec 2026, 10:37 (no git commit; the folder is not under version control)
- **Method file:** `4 - Methods and data/AIA_CALIBER_Technical_Method-2.txt` (validation section) and `4 - Methods and data/1 - Wave 1/CALIBER_Validation_Methods_Detailed.md`
- **Text checked against:** none yet (the results doc is the next step): step 5 limited to the sheet columns
- **Environment of the re-run:** separate workspace, Python 3.12, pandas 3.1, R 4.4.3, irr 0.84.1 (0.85 fails, see Problem 1), dplyr 1.2.1, tidyr 1.3.2, rpy2; independent checks in Python with the `krippendorff` package

## Summary

| Status | Count |
|--------|-------|
| OK | 19 |
| Problem | 5 |
| Not possible to check | 2 |

**Most important finding:** every reported number reproduces, from a fresh run and from an independent recount of the raw Qualtrics exports; the gaps in the sheet are design (random allocation) and exclusions, not lost data.

**Verdict:** to be given by Olga.

## 1. Reproducibility

| # | Check | Status | Evidence |
|---|-------|--------|----------|
| 1.1 | Original execution counts in order | OK | Cleaning [1..10], Comparison [1..8] in order. Analysis notebook saved with outputs cleared (no counts to check). |
| 1.2 | Restart and run all on a copy: no errors | OK (with pinned irr) | All three run top to bottom on a copy with irr 0.84.1. With irr 0.85, cell 3.6 (Self-reference) fails, see Problem 1. |
| 1.3 | Re-run outputs identical to the originals | OK | 33 result CSVs: 27 byte-identical, 6 identical values (floating-point differences below 1e-13, or TRUE/FALSE written differently). Comparison: 4 identical; `T1_confusions_W1_vs_W2.csv` differs only in the order of two rows tied at 15.4%. |
| 1.4 | Environment recorded (Python and R) | Problem | `environment.yml` lists packages without versions; the re-run shows the result depends on the irr version (Problem 1). |
| 1.5 | Seeds set for every random step | OK | No random step in the analysis. |
| 1.6 | Relative paths only | OK | Paths built from the notebook folder; Wave 1 read from `1 - Wave 1/Results Pass 2`. |
| 1.7 | Starts from raw data; raw data unchanged | OK | Cleaning reads the Qualtrics exports in `Data/`; MD5 of the 6 raw files unchanged by the run. |

## 2. Data handling

| # | Check | Status | Evidence |
|---|-------|--------|----------|
| 2.1 | N after loading, each exclusion | OK | Recomputed from the raw exports without the cleaning code. Task 2: 14 Wave 2 raters, 4 excluded by the 80% attention rule (attention 0%, 17%, 50%, 67%), 10 kept; Wave 2.1: 5 raters, all 5/5, kept. 2020 ratings kept = 1900 (18 behaviors) + 120 (Self-reference). Task 1: 16 raters, 13 kept (3/3 attention checks, finished), 650 ratings, 92 items, 0 unresolved answers. All match the analysis files. |
| 2.2 | Duplicated or dropped IDs | OK | Same rater IDs in the raw recount and in `T1_long_analysis.csv` / `T2_long_analysis.csv`; Wave 2 and 2.1 panels share no ID (assert in cleaning). |
| 2.3 | Scoring | OK | Task 1 answer `${lm://Field/N}` resolved through the item tables (Choice N-3); Task 2 `Level N` parsed; Self-reference Level 1-4 = A-D. |
| 2.4 | Responses without ratings | OK (explained) | 77 of 540 level responses have no Task 2 rating: 49 were never drawn (each Wave 2 rater saw the 90 common items plus a random draw: 150 answered items per rater, 401 of 450 survey columns answered by anyone), 28 were seen only by the 4 excluded raters. Task 1 used only the Level 4 responses (generate_t1_csvs.py, LEVEL = 4). |
| 2.5 | Group labels | OK | 18 behaviors, 6 contexts, levels 1-5; item ID to Answer_ID mapping checked row by row against the sheet. |
| 2.6 | Python to R handovers | OK | The R cells read the same long CSVs; row counts and per-item values identical to the Python recount. |

## 3. Statistics vs method file

| Analysis | Planned (method file) | Implemented | Match | Notes |
|----|----------------------|--------------------|-------|-------|
| Task 1 agreement | Fleiss' kappa | Free-marginal kappa (chance 1/8) as headline, Fleiss' kappa printed | Deviation (known, open since 17 Nov) | 0.647 vs 0.672 |
| Task 1 recognition | Accuracy, F1 > 0.60 | Accuracy, precision, recall, F1 | OK | |
| Task 2 agreement | Ordinal Krippendorff's alpha, one panel | Ordinal alpha on the common set, two panels pooled with missing ratings | Deviation (new) | Wave 2 items rated by 10 raters, Wave 2.1 items by 5 others |
| Level functioning | Confusion, level usage, monotonicity | Same | OK | Monotonicity pools contexts (see Problem 5) |
| Decision rules and 75% gate | Not in the method file | Labelled EXPLORATORY in the cell titles | Deviation (known) | |
| Self-reference | Not in the method file | Nominal statistics, labelled EXPLORATORY | OK | |

## 4. Independent recomputation

| Result | Notebook value | Second route | Recomputed value | Status |
|--------|---------------|--------------|------------------|--------|
| Task 1 free-marginal kappa (36 items, 13 raters) | 0.647 | Python, from the long file | 0.647 (P_o 0.691) | OK |
| Task 1 Fleiss' kappa | 0.672 | Python | 0.672 | OK |
| Task 1 % correct | 79% | Python | 79.1% | OK |
| Task 2 pooled alpha (190 items, 15 raters) | 0.785 | Python `krippendorff` | 0.7846 | OK |
| Task 2 alpha Wave 2 / Wave 2.1 | 0.793 / 0.764 | Python `krippendorff` | 0.7933 / 0.7642 | OK |
| Per-behavior alpha, 4 new behaviors | e.g. 0.846, 0.828, 0.705, 0.645 | Python `krippendorff` | identical | OK |
| Per-behavior alpha, 14 original behaviors (5 items x 10 raters) | e.g. Flattery 0.886 | Python `krippendorff` | 0.003 to 0.006 higher (Flattery 0.888) | OK (library difference) |
| Per-behavior accuracy, precision, F1, max confusion, monotonicity, decisions | Decision matrix | Python, same rules | identical for all 18 | OK |
| Gate | 14/18 passed (10 proceed, 4 caution, 4 revise) | Python | 14/18 | OK |
| Sheet columns S:AF, 564 rows | | Recount from the raw exports | all values match (SD shown to 1 decimal in 37 cells that carry an older number format) | OK |

The per-behavior alpha difference is between implementations, not the code: irr's `kripp.alpha` and the Python package give 0.880 vs 0.883 for interval alpha on the same 5 x 10 matrix; the gap vanishes on the pooled set and changes no decision (closest behavior 0.67 vs threshold 0.60).

## 5. Reported numbers vs source (sheet "Proposed changes - answers")

- Columns S:AF: every value traced to `Results/Answer_level_metrics.csv` and recounted from the raw exports: OK.
- Column R (Olga's evidence notes): the Task 1 and Task 2 figures quoted in the notes match the pooled numbers, except the Reflective questioning sentence "alpha 0.51, Level 4 rated like Level 3", which is the Wave 2-only result (pooled: alpha 0.65, levels in order). Updated on 1 Dec with Olga's agreement, see below.

## Problems

1. [ATTENTION: analysis fails with irr 0.85 | `kappam.fleiss()` in cell 3.6 receives a tibble; irr 0.85 rejects it ("cannot xtfrm data frames"), 0.84.1 accepts it. Fix: pin `r-irr=0.84.1` in `environment.yml`, or pass `as.data.frame(sr_wide)`. Not applied.]
2. [ATTENTION: no versions in environment.yml | add versions (or an exported lock file) and print `sessionInfo()` / package versions at the end of the analysis notebook.]
3. [ATTENTION: ties hidden in "most confused" | 35 sheet cells (30 Task 2, 5 Task 1) showed one of two tied answers. Fixed on 1 Dec in `answer_level_metrics.py` and the sheet: ties are listed together.]
4. [ATTENTION: outdated evidence in column R | 20 Reflective questioning notes quoted the Wave 2-only alpha; 33 notes on the new behaviors in the Wave 2.1 contexts predated their ratings; 2 notes said "Not rated in Wave 2" imprecisely. Updated on 1 Dec (Olga's agreement), each cell shaded with a note giving the old wording.]
5. [ATTENTION: monotonicity pools contexts with uneven coverage | for the 14 original behaviors, many context x level cells have 1 to 4 raters or none (random allocation), so a behavior's mean per level mixes different responses. Emotional State Expression "non-monotonic" (Level 2 mean 3.05 above Level 3 mean 2.59) partly reflects which responses were drawn. State this when reporting; the per-prompt order in the sheet (column Z) is the finer view.]

## Deviations from the method file

- [ATTENTION: deviation from method file: Task 1 headline is the free-marginal kappa (chance 1/8), the method file says Fleiss' kappa | open since 2026-11-17]
- [ATTENTION: deviation from method file: Task 2 alpha computed across two rater panels with missing ratings | new with the Wave 2.1 pooling (decision 2026-12-01)]
- [ATTENTION: deviation from method file: decision thresholds, monotonicity rule and the 75% gate are not in the method file | labelled exploratory in the notebook]

## Decisions needed

1. [A VALIDER: pin irr 0.84.1 or change cell 3.6 (Problem 1)]
2. [A VALIDER: update the method file (kappa type, pooled panels, decision rules) or report these as deviations in the results doc]
3. [A VALIDER: overall verdict "ready to report" (Olga)]

## Not possible to check

- Whether the 49 never-drawn responses were meant to be shown (survey design intent): the Qualtrics flow is not in the export.
- Rater comments for Wave 2.1 in `Wave2_rater_comments.csv` (that file predates Wave 2.1); the comments in the sheet come from the analysis files, which do include them.

## Independent second look

Question for Olga (no separate session was run): "Does any reported result depend on a choice that the method file does not support?" Candidates: the free-marginal kappa headline, the pooled two-panel alpha, and the gate.
