"""Read-only analysis of frozen campaign evidence and declared paid-loadout trials."""
from __future__ import annotations

import csv
import hashlib
import json
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[1]
OUTPUT = PROJECT / "build/stage_target_balance_review_20261023"
BASELINE = PROJECT / "build/stage_upgrade_targets_20261023/human/stage_targets"


def read(path: Path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def write(name: str, value):
    (OUTPUT / name).write_text(json.dumps(value, ensure_ascii=False, indent=2), encoding="utf-8")


def shipment_run(folder: Path):
    batches = [read(p) for p in folder.glob("*.json") if p.name.endswith(".json")]
    batches = [b for b in batches if isinstance(b, dict) and b.get("rules")]
    assert len(batches) == 1, (folder, "one rules-bearing result required")
    assert batches[0]["rules"] == "1.0"
    assert batches[0]["policy"] == "campaign_15_visible_roles_v5_transport_lift"
    return batches[0]["runs"]


def phase_time(run, phase):
    return next(x["time"] for x in run["milestones"] if x["phase"] == phase)


def metric(run, prep, telemetry):
    assert not run["violations"]
    return {
        "stage": prep["stage"] + 1,
        "success": run["success"],
        "seconds": run["seconds"],
        "briefing_seconds": run["briefing"]["seconds"],
        "total_seconds": run["total_model_seconds"],
        "recovery_seconds": phase_time(run, 2) - phase_time(run, 1),
        "first_capture": run["first_capture"],
        "fuel_used": telemetry["maximum_fuel"] - run["fuel"],
        "fuel_remaining_fraction": run["fuel"] / telemetry["maximum_fuel"],
        "hull": run["hull"],
        "min_cargo_condition": min(i["condition"] for i in prep["settlement"]["items"]),
        "reward": prep["reward"],
        "balance_before": prep["balance"],
        "balance_after": prep["balance_after_clear"],
        "invested": prep["invested"],
        "earned": prep["earned_total"],
        "levels": prep["levels"],
        "field_deployments": telemetry["field_deployments"],
        "field_contact_seconds": telemetry["field_contact_target_seconds"],
        "beam_fire_seconds": telemetry["beam_fire_seconds"],
    }


def csv_file(name, rows):
    with (OUTPUT / name).open("w", encoding="utf-8-sig", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)


def main():
    catalog = read(OUTPUT / "catalog.json")
    preserved = {}
    for filename in ["preservation_before.json", "baseline_manifest.json"]:
        manifest = read(OUTPUT / filename)
        changes = [path for path, digest in manifest.items()
                   if hashlib.sha256((PROJECT / path).read_bytes()).hexdigest() != digest]
        assert not changes, ("Evidence or production changed", changes)
        preserved[filename] = {"files": len(manifest), "changed": changes}

    baseline, raw = {}, {}
    for profile in ["learning", "deliberate"]:
        folder = BASELINE / profile
        runs = shipment_run(folder)
        entries = read(folder / "upgrade_checkpoints.json")["preparation"]
        telemetry = read(folder / "balance_telemetry.json")["runs"]
        assert len(runs) == len(entries) == len(telemetry) == 15
        assert all(not p["target_deficits"] for p in entries)
        rows = [metric(r, p, t) for r, p, t in zip(runs, entries, telemetry)]
        assert all(r["stage"] == i + 1 for i, r in enumerate(rows))
        for row in rows:
            assert row["levels"] == catalog["stages"][row["stage"] - 1]["targets"]
        baseline[profile] = rows
        raw[profile] = runs

    comparisons, replays, audits = [], [], []
    for suite in ["comparisons", "slow_diagnostic", "replay"]:
        declared = read(OUTPUT / suite / "declared_cases.json")
        for case in declared:
            folder = OUTPUT / suite / case["Name"]
            runs = shipment_run(folder)
            assert len(runs) == 1
            run = runs[0]
            entries = read(folder / "upgrade_checkpoints.json")["preparation"]
            assert len(entries) == 1
            prep = entries[0]
            telemetry = read(folder / "balance_telemetry.json")["runs"][0]
            assert not telemetry["rank_cap_violations"]
            assert telemetry["paid_levels"] == prep["levels"]
            assert not read(folder / f"input_sync_stage{case['Stage'] - 1}.json")["disagreements"]
            audit = read(folder / "trace_audit.json")
            assert not audit["Failures"] and audit["Traces"] == 2
            audits.append(audit)
            row = metric(run, prep, telemetry)
            row.update(case=case["Name"], profile=case["Profile"], purpose=case["Purpose"],
                       caps=case.get("Caps", ""), additions=case.get("Additions", ""))
            if suite == "replay":
                assert prep["checkpoint_kind"] == "isolated_endgame_replay"
                assert len(prep["earned_from"]) == 15
                assert not prep["target_deficits"]
                assert prep["settlement"]["first_clear_bonus"] == 0
                row["per_active_minute"] = row["reward"] * 60 / row["seconds"]
                row["per_total_minute"] = row["reward"] * 60 / row["total_seconds"]
                replays.append(row)
                continue
            original = baseline[case["Profile"]][case["Stage"] - 1]
            row.update(seconds_delta=row["seconds"] - original["seconds"],
                       fuel_delta=row["fuel_used"] - original["fuel_used"],
                       investment_delta=row["invested"] - original["invested"],
                       deployments=telemetry["deployments"],
                       field_cost=telemetry["field_cost"],
                       slow_weighted_seconds=telemetry["slow_weighted_seconds"],
                       anti_weighted_seconds=telemetry["anti_weighted_contact"],
                       slow_overlap_automatic=telemetry["slow_overlap_lateral_brake"],
                       anti_overlap_support=telemetry["anti_overlap_support"])
            if case["Name"].endswith("_control"):
                for key in ["seconds", "fuel_used", "hull", "min_cargo_condition"]:
                    assert abs(row[key] - original[key]) < 1e-6, ("Control mismatch", key)
                row["control_first_capture_delta"] = row["first_capture"] - original["first_capture"]
                assert abs(row["control_first_capture_delta"]) <= 1 / 60 + 1e-6
            comparisons.append(row)

    assert len(comparisons) == 18 and len(replays) == 2
    headless = next(row for row in comparisons if row["case"] == "learning_M10_field_package")
    rendered = next(row for row in comparisons if row["case"] == "learning_M10_field_rendered")
    for key in ["seconds", "fuel_used", "hull", "first_capture", "min_cargo_condition", "reward"]:
        assert abs(headless[key] - rendered[key]) < 1e-8, ("Rendered divergence", key)
    assert len(list((OUTPUT / "slow_diagnostic/learning_M10_field_rendered").glob("*.png"))) == 3
    for profile in ["learning", "deliberate"]:
        audit = read(OUTPUT / "baseline_audit" / profile / "trace_audit.json")
        assert audit["Traces"] == 30 and not audit["Failures"]
        audits.append(audit)

    rank_use = []
    for profile, rows in baseline.items():
        for upgrade, final_rank in rows[-1]["levels"].items():
            if not upgrade.startswith("beam_"):
                continue
            beam = upgrade.split("_")[1]
            for rank in range(1, final_rank + 1):
                first = next(row["stage"] for row in rows if row["levels"].get(upgrade, 0) >= rank)
                uses = sum(row["beam_fire_seconds"].get(beam, 0) for row in rows[first - 1:])
                rank_use.append(dict(profile=profile, upgrade=upgrade, rank=rank, first_stage=first,
                                     rank_cost=catalog["prices"][upgrade][rank - 1], fire_seconds=uses))

    for ledger in catalog["ledgers"]:
        final = ledger["rows"][-1]
        targets = catalog["stages"][-1]["targets"]
        backlog = 0
        for upgrade, deficit in final["deficits"].items():
            rank = targets[upgrade]
            backlog += sum(catalog["prices"][upgrade][rank - deficit:rank])
        ledger["final_backlog_cost"] = backlog
        ledger["final_cash_after_backlog"] = final["balance_after"] - backlog

    summary = {
        "kind": "review_only_no_production_changes",
        "baseline_reused": 30, "new_playtests": 20,
        "baseline_completed": sum(row["success"] for rows in baseline.values() for row in rows),
        "new_completed": sum(row["success"] for row in comparisons + replays),
        "rules": "1.0", "seed": 1209,
        "policy": "campaign_15_visible_roles_v5_transport_lift",
        "baseline": baseline, "comparisons": comparisons, "replays": replays,
        "rank_use": rank_use, "ledgers": catalog["ledgers"], "preservation": preserved,
        "trace_audit": {key: sum(a[key] for a in audits) for key in ["Traces", "Decisions", "KeyEdges"]},
        "focused_checks": {"stage_targets": 677, "equipment_utility": 103, "field_recommendation": 33},
        "limitations": ["One trial per declared condition, not a human success rate.",
                        "Reduced loadouts are isolated paid checkpoints, not full alternative campaigns.",
                        "Replay fixtures assume prior perfect first clears; repeat settlement itself is observed.",
                        "The fixed visible policy and leftward route do not represent every human strategy."]}
    write("summary.json", summary)
    write("preservation_audit.json", preserved)
    csv_file("stage_metrics.csv", [dict(profile=profile, **{k: v for k, v in row.items() if not isinstance(v, dict)})
                                    for profile, rows in baseline.items() for row in rows])
    csv_file("comparison_metrics.csv", [{k: row[k] for k in ["case", "success", "seconds", "seconds_delta", "fuel_used", "fuel_delta", "investment_delta"]}
                                         for row in comparisons])
    table = ["| 단계 | 시간 학습/긴 판단 (초) | 사용 연료 학습/긴 판단 | 초회 정산 학습/긴 판단 | 완료 후 잔액 학습/긴 판단 |",
             "|---|---:|---:|---:|---:|"]
    for first, slow in zip(baseline["learning"], baseline["deliberate"]):
        table.append(f"| {first['stage']} | {first['seconds']:.2f} / {slow['seconds']:.2f} | {first['fuel_used']:.2f} / {slow['fuel_used']:.2f} | {first['reward']} / {slow['reward']} | {first['balance_after']} / {slow['balance_after']} |")
    (OUTPUT / "stage_table.md").write_text("\n".join(table) + "\n", encoding="utf-8")
    print(json.dumps({key: summary[key] for key in ["baseline_reused", "new_playtests", "baseline_completed", "new_completed", "trace_audit", "preservation"]}, indent=2))
    for row in replays:
        print(row["case"], "reward", row["reward"], "per_total_minute", round(row["per_total_minute"], 2))


if __name__ == "__main__":
    main()
