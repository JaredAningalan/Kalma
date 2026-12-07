"""Shared loading, cleaning and scoring for the DASS-42 dataset.

Both notebooks use these functions so the data is cleaned the same way everywhere.
"""
import io
import re
import urllib.request
import zipfile
from pathlib import Path

import numpy as np
import pandas as pd

DATA = Path(__file__).parent / 'data'
RAW = DATA / 'dass_raw.csv'
CODEBOOK = DATA / 'codebook.txt'
URL = 'https://openpsychometrics.org/_rawdata/DASS_data_21.02.19.zip'

ITEMS = [f'Q{i}A' for i in range(1, 43)]
TIMES = [f'Q{i}E' for i in range(1, 43)]

# Official DASS-42 scale keys and severity cut-offs (upper bounds of Normal, Mild, Moderate, Severe)
SCALES = {
    'Depression': [3, 5, 10, 13, 16, 17, 21, 24, 26, 31, 34, 37, 38, 42],
    'Anxiety':    [2, 4, 7, 9, 15, 19, 20, 23, 25, 28, 30, 36, 40, 41],
    'Stress':     [1, 6, 8, 11, 12, 14, 18, 22, 27, 29, 32, 33, 35, 39],
}
CUTS = {'Depression': [9, 13, 20, 27], 'Anxiety': [7, 9, 14, 19], 'Stress': [14, 18, 25, 33]}
SEVERITY = ['Normal', 'Mild', 'Moderate', 'Severe', 'Extremely severe']
SCALE_OF = {q: s for s, qs in SCALES.items() for q in qs}

ASEAN = {'MY': 'Malaysia', 'PH': 'Philippines', 'ID': 'Indonesia', 'SG': 'Singapore', 'TH': 'Thailand',
         'VN': 'Vietnam', 'BN': 'Brunei', 'KH': 'Cambodia', 'LA': 'Laos', 'MM': 'Myanmar'}


def load_raw() -> pd.DataFrame:
    """Read the raw survey file, downloading it first if it isn't on disk."""
    if not RAW.exists():
        DATA.mkdir(exist_ok=True)
        z = zipfile.ZipFile(io.BytesIO(urllib.request.urlopen(URL).read()))
        RAW.write_bytes(z.read('DASS_data_21.02.19/data.csv'))
        if not CODEBOOK.exists():
            CODEBOOK.write_bytes(z.read('DASS_data_21.02.19/codebook.txt'))
    return pd.read_csv(RAW, sep='\t')


def clean(raw: pd.DataFrame):
    """Apply the four quality checks. Returns (clean dataframe, funnel table)."""
    steps = [('All responses', raw)]
    df = raw[(raw.VCL6 == 0) & (raw.VCL9 == 0) & (raw.VCL12 == 0)]; steps.append(('Passed fake-word check', df))
    df = df[df.age.between(13, 80)];                                 steps.append(('Plausible age (13–80)', df))
    df = df[df[TIMES].median(axis=1) >= 1000];                       steps.append(('Not speeding (≥1 s per item)', df))
    df = df[df[ITEMS].nunique(axis=1) > 1];                          steps.append(('Not straight-lining', df))
    funnel = pd.DataFrame({'step': [s for s, _ in steps], 'remaining': [len(d) for _, d in steps]})
    funnel['removed'] = (-funnel.remaining.diff()).fillna(0).astype(int)
    return df.copy(), funnel


def score(df: pd.DataFrame) -> pd.DataFrame:
    """Add scale scores, severity levels and helper columns."""
    ans = df[ITEMS] - 1
    for s, qs in SCALES.items():
        df[s] = ans[[f'Q{i}A' for i in qs]].sum(axis=1)
        df[s + '_level'] = pd.Categorical(pd.cut(df[s], [-1] + CUTS[s] + [42], labels=SEVERITY),
                                          categories=SEVERITY, ordered=True)
        df[s + '_high'] = df[s + '_level'].isin(['Severe', 'Extremely severe'])
    df['asean'] = df.country.isin(ASEAN)
    df['young'] = df.age <= 24
    return df


def item_text() -> dict:
    """Original wording of each DASS item, from the codebook."""
    text = {}
    for line in CODEBOOK.read_text(errors='replace').splitlines():
        m = re.match(r'^Q(\d+)\t(.+)$', line)
        if m:
            text[int(m.group(1))] = m.group(2).replace('&#39;', "'").replace('&quot;', '"').strip()
    return text


def load_clean():
    """Load, clean and score in one call."""
    df, funnel = clean(load_raw())
    return score(df), funnel
