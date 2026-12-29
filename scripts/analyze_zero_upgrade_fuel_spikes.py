"""Audit the retained Lv0 fuel baseline and the four diagnostic comparisons."""
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BASE = ROOT / "build/zero_upgrade_fuel_20261018/measurement"
OUT = ROOT / "build/fuel_spike_diagnosis_20261018"


def read(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def close(a, b):
    assert abs(a - b) < 1e-6, (a, b)


fuel = read(BASE / "fuel_measurements.json")["runs"]
human = read(BASE / "learning_none_all.json")["runs"]
assert len(fuel) == len(human) == 15
summary = []
for row, run in zip(fuel, human):
    assert row["success"] and not row["levels"] and not run["violations"]
    close(sum(row["by_phase"].values()), row["fuel_on_clear"])
    close(sum(row["by_equipment"].values()), row["fuel_on_clear"])
    capture = next(x for x in run["milestones"] if x["phase"] == 2)
    summary.append({
        "stage": row["stage"], "title": row["title"],
        "fuel": row["fuel_on_clear"], "recovery_fuel": row["by_phase"]["recovery"],
        "target_count": run["target_count"],
        "recovery_per_target": row["by_phase"]["recovery"] / run["target_count"],
        "recovery_seconds": capture["time"] - next(x["time"] for x in run["milestones"] if x["phase"] == 1),
        "equipment_cost": row["by_equipment"],
    })

comparisons = []
for case, count in [("baseline", 2), ("closer", 1), ("no_wind", 1)]:
    folder = OUT / case
    measured = read(folder / "fuel_measurements.json")["runs"]
    diag = read(folder / "fuel_diagnostics.json")["runs"]
    reports = next(read(p)["runs"] for p in folder.glob("learning_none_*.json"))
    assert len(measured) == len(diag) == len(reports) == count
    for row, telemetry, run in zip(measured, diag, reports):
        assert row["success"] and not row["levels"] and not run["violations"]
        assert row["conservation_ok"] and row["request_sum_ok"] and row["hull"] == 100
        assert not read(folder / f"input_sync_stage{row['stage'] - 1}.json")["disagreements"]
        original = fuel[row["stage"] - 1]
        if case == "baseline":
            close(original["fuel_on_clear"], row["fuel_on_clear"])
            close(original["seconds"], row["seconds"])
        captures = []
        for sample in telemetry["samples"]:
            for i, body in enumerate(sample["bodies"]):
                if body["recovered"] and not any(c["target"] == i for c in captures):
                    captures.append({"target": i, "time": sample["time"], "fuel_used": sample["fuel_used"]})
        first_cost = captures[0]["fuel_used"] - row["by_phase"]["entry"]
        comparisons.append({
            "case": case, "stage": row["stage"], "fuel": row["fuel_on_clear"],
            "seconds": row["seconds"], "fuel_delta": row["fuel_on_clear"] - original["fuel_on_clear"],
            "seconds_delta": row["seconds"] - original["seconds"],
            "first_target_recovery_cost": first_cost,
            "second_target_recovery_cost": row["by_phase"]["recovery"] - first_cost,
            "captures_before_escape": captures,
        })

previous = read(ROOT / "build/zero_upgrade_fuel_20261018/final_source.json")
changed = [row["path"] for row in previous
           if hashlib.sha256((ROOT / row["path"]).read_bytes()).hexdigest() != row["sha256"]]
assert not changed, changed
result = {"baseline": summary, "comparisons": comparisons,
          "checked_previous_file_count": len(previous), "changed_previous_files": changed,
          "scope": "one seed, first-learning Lv0 policy; diagnostic ablations are not balance changes"}
(OUT / "analysis.json").write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding="utf-8")
for row in comparisons:
    print(row["case"], row["stage"], f"fuel={row['fuel']:.2f}",
          f"delta={row['fuel_delta']:.2f}", f"seconds={row['seconds']:.2f}",
          f"cargo_costs={row['first_target_recovery_cost']:.2f}/{row['second_target_recovery_cost']:.2f}")
print(f"DIAGNOSIS_AUDIT: PASS; four clears; {len(previous)} existing files unchanged")
