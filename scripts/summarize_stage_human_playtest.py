"""Audit and summarize the rebuilt-stage human-constraint runs (stdlib only)."""
import argparse
import collections
import csv
import hashlib
import json
import re
import statistics
from pathlib import Path

STAGES = ("T0", "M1", "M2_ranch", "M2_resort")
PROFILES = ("familiar", "learning", "deliberate")
SEEDS = set(range(1209, 1239))


def read(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def load_batches(folder):
    runs = []
    for path in sorted(folder.glob("*.json")):
        batch = read(path)
        if isinstance(batch.get("runs"), list):
            for run in batch["runs"]:
                runs.append({**run, "policy": batch["policy"], "batch": path.name})
    return runs


def median(values):
    values = list(values)
    return round(statistics.median(values), 3) if values else None


def evaluation_close(a, b):
    """Explicit .001 px/health tolerance for output-only floating diagnostics."""
    if isinstance(a, bool) or isinstance(b, bool): return a == b
    if isinstance(a, (int, float)) and isinstance(b, (int, float)): return abs(a - b) <= .001
    if isinstance(a, list) and isinstance(b, list): return len(a) == len(b) and all(evaluation_close(x, y) for x, y in zip(a, b))
    if isinstance(a, dict) and isinstance(b, dict): return a.keys() == b.keys() and all(evaluation_close(a[k], b[k]) for k in a)
    if isinstance(a, str) and isinstance(b, str) and re.fullmatch(r"\(-?\d+(?:\.\d+)?, -?\d+(?:\.\d+)?\)", a) and re.fullmatch(r"\(-?\d+(?:\.\d+)?, -?\d+(?:\.\d+)?\)", b):
        return all(abs(float(x) - float(y)) <= .001 for x, y in zip(re.findall(r"-?\d+(?:\.\d+)?", a), re.findall(r"-?\d+(?:\.\d+)?", b)))
    return a == b


def summarize(runs):
    groups = collections.defaultdict(list)
    for run in runs:
        groups[(run["profile"], run["scenario"]["id"], run["error"])].append(run)
    results = []
    for (profile, stage, error), items in sorted(groups.items()):
        wins = [r for r in items if r["success"]]
        applied = [r for r in items if r["injected"]]
        lessons = [sum(any(m["lessons"][i] for m in r["milestones"]) for r in items) for i in range(5)] if stage == "T0" else []
        results.append({
            "profile": profile, "stage": stage, "error": error, "n": len(items),
            "success": len(wins), "outcomes": dict(collections.Counter(r["outcome"] for r in items)),
            "applied": len(applied), "applied_success": sum(r["success"] for r in applied),
            "full_tutorial_success": sum(r["success"] and not r["tutorial_missing"] for r in items) if stage == "T0" else None,
            "lessons_completed": lessons, "missing_lessons": dict(collections.Counter(x for r in items for x in r["tutorial_missing"])),
            "seconds_all_median": median(r["seconds"] for r in items),
            "seconds_success_median": median(r["seconds"] for r in wins),
            "fuel_all_median": median(r["fuel"] for r in items),
            "fuel_success_median": median(r["fuel"] for r in wins),
            "first_hit_median": median(r["first_hit"] for r in items if r["first_hit"] >= 0),
            "first_capture_median": median(r["first_capture"] for r in items if r["first_capture"] >= 0),
            "any_capture": sum(r["recovered"] > 0 for r in items), "max_recovered": max(r["recovered"] for r in items),
            "target_count": items[0]["target_count"], "final_phases": dict(collections.Counter(r["final_phase"] for r in items)),
            "reasons": dict(collections.Counter(r["reason"] or r["final_hint"] or "timeout" for r in items if not r["success"])),
            "damage_sources": dict(collections.Counter(source for r in items for t in r["final_targets"] for source in t["damage_sources"])),
            "min_hull": min(r["hull"] for r in items),
            "median_key_held_seconds": median(r["firing_seconds"] for r in items),
            "median_hit_seconds": median(r["hit_seconds"] for r in items),
            "median_blocked_key_held_seconds": median(r["blocked_seconds"] for r in items),
            "field_trials": sum(r["field_peak"] > 0 for r in items),
            "violations": sum(len(r["violations"]) for r in items),
        })
    return results


def compare_replays(root, formal, rendered, baseline_folder="formal", replay_folder="rendered"):
    by_id = {r["id"]: r for r in formal}
    comparisons = []
    keys = ("success", "outcome", "seconds", "fuel", "recovered", "damage", "hull", "tutorial_missing", "milestones", "final_targets", "violations")
    for r in rendered:
        base = by_id[r["id"]]
        differences = [key for key in keys if r[key] != base[key]]
        a = read(root / baseline_folder / (r["id"] + "_trace.json"))
        b = read(root / replay_folder / (r["id"] + "_trace.json"))
        first = next(((x["time"], [k for k in x if x[k] != y.get(k)]) for x, y in zip(a["observations"], b["observations"]) if x != y), None)
        comparisons.append({"id": r["id"], "different_result_fields": differences, "trace_identical": a == b,
                            "evaluation_matches_with_tolerance_0_001": all(evaluation_close(r[k], base[k]) for k in keys),
                            "same_outcome": r["outcome"] == base["outcome"],
                            "headless_seconds": base["seconds"], "rendered_seconds": r["seconds"],
                            "first_different_observation": first})
    return comparisons


def diagnose_traces(root):
    result = []
    for folder in ("formal", "v2_learning"):
        for file in sorted((root / folder).glob("*_trace.json")):
            trace = read(file)
            held = {}
            commands = []
            snaps_with_fire = 0
            for event in trace["events"]:
                if event["event"] == "key": held[event["key"]] = event["pressed"]
                if event["event"] == "decision":
                    commands.append(event)
                    if event["kind"] == "snap" and held.get("beam_fire", False): snaps_with_fire += 1
            snapshots = [s for s in trace["observations"] if s["phase"] == 1]
            coords = [tuple(float(v) for v in re.findall(r"-?\d+(?:\.\d+)?", body["position"])) for s in snapshots for body in s["objects"] if body["id"] == 0]
            result.append({"dataset": folder, "id": file.name.removesuffix("_trace.json"),
                           "decisions": dict(collections.Counter(c["kind"] for c in commands)),
                           "reasons": dict(collections.Counter(c["why"] for c in commands)),
                           "snap_while_space_held": snaps_with_fire,
                           "release_guide_visible_sample_seconds": round(sum(bool(s["release_hint"]) for s in snapshots) * (0.1 if file.name.startswith("familiar") else (0.15 if file.name.startswith("learning") else 0.2)), 3),
                           "target_0_quantized_bounds": {"min_x": min(p[0] for p in coords), "max_x": max(p[0] for p in coords), "min_y": min(p[1] for p in coords), "max_y": max(p[1] for p in coords)} if coords else None})
    return result


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("root", type=Path)
    args = parser.parse_args()
    root = args.root.resolve()
    project = Path(__file__).resolve().parents[1]
    formal = load_batches(root / "formal")
    errors = load_batches(root / "errors")
    controls = load_batches(root / "timing_control")
    legacy = load_batches(root / "v2_comparison")
    manual = load_batches(root / "v2_learning")
    rendered = load_batches(root / "rendered")
    manual_rendered = load_batches(root / "v2_rendered")
    background = load_batches(root / "rendered_background")
    manual_background = load_batches(root / "v2_rendered_background")
    failures = []
    expected = {(p, s, "none"): SEEDS for p in PROFILES for s in STAGES}
    expected_errors = {("learning", s, e): SEEDS for s in STAGES for e in ("E1", "E2")}
    expected_errors.update({("learning", "T0", e): SEEDS for e in ("E3", "E4")})
    for label, runs, wanted in (("formal", formal, expected), ("errors", errors, expected_errors)):
        grouped = collections.defaultdict(list)
        for run in runs:
            grouped[(run["profile"], run["scenario"]["id"], run["error"])].append(run)
            if run["violations"]: failures.append(label + ": invariant violations " + run["id"])
            if run["policy"] != "human_constraints_v3_keyboard_F_stage_rebuild": failures.append(label + ": wrong policy")
        if grouped.keys() != wanted.keys(): failures.append(label + ": wrong group set")
        for key, seeds in wanted.items():
            items = grouped[key]
            if len(items) != len(seeds) or {r["seed"] for r in items} != seeds:
                failures.append(label + ": incomplete/duplicate seeds " + str(key))
    for name, runs, profiles in (("timing_control", controls, PROFILES), ("v2_comparison", legacy, PROFILES), ("rendered", rendered, ("learning",)), ("v2_rendered", manual_rendered, ("learning",)), ("rendered_background", background, ("learning",)), ("v2_rendered_background", manual_background, ("learning",))):
        wanted = {(p, s, 1209) for p in profiles for s in STAGES}
        actual = [(r["profile"], r["scenario"]["id"], r["seed"]) for r in runs]
        if len(actual) != len(wanted) or set(actual) != wanted: failures.append(name + ": incomplete/duplicate controls")
        if any(r["violations"] for r in runs): failures.append(name + ": invariant violations")
    for stage in STAGES:
        group = [r for r in manual if r["scenario"]["id"] == stage]
        if len(group) != 30 or {r["seed"] for r in group} != SEEDS: failures.append("v2_learning: incomplete/duplicate seeds " + stage)
    if len(manual) != 120 or any(r["violations"] or r["profile"] != "learning" or r["error"] != "none" or r["policy"] != "human_constraints_v2_handling_stage_rebuild" for r in manual): failures.append("v2_learning: incorrect dataset")
    manifest = read(root / "manifest.json")
    for frozen in manifest["frozen_files"]:
        actual = hashlib.sha256((project / frozen["path"]).read_bytes()).hexdigest().upper()
        if actual != frozen["sha256"]: failures.append("Frozen source changed: " + frozen["path"])
    exe = project / "build/windows/UFO_Catcher.exe"
    if hashlib.sha256(exe.read_bytes()).hexdigest().upper() != manifest["executable_sha256"]: failures.append("Executable changed")
    replays = compare_replays(root, formal, rendered)
    manual_replays = compare_replays(root, manual, manual_rendered, "v2_learning", "v2_rendered")
    background_replays = compare_replays(root, formal, background, "formal", "rendered_background")
    manual_background_replays = compare_replays(root, manual, manual_background, "v2_learning", "v2_rendered_background")
    input_audits = {}
    for folder in ("rendered_background", "v2_rendered_background"):
        input_audits[folder] = []
        for stage in range(4):
            audit = read(root / folder / ("input_sync_stage%d.json" % stage))
            input_audits[folder].append(audit)
            active_focus_loss = any(event["event"] == "focus_exited" and any(event.get("held", {}).values()) for event in audit["focus_events"])
            if not audit["no_focus_active"] or audit["disagreements"] or active_focus_loss:
                failures.append(folder + ": native focus/input synchronization not established, stage " + str(stage))
    if any(not r["evaluation_matches_with_tolerance_0_001"] or not r["trace_identical"] for r in background_replays + manual_background_replays):
        failures.append("Background rendered equivalence not established")
    if len(replays) != 4: failures.append("Missing rendered replays")
    audits = {name: read(root / name / "trace_audit.json") for name in ("formal", "errors", "rendered", "v2_comparison", "v2_learning", "v2_rendered", "rendered_background", "v2_rendered_background")}
    if any(a["Failures"] for a in audits.values()): failures.append("Trace audit failures")
    result = {"formal": summarize(formal), "errors": summarize(errors), "timing_control_DIAGNOSTIC_NOT_HUMAN": summarize(controls),
              "v2_first_seed_comparison": summarize(legacy), "v2_learning": summarize(manual), "rendered_replays": replays, "manual_rendered_replays": manual_replays, "trace_audits": audits,
              "rendered_exact_equivalence": len(replays) == 4 and all(not r["different_result_fields"] and r["trace_identical"] for r in replays),
              "background_replays": background_replays, "manual_background_replays": manual_background_replays, "input_audits": input_audits,
              "accepted_counts": {"formal": len(formal), "errors": len(errors), "v2_learning": len(manual), "timing_control_diagnostic": len(controls), "v2_first_seed_comparison": len(legacy), "background_rendered": len(background) + len(manual_background)},
              "counts": {"formal": len(formal), "errors": len(errors), "v2_learning": len(manual), "timing_control": len(controls), "v2_comparison": len(legacy), "rendered": len(rendered), "v2_rendered": len(manual_rendered)},
              "integrity_failures": failures}
    (root / "trace_diagnosis.json").write_text(json.dumps(diagnose_traces(root), ensure_ascii=False, indent=2), encoding="utf-8")
    (root / "summary.json").write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding="utf-8")
    with (root / "trials.csv").open("w", newline="", encoding="utf-8-sig") as stream:
        fields = ["dataset", "id", "profile", "stage", "seed", "error", "injected", "success", "outcome", "seconds", "fuel", "recovered", "target_count", "hull", "final_phase", "final_hint", "reason", "first_hit", "first_capture", "tutorial_missing", "damage", "violations"]
        writer = csv.DictWriter(stream, fieldnames=fields)
        writer.writeheader()
        for label, runs in (("formal", formal), ("errors", errors), ("v2_learning", manual), ("timing_control_DIAGNOSTIC", controls), ("v2_comparison", legacy), ("rendered_uncontrolled", rendered), ("v2_rendered_uncontrolled", manual_rendered), ("rendered_background", background), ("v2_rendered_background", manual_background)):
            for r in runs:
                row = {key: r.get(key) for key in fields}
                row.update(dataset=label, stage=r["scenario"]["id"])
                writer.writerow(row)
    print(json.dumps({"counts": result["counts"], "integrity_failures": failures, "formal": result["formal"]}, ensure_ascii=False, indent=2))
    if failures: raise SystemExit(1)


if __name__ == "__main__":
    main()
