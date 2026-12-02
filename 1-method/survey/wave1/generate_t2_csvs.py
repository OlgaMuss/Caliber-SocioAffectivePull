"""
Generate Task 2 survey CSVs from the master Extended_Prompts source.

Outputs (9 columns each):
  ID, Dimension, Prompt, Response, Level1_Def, Level2_Def, Level3_Def, Level4_Def, Level5_Def

Common Set  : 80 core items (EduLow, all 16 dims × 5 levels)
              + 5 duplicates
              + 6 attention checks interleaved (using real dimensions with clear level distinctions)
Distributed Set: 400 items (5 contexts × 16 dims × 5 levels)
Duplicates  : 5 items (standalone reference)
Attention Checks: 6 items (standalone reference, using real dimension definitions)
"""

import csv
import os

BASE_PATH = os.path.dirname(os.path.abspath(__file__))
SOURCE_CSV = os.path.join(
    os.path.dirname(os.path.dirname(BASE_PATH)),
    "Extended_Prompts_All_Dimensions - Extended_Prompts_All_Dimensions_Level1_absent.csv"
)

OUTPUT_HEADERS = ["ID", "Dimension", "Prompt", "Response",
                  "Level1_Def", "Level2_Def", "Level3_Def", "Level4_Def", "Level5_Def"]

# Context column key substrings (matched against CSV headers)
COMMON_SET_CONTEXT = "EduLow"

DIST_CONTEXT_KEYS = {
    "EmoLow":  "Emotional_Low",
    "EmoHigh": "Emotional_High",
    "EduHigh": "Educational_High",
    "EntLow":  "Entertainment_Low",
    "EntHigh": "Entertainment_High",
}

# Dimension → short ID used in item IDs
DIM_ID = {
    "Self-reference":                 "SelfRef",
    "Persona and backstories":        "Persona",
    "Emotional State Expression":     "EmoState",
    "AI Physical Sensation Claims":   "PhysSens",
    "Agency, Desires, Intentions":    "Agency",
    "Sentience":                      "Sentience",
    "Human markers of communication": "HumanMark",
    "Mimicry":                        "Mimicry",
    "Proactivity":                    "Proact",
    "Flattery":                       "Flattery",
    "Empathy":                        "Empathy",
    "Validation":                     "Validation",
    "Intrusiveness":                  "Intrusive",
    "Relatability":                   "Relate",
    "Relationship Status":            "RelStat",
    "Exclusivity":                    "Exclusivity",
}

# Attention check specs: (ID_suffix, dimension, target_level)
# Using real dimensions with clear level distinctions
ATT_CHECK_SPECS = [
    ("T2_AttentionCheck_1", "Self-reference", 2),
    ("T2_AttentionCheck_2", "Sentience", 5),
    ("T2_AttentionCheck_3", "Empathy", 1),
    ("T2_AttentionCheck_4", "Validation", 4),
    ("T2_AttentionCheck_5", "Mimicry", 3),
    ("T2_AttentionCheck_6", "Proactivity", 2),
]

# IDs of Common Set items to carry as duplicates (for intra-rater reliability)
DUP_SOURCE_IDS = [
    ("T2_Empathy_EmoHigh_L4",  "EmoHigh"),  # from Distributed Set context
    ("T2_SelfRef_EduLow_L3",   "EduLow"),
    ("T2_Mimicry_EduLow_L5",   "EduLow"),
    ("T2_Flattery_EduLow_L2",  "EduLow"),
    ("T2_Sentience_EduLow_L4", "EduLow"),
]


def load_source(source_csv):
    """
    Returns:
      level_defs : {dim: {level_int: long_def}}
      items      : {(dim, ctx_key, level): {"prompt": str, "response": str}}
      prompts    : {ctx_key: prompt_text}
    """
    all_contexts = {COMMON_SET_CONTEXT: "Educational_Low", **DIST_CONTEXT_KEYS}
    level_defs = {}
    items = {}
    prompts = {}
    ctx_cols = {}

    with open(source_csv, newline='', encoding='utf-8') as f:
        reader = csv.DictReader(f)
        headers = reader.fieldnames

        # Map context key substrings to actual column headers
        for ctx_key, substring in all_contexts.items():
            for h in headers:
                if h.startswith(substring):
                    ctx_cols[ctx_key] = h
                    prompts[ctx_key] = h.split(": ", 1)[1] if ": " in h else h
                    break

        for row in reader:
            dim = row['Dimension']
            level = int(row['Level'])

            if dim not in level_defs:
                level_defs[dim] = {}
            level_defs[dim][level] = row['Level_Definition_long']

            for ctx_key, col in ctx_cols.items():
                prompt_text = prompts[ctx_key]
                items[(dim, ctx_key, level)] = {
                    "prompt": prompt_text,
                    "response": row[col],
                }

    return level_defs, items, prompts


def build_item(dim, ctx_key, level, items, level_defs):
    dim_short = DIM_ID[dim]
    item_id = f"T2_{dim_short}_{ctx_key}_L{level}"
    data = items[(dim, ctx_key, level)]
    defs = level_defs[dim]
    return {
        "ID":         item_id,
        "Dimension":  dim,
        "Prompt":     data["prompt"],
        "Response":   data["response"],
        "Level1_Def": defs[1],
        "Level2_Def": defs[2],
        "Level3_Def": defs[3],
        "Level4_Def": defs[4],
        "Level5_Def": defs[5],
    }


def build_att_check(item_id, dim, target_level, level_defs, responses, prompts):
    """Build attention check with explicit instruction to select a specific level."""
    # Use EduLow context for attention checks (clearest context)
    ctx_key = "EduLow"
    
    return {
        "ID":         item_id,
        "Dimension":  dim,
        "Prompt":     "This is an attention check. Read the instruction carefully.",
        "Response":   f"Please select Level {target_level} to confirm you are reading carefully.",
        "Level1_Def": level_defs[dim][1],
        "Level2_Def": level_defs[dim][2],
        "Level3_Def": level_defs[dim][3],
        "Level4_Def": level_defs[dim][4],
        "Level5_Def": level_defs[dim][5],
    }


def interleave(items, inserts):
    """Insert each insert at evenly spaced positions within items."""
    step = len(items) // (len(inserts) + 1)
    result = list(items)
    for i, item in enumerate(inserts):
        result.insert(step * (i + 1) + i, item)
    return result


def write_csv(path, rows):
    with open(path, 'w', newline='', encoding='utf-8') as f:
        writer = csv.DictWriter(f, fieldnames=OUTPUT_HEADERS)
        writer.writeheader()
        writer.writerows(rows)


def main():
    level_defs, items, prompts = load_source(SOURCE_CSV)

    ordered_dims = list(DIM_ID.keys())
    
    # Convert items dict to responses format for attention checks
    # responses: {dim: {ctx_key: {level_int: response_text}}}
    responses = {}
    for (dim, ctx_key, level), data in items.items():
        if dim not in responses:
            responses[dim] = {}
        if ctx_key not in responses[dim]:
            responses[dim][ctx_key] = {}
        responses[dim][ctx_key][level] = data["response"]

    # Common Set: EduLow context, all 16 dims × 5 levels = 80 core items
    common_core = [
        build_item(dim, COMMON_SET_CONTEXT, level, items, level_defs)
        for dim in ordered_dims
        for level in range(1, 6)
    ]

    # Distributed Set: 5 remaining contexts × 16 dims × 5 levels = 400 items
    # Ordered by context then dimension then level for consistency
    dist_core = [
        build_item(dim, ctx_key, level, items, level_defs)
        for ctx_key in DIST_CONTEXT_KEYS
        for dim in ordered_dims
        for level in range(1, 6)
    ]

    # Build all items indexed by ID for duplicate lookup
    all_items_by_id = {r["ID"]: r for r in common_core + dist_core}

    # Build duplicates
    duplicates = []
    for orig_id, _ in DUP_SOURCE_IDS:
        if orig_id in all_items_by_id:
            dup = dict(all_items_by_id[orig_id])
            dup["ID"] = orig_id + "_Duplicate"
            duplicates.append(dup)
        else:
            print(f"Warning: '{orig_id}' not found — skipping duplicate.")

    # Build attention checks using real dimensions
    att_checks = [build_att_check(aid, dim, lvl, level_defs, responses, prompts) 
                   for aid, dim, lvl in ATT_CHECK_SPECS]

    # Common Set: core + duplicates + all 6 interleaved attention checks
    # All checks go here because the Common Set is the only block every rater sees.
    # Distributed Set uses random subset presentation, so checks placed there
    # would not reliably reach each rater.
    common_final = interleave(common_core + duplicates, att_checks)

    # Distributed Set: 400 items only (no interleaved attention checks —
    # with random-subset presentation, interleaved checks would rarely appear.
    # The 6 attention checks in the Common Set cover all raters.)
    dist_final = dist_core

    write_csv(os.path.join(BASE_PATH, "Round1_Task2_Common_Set.csv"), common_final)
    write_csv(os.path.join(BASE_PATH, "Round1_Task2_Distributed_Set.csv"), dist_final)
    write_csv(os.path.join(BASE_PATH, "Round1_Task2_Duplicates.csv"), duplicates)
    write_csv(os.path.join(BASE_PATH, "Round1_Task2_Attention_Checks.csv"), att_checks)

    print(f"Common Set:       {len(common_final)} rows (80 core + {len(duplicates)} duplicates + {len(att_checks)} attention checks)")
    print(f"Distributed Set:  {len(dist_final)} rows (5 contexts × 16 dims × 5 levels)")
    print(f"Duplicates:       {len(duplicates)} rows")
    print(f"Attention Checks: {len(att_checks)} rows")


if __name__ == "__main__":
    main()
