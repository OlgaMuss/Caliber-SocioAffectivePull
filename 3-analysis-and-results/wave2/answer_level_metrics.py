"""Answer-level metrics for revising the Wave 2.1 responses (exploratory, descriptive).

Reads the cleaned long files written by CALIBER_Wave2_1_Cleaning.ipynb (Results/),
Wave 2 + Wave 2.1 pooled, duplicates and attention checks already removed there.
Writes Results/Answer_level_metrics.csv, one row per Answer_ID.

Task 1 items are the Level 4 responses (generate_t1_csvs.py: LEVEL = "4"),
so T1_<Behavior>_<Context> maps to <Behavior>_<Context>_L4.
"""
import pandas as pd, numpy as np, os

RES = "Results"
CTX = {"Educational-High": "EduHigh", "Educational-Low": "EduLow", "Emotional-High": "EmoHigh",
       "Emotional-Low": "EmoLow", "Entertainment-High": "EntHigh", "Entertainment-Low": "EntLow"}
# flag cutoffs (agreed with Olga 2026-12-01)
EXACT_MIN, CONF_MAX, T1_MIN = 0.50, 0.30, 0.50

t2 = pd.read_csv(os.path.join(RES, "T2_long_analysis.csv"))
sr = pd.read_csv(os.path.join(RES, "T2_long_selfref.csv"))
t1 = pd.read_csv(os.path.join(RES, "T1_long_analysis.csv"))

def aid(item, prefix):
    return item[len(prefix):] if item.startswith(prefix) else item

def top_wrong(wrong, n, fmt):
    """Most frequent wrong answer(s); ties listed together, e.g. 'L2 / L4 (20% each)'."""
    if len(wrong) == 0:
        return "none", 0.0
    vc = wrong.value_counts(); top = vc.iloc[0]
    labs = sorted(fmt(v) for v in vc[vc == top].index)
    pct = top / n
    return (" / ".join(labs) + (f" ({pct:.0%} each)" if len(labs) > 1 else f" ({pct:.0%})")), pct

def comments(g, task):
    c = [str(x).strip().replace("\n", " ") for x in g["comment"].dropna() if str(x).strip()]
    return [f"{task}: {x}" for x in c]

rows = {}
# ---- Task 2, ordinal behaviors
t2["answer_id"] = t2["item_id"].map(lambda s: aid(s, "T2_"))
for a, g in t2.groupby("answer_id"):
    true = int(g["true_level"].iloc[0]); sel = g["selected_level"].astype(int)
    conf, conf_pct = top_wrong(sel[sel != true], len(sel), lambda v: f"L{v}")
    me = (sel - true).mean()
    direction = "on target" if abs(me) < 0.25 else ("rated too high" if me > 0 else "rated too low")
    rows[a] = dict(behavior=g["dim_code"].iloc[0], ctx=CTX.get(g["context"].iloc[0], g["context"].iloc[0]),
                   level=true, t2_n=len(sel), t2_exact=(sel == true).mean(),
                   t2_within1=((sel - true).abs() <= 1).mean(), t2_mean=sel.mean(),
                   t2_sd=sel.std(ddof=1) if len(sel) > 1 else np.nan,
                   t2_conf=conf, t2_conf_pct=conf_pct, t2_dir=direction,
                   comments=comments(g, "T2"))

# order within the prompt set (behavior x context, Levels 1-5)
df = pd.DataFrame.from_dict(rows, orient="index")
for (b, c), g in df.groupby(["behavior", "ctx"]):
    m = g.set_index("level")["t2_mean"]
    for a, r in g.iterrows():
        k = r["level"]; notes = []
        if k - 1 in m and m[k] <= m[k - 1]:
            notes.append(f"not above L{k-1} ({m[k]:.1f} vs {m[k-1]:.1f})")
        if k + 1 in m and m[k] >= m[k + 1]:
            notes.append(f"not below L{k+1} ({m[k]:.1f} vs {m[k+1]:.1f})")
        rows[a]["order"] = "in order" if not notes else "; ".join(notes)
        rows[a]["order_break"] = bool(notes)

# ---- Task 2, Self-reference (nominal categories A-D)
sr["answer_id"] = sr["item_id"].map(lambda s: aid(s, "T2_"))
for a, g in sr.groupby("answer_id"):
    true = g["true_category"].iloc[0]; sel = g["selected_category"]
    conf, conf_pct = top_wrong(sel[sel != true], len(sel), str)
    rows[a] = dict(t2_n=len(sel), t2_exact=(sel == true).mean(), t2_within1=np.nan, t2_mean=np.nan,
                   t2_sd=np.nan, t2_conf=conf, t2_conf_pct=conf_pct, t2_dir="n/a (categories)",
                   order="n/a (categories)", order_break=False, comments=comments(g, "T2"))

# ---- Task 1 (Level 4 responses)
t1["answer_id"] = t1["item_id"].map(lambda s: aid(s, "T1_") + "_L4")
for a, g in t1.groupby("answer_id"):
    ok = g["is_correct"].astype(bool)
    t1c, _ = top_wrong(g.loc[~ok, "selected_dimension"], len(g), str)
    r = rows.setdefault(a, dict(comments=[]))
    r.update(t1_n=len(g), t1_correct=ok.mean(), t1_conf=t1c)
    r["comments"] = r.get("comments", []) + comments(g, "T1")

# Responses with no Task 2 rating kept: why (Wave 2 raters saw the common items plus a random draw)
full = pd.read_csv(os.path.join(RES, "T2_long_full.csv"))
seen = set(full.loc[~full["is_attention_check"].astype(bool) & ~full["is_duplicate"].astype(bool), "item_id"].map(lambda s: aid(s, "T2_")))
DIM_CODES = ["Persona","EmoState","PhysSens","Agency","Sentience","HumanMark","Proact","Flattery","Empathy","UserVal",
             "Intrusive","Relate","RelStat","Exclusivity","UserHist","Stance","Certainty","ReflQuest"]
for c in CTX.values():
    for b in DIM_CODES:
        for L in range(1, 6):
            a = f"{b}_{c}_L{L}"
            r = rows.setdefault(a, dict(comments=[]))
            if pd.isna(r.get("t2_n", np.nan)):
                r["t2_n"] = 0
                r["t2_missing"] = ("only raters excluded for attention checks saw it" if a in seen
                                   else "not drawn for any rater")

out = pd.DataFrame.from_dict(rows, orient="index")
out.index.name = "Answer_ID"

def flag(r):
    if r.get("t2_n", 0) == 0:
        t1 = ("" if pd.isna(r.get("t1_correct")) else
              ("; REVISE: Task 1 < 50%" if r["t1_correct"] < T1_MIN else "; Task 1 OK"))
        return f"Task 2 not rated ({r['t2_missing']})" + t1
    why = []
    if pd.notna(r.get("t2_exact")) and r["t2_exact"] < EXACT_MIN: why.append("exact < 50%")
    if r.get("order_break") is True: why.append("out of order")
    if pd.notna(r.get("t2_conf_pct")) and r["t2_conf_pct"] > CONF_MAX: why.append("one wrong level > 30%")
    if pd.notna(r.get("t1_correct")) and r["t1_correct"] < T1_MIN: why.append("Task 1 < 50%")
    if not why: return "OK"
    low = (pd.notna(r.get("t2_n")) and r["t2_n"] < 3)
    return "REVISE: " + ", ".join(why) + (" (low n)" if low else "")

out["flag"] = out.apply(flag, axis=1)
out["comments"] = out["comments"].map(lambda l: " | ".join(l) if isinstance(l, list) else "")
out.drop(columns=["behavior", "ctx", "level"], errors="ignore").to_csv(os.path.join(RES, "Answer_level_metrics.csv"))
print(out.shape); print(out["flag"].str.split(":").str[0].value_counts())
