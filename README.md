# CALIBER

CALIBER is a behavioural assessment framework for rating the socio-affective pull of conversational AI responses to adolescents (13 to 18). It describes AI behaviours on 5-level scales, grouped into cue families (anthropomorphic and other socio-affective cues), across three conversation contexts (educational, emotional, entertainment).

This repository holds the method, the stimulus dataset, the de-identified expert ratings and the validation analyses (Wave 1 and Wave 2).

## Contents

| Folder | What it holds |
|---|---|
| `1-method/` | Technical method (PDF), the 5-level framework, validation protocol, instructions for writing and rating answers, survey training texts, and the scripts that generated the survey item sets |
| `2-data/stimuli/` | Prompts and AI answers at each level, with behaviour definitions (Wave 1 and Wave 2, plus Wave 2.1 proposed changes) |
| `2-data/survey-sets/` | Item sets as loaded into the rating surveys (common set, distributed groups, duplicates, attention checks) |
| `2-data/ratings/` | De-identified expert ratings in long format. Task 1: identify the behaviour. Task 2: rate its level |
| `3-analysis-and-results/` | Cleaning and analysis notebooks (Python and R), result tables and figures, Wave 1 vs Wave 2 comparison, and the Wave 2 verification report |

## Data protection

- Raw survey exports are **not** included (they contain IP addresses, location and other metadata).
- Rater IDs are replaced with stable pseudonyms (`P001`, `P002`, ...), consistent across all files.
- Free-text rater comments are removed from all tables.

## Reproducing the analysis

The analysis notebooks and the R script run from the long-format ratings in `2-data/ratings/`. The cleaning notebooks document how those files were built from the raw exports, but cannot be re-run without them. Some scripts contain absolute paths from the original project folder; edit them to point at this repository.

Environment: see `environment.yml` / `requirements.txt`. Pin the R package `irr` to **0.84.1**: version 0.85 fails on the self-reference analysis (see `3-analysis-and-results/wave2/verification_report_2026-12-01.md`).

## Citation

To be added.

## License

- **Code** (`.py`, `.R`, `.ipynb`): [MIT License](LICENSE).
- **Data, method documents and figures** (everything in `1-method/` and `2-data/` that is not code, and the result tables and figures in `3-analysis-and-results/`): [Creative Commons Attribution 4.0 International (CC BY 4.0)](https://creativecommons.org/licenses/by/4.0/). See [LICENSE-DATA](LICENSE-DATA).

You may reuse and adapt the material, including commercially, as long as you credit the CALIBER authors and cite the work (see Citation).
