# Kalma — data analysis (Data Science + AI project)

| File | What it is |
|---|---|
| `01_dass_eda.ipynb` | EDA on the DASS-42 dataset (Fundamentals of Data Science) |
| `charts/` | Storyboard-ready charts (PNG, 300 dpi) |
| `outputs/insights.json` | Headline numbers |
| `outputs/dass_clean_scores.csv` | Cleaned, scored data (no item-level answers) |

## Run it
```bash
uv venv --python 3.12 .venv
uv pip install --python .venv/bin/python pandas numpy matplotlib seaborn scikit-learn jupyter pyarrow
.venv/bin/jupyter lab 01_dass_eda.ipynb
```
The notebook downloads the raw data automatically if `data/dass_raw.csv` is missing.

**Source:** Open Source Psychometrics Project (2019), DASS-42 responses (https://openpsychometrics.org/_rawdata/). Questionnaire: Lovibond & Lovibond (1995).
