"""Reproduce lifetime/UI fix audits against the latest six-stage checkpoints."""
import json, hashlib, csv, sys
from pathlib import Path
from summarize_stage_human_playtest import read, load_batches, compare_replays

P = Path(__file__).resolve().parents[1]
R = P / "build/review_fixes_20261014"

def main():
    errors, rows, audits = [], [], []
    def check(ok, why):
        if not ok: errors.append(why)
    for plan in [1, 2]:
        for profile in ["learning", "deliberate"]:
            folder = R / f"verified/plan{plan}/{profile}"
            runs = load_batches(folder)
            check(len(runs) == 6, f"Six missions: {folder}")
            audit = read(folder / "trace_audit.json"); audits.append(audit)
            check(audit["Traces"] == 12 and not audit["Failures"], "Complete reaction/key trace audit")
            prep = {v["case_id"]: v for v in read(folder / "upgrade_checkpoints.json")["preparation"]}
            metrics = {v["id"]: v for v in read(folder / "field_metrics.json")["reports"]}
            sessions = {v["id"]: v for v in read(folder / "entry_sessions.json")["sessions"]}
            for run in runs:
                stage, id = run["scenario"]["stage"], run["id"]
                dataset = "build/field_flow_improvement_20261014/final" if stage <= 3 else "build/stage4_selective_slowdown_20261014/formal"
                before = P / dataset / f"plan{plan}/{profile}"
                base = next(v for v in load_batches(before) if v["scenario"]["stage"] == stage)
                bprep = {v["case_id"]: v for v in read(before / "upgrade_checkpoints.json")["preparation"]}
                cp, bc = prep[run["scenario"]["id"]], bprep[run["scenario"]["id"]]
                check(cp["levels"] == bc["levels"] == metrics[id]["paid_levels"] and sum(cp["levels"].values()) == stage * plan, "Same actual upgrade levels")
                check(all(v["bought"] for v in cp["purchases_after_clear"]), "All prescribed preceding purchases affordable")
                check(run["seed"] == 1209 and not run["violations"] and not read(folder / (id + "_input_sync.json"))["disagreements"], "Same seed and rules; actual keyboard state")
                check(run["success"] and run["recovered"] == run["target_count"] and cp["settlement"]["status"] == "paid", "Complete mission and actual monetary settlement")
                check(sessions[id]["minigame_completed"] and not sessions[id]["assisted"], "Manual entry minigame")
                ta, tb = read(before / (id + "_trace.json")), read(folder / (id + "_trace.json"))
                keys = ["success","outcome","seconds","fuel","hull","damage","recovered","tutorial_missing","milestones","final_targets"]
                diff = [k for k in keys if run[k] != base[k]]
                ka = [e for e in ta["events"] if e["event"] == "key"]
                kb = [e for e in tb["events"] if e["event"] == "key"]
                # The stage0-3 baseline precedes addition of the visible stage4 text channel.
                def normalize_obs(trace):
                    return [{k:v for k,v in x.items() if k != "status_text"} for x in trace["observations"]]
                rows.append({"plan":plan,"profile":profile,"stage":stage,"success":run["success"],"seconds":run["seconds"],"fuel":run["fuel"],"hull":run["hull"],
                    "seconds_delta":run["seconds"]-base["seconds"],"fuel_delta":run["fuel"]-base["fuel"],"reward_delta":cp["reward"]-bc["reward"],
                    "different_fields":diff,"trace_identical":ta==tb,"observations_equal_without_status_channel":normalize_obs(ta)==normalize_obs(tb),
                    "key_edges_identical":ka==kb,"paid_levels":cp["levels"]})
    replay_folder = "rendered_verified/plan1/learning"
    replay = load_batches(R / replay_folder)
    check(len(replay) == 2 and not read(R / replay_folder / "trace_audit.json")["Failures"], "Two representative rendered replays")
    replays = compare_replays(R, load_batches(R / "verified/plan1/learning"), replay, "verified/plan1/learning", replay_folder)
    for result in replays:
        id = result["id"]
        a = read(R / "verified/plan1/learning" / (id + "_trace.json"))
        b = read(R / replay_folder / (id + "_trace.json"))
        result["key_edges_identical"] = [e for e in a["events"] if e["event"]=="key"] == [e for e in b["events"] if e["event"]=="key"]
        check(result["evaluation_matches_with_tolerance_0_001"] and result["key_edges_identical"], "Rendered gameplay results and key edges")
    frozen = read(R / "frozen_hashes.json")
    for f, h in frozen.items(): check(hashlib.sha256((P/f).read_bytes()).hexdigest() == h, "Frozen source changed: "+f)
    baseline = read(R / "baseline_hashes.json")
    changed = [f for f,h in baseline.items() if hashlib.sha256((P/f).read_bytes()).hexdigest()!=h]
    for f in ["recovery_data","recovery_rules","recovery_beam_controller","recovery_beam_loadout","recovery_capture_controller","recovery_field_controller","recovery_upgrades","recovery_economy","recovery_resource_state","recovery_stage_flow","recovery_entry_minigame","recovery_obstacles"]:
        name = "scripts/recovery/"+f+".gd"
        check(name not in changed, "Preserved gameplay parameters: "+name)
    check("docs/human_playtest_rules.md" not in changed, "Unchanged human reaction/judgment rules")
    unit = read(R/"checks/review_fix_checks.json")
    pack = read(R/"packaged_verified/review_fix_checks.json")
    check(unit["failures"] == pack["failures"] == 0, "Source/package lifetime and geometry checks")
    validation = (R/"validation_verified.log").read_text(encoding="utf-8-sig")
    check(validation.count(" : PASS")==44 and "Lifetime ownership, capture reserves and field label layout : PASS" in validation, "Whole 44-check regression suite")
    exe = P/"build/windows/UFO_Catcher.exe"
    result = {"errors":errors,"formal_trials":len(rows),"completed":sum(v["success"] for v in rows),
        "trace_totals":{k:sum(a[k] for a in audits) for k in ["Traces","Decisions","KeyEdges"]},
        "baseline_differences":[x for x in rows if x["different_fields"] or x["reward_delta"]],
        "rendered_replays":replays,"changed_baseline_files":changed,"frozen_files":len(frozen),
        "unit_checks":len(unit["checks"]),"packaged_checks":len(pack["checks"]),"validation_pass_lines":validation.count(" : PASS"),"rows":rows,
        "exe":{"path":"build/windows/UFO_Catcher.exe","bytes":exe.stat().st_size,"sha256":hashlib.sha256(exe.read_bytes()).hexdigest()}}
    (R/"summary_verified.json").write_text(json.dumps(result,ensure_ascii=False,indent=2),encoding="utf8")
    with (R/"trials_verified.csv").open("w",newline="",encoding="utf-8-sig") as f:
        keys=[k for k in rows[0] if k!="paid_levels"]
        w=csv.DictWriter(f,keys,extrasaction="ignore");w.writeheader();w.writerows(rows)
    print(json.dumps({k:v for k,v in result.items() if k!="rows"},ensure_ascii=False,indent=2))
    if errors: raise SystemExit(1)

if __name__=="__main__": main()
