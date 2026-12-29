"""Arithmetic budgeting for the proposed unlock economy, not a gameplay test."""
import json
from decimal import Decimal, ROUND_HALF_UP
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "docs/upgrade_pricing_design_v1.json"
OUTPUT = ROOT / "build/upgrade_pricing_design_20261014"

def rounded(value):
    return int(Decimal(str(value)).quantize(Decimal("1"), rounding=ROUND_HALF_UP))

def available_cap(design, item, stage):
    cap = max(m["cap"] for m in design["global_caps"] if stage >= m["example_after_stage"])
    unlock = item["unlock_after_example_stage"]
    if stage < unlock: return 0
    if item["equipment"] in ["local_up", "cw", "ccw", "ship"]: return cap
    # Numeric stages here are only the provisional training sequence for budgeting.
    qualification_cap = min(5, stage - unlock + 1)
    return min(cap, qualification_cap)

def simulate(design, quality, count):
    levels, balance, earned, spent, rows, missed = {}, 0, 0, 0, [], []
    for stage in design["example_stages"]:
        income = rounded(Decimal(stage["quote"]) * Decimal("0.85") * Decimal(str(quality))) + stage["first_bonus"]
        before = balance
        balance += income; earned += income
        purchases = []
        for id in [stage["primary"], stage["secondary"]][:count]:
            item = design["items"][id]
            current = levels.get(id, 0)
            cap = available_cap(design, item, stage["stage"])
            assert current < cap, (stage["stage"], id, current, cap)
            price = item["prices"][current]
            bought = balance >= price
            if bought:
                balance -= price; spent += price; levels[id] = current + 1
            else:
                missed.append({"stage": stage["stage"], "item": id, "price": price, "balance": balance})
            purchases.append({"id":id,"level_before":current,"target_level":current+1,"cap":cap,"price":price,"bought":bought})
        assert balance >= 0 and balance + spent == earned
        rows.append({"stage":stage["stage"],"balance_before":before,"income":income,
            "purchases":purchases,"balance_after":balance})
    return {"quality":quality,"purchases_per_clear":count,"planned":len(rows)*count,
        "bought":sum(levels.values()),"missed":missed,"income":earned,"spent":spent,
        "ending_balance":balance,"levels":levels,"rows":rows}

def main():
    design = json.loads(DATA.read_text(encoding="utf8"))
    assert design["status"] == "design_only_not_loaded_by_game"
    assert design["global_installed_level_surcharge"] == 0
    for item in design["items"].values():
        assert len(item["prices"]) == 5 and all(a < b for a,b in zip(item["prices"],item["prices"][1:]))
    # New effect units map every old level to exactly the same multiplier.
    for old, new in design["legacy_level_map"].items():
        old = int(old)
        if old: assert design["effect_units"][new-1] == old
    cases = [simulate(design,q,n) for q in design["quality_cases"] for n in [1,2]]
    assert all(not x["missed"] for x in cases if x["quality"] >= .8)
    # At lower payout, one recommended purchase per clear remains available.
    assert all(not any(not row["purchases"][0]["bought"] for row in x["rows"]) for x in cases)
    # Price independence is defined by fixed per-item tables; unrelated purchases and stage order do not enter the formula.
    assert len(design["items"]) * design["max_level"] == 100
    OUTPUT.mkdir(parents=True,exist_ok=True)
    result = {"kind":"arithmetic_design_budget_not_human_playtest","errors":[],
        "example_stages_including_tutorial":len(design["example_stages"]),"finite_upgrade_steps":100,
        "full_catalog_cost":sum(sum(x["prices"]) for x in design["items"].values()),
        "cases":cases}
    (OUTPUT/"budget.json").write_text(json.dumps(result,ensure_ascii=False,indent=2),encoding="utf8")
    for case in cases:
        print("quality",case["quality"],"plan",case["purchases_per_clear"],
            "bought",f'{case["bought"]}/{case["planned"]}',
            "earned",case["income"],"spent",case["spent"],"balance",case["ending_balance"],
            "misses",len(case["missed"]))
    print("Finite steps:",result["finite_upgrade_steps"],"full catalog cost:",result["full_catalog_cost"])

if __name__ == "__main__": main()
