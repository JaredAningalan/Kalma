# Kalma — data analysis (Data Science + AI project)

| File | Course | What it is |
|---|---|---|
| `01_dass_eda.ipynb` | Fundamentals of Data Science | EDA on the DASS-42 dataset |
| `02_patterns_model.ipynb` | Artificial Intelligence | K-means experience patterns, card selection, classifier comparison, export for the app |
| `dass_utils.py` | both | Shared loading, cleaning and scoring |
| `charts/` | both | Storyboard-ready charts (PNG, 300 dpi); 01–09 EDA, 10–19 AI |
| `outputs/insights.json` | DS | Headline EDA numbers |
| `outputs/dass_clean_scores.csv` | DS | Cleaned, scored data (no item-level answers) |
| `outputs/kalma_patterns_model.json` | AI | The model the app uses (cards, weights, threshold, suggestions) |
| `outputs/kalma_patterns_parity_cases.json` | AI | Test cases so the Dart code can be checked against Python |

## Run it
```bash
uv venv --python 3.12 .venv
uv pip install --python .venv/bin/python pandas numpy matplotlib seaborn scikit-learn jupyter pyarrow
.venv/bin/jupyter lab
```
Run `01` then `02`. The raw data is downloaded automatically if `data/dass_raw.csv` is missing.

**Source:** Open Source Psychometrics Project (2019), DASS-42 responses (https://openpsychometrics.org/_rawdata/). Questionnaire: Lovibond & Lovibond (1995).
