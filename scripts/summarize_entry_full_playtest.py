"""Audit reduced full-stage signal-entry trials without changing game state."""
import argparse,collections,csv,hashlib,json,statistics
from pathlib import Path
from summarize_stage_human_playtest import read,load_batches,compare_replays

def main():
    parser=argparse.ArgumentParser();parser.add_argument("root",type=Path);args=parser.parse_args()
    root=args.root.resolve();project=Path(__file__).resolve().parents[1];manifest=read(root/"manifest.json");errors=[]
    def check(ok,why):
        if not ok:errors.append(why)
    for name,digest in manifest["frozen_files"].items():
        check(hashlib.sha256((project/name).read_bytes()).hexdigest()==digest,"Frozen source changed: "+name)
    check(hashlib.sha256((project/manifest["exe"]["path"]).read_bytes()).hexdigest()==manifest["exe"]["sha256"],"EXE changed during read-only review")
    rows=[];groups={};audits={};entry_metrics=[];diagnoses=[]
    for plan in manifest["plans"]:
        for profile in manifest["profiles"]:
            label=f"final/plan{plan}/{profile}";folder=root/label;runs=groups[label]=load_batches(folder)
            entries=read(folder/"entry_sessions.json")["sessions"];prep=read(folder/"upgrade_checkpoints.json")["preparation"]
            sites={e["id"]:e for e in read(folder/"deployment_trials.json")["entries"]}
            audit=audits[label]=read(folder/"trace_audit.json")
            check(len(runs)==len(entries)==len(prep)==6,"Six-stage coverage: "+label)
            check({(r["scenario"]["stage"],r["seed"]) for r in runs}=={(s,1209) for s in range(6)},"Stage/seed coverage: "+label)
            check(audit["Traces"]==12 and not audit["Failures"],"Trace completeness and delays: "+label)
            by_id={e["id"]:e for e in entries}
            for r in runs:
                e=by_id[r["id"]];stage=r["scenario"]["stage"];brief=r["briefing"]
                check(r["error"]=="none" and not r["violations"],"Rules failed: "+r["id"])
                check(e["minigame_completed"] and not e["assisted"] and e["lock"]==1,"Manual signal lock: "+r["id"])
                check(e["recovery_policy"]==("complex_v1" if stage>=4 else "v3"),"Declared recovery strategy: "+r["id"])
                check(e["approach_start"]["time"]<9 and sites[r["id"]]["arrived_at_selected_site"],"Timely lock and correct arrival")
                check(all(brief[k] for k in ["physics_paused_while_reading","no_fuel_or_position_change","departed","attempt_counted_once","physics_resumes_on_enter"]),"Real briefing/departure: "+r["id"])
                check(not read(folder/(r["id"]+"_input_sync.json"))["disagreements"],"Persistent input disagreement: "+r["id"])
                checkpoint=next(x for x in prep if x["stage"]==stage and x["seed"]==r["seed"])
                check(sum(checkpoint["levels"].values())==stage*plan and all(x["bought"] for x in checkpoint["purchases_after_clear"]),"Affordable per-clear upgrades: "+r["id"])
                if r["success"]:check(checkpoint["settlement"]["status"]=="paid" and r["recovered"]==r["target_count"],"Production completion and settlement")
                else:check(r["final_phase"]==1 and r["outcome"]=="game_failure","Retain recovery failures")
                trace=read(folder/(r["id"]+"_trace.json"));evaluation=read(folder/(r["id"]+"_entry_evaluation.json"))["samples"]
                decisions=[x for x in trace["events"] if x["event"]=="decision"]
                adjustments=[x for x in decisions if x.get("entry_adjustment")]
                check(bool(adjustments) and any(x["why"]=="hold Space to lock the aligned visible signal" for x in decisions),"Actual alignment and Space decision")
                check(all(set(o.get("entry_signal",{})).issubset({"mode","cursor","target","half_width","lock"}) for o in trace["observations"]),"No hidden entry timer in perception")
                check(all(set(body)=={"id","position","angle"} for o in trace["observations"] for body in o["objects"]),"No hidden physics in perception")
                outside=[x for x in evaluation if x["mode"]=="align" and x["space_held"] and not x["primary_blocked"] and abs(x["cursor"]-x["target"])>x["half_width"]]
                drops=sum(y["lock"]+1e-6<x["lock"] for x,y in zip(evaluation,evaluation[1:]) if x["mode"]==y["mode"]=="align")
                entry_metrics.append({"id":r["id"],"plan":plan,"profile":profile,"stage":stage,"arrival_seconds":e["arrival"]["time"],"lock_seconds":e["approach_start"]["time"],"assist_deadline_margin":9-e["approach_start"]["time"],"manual_time_saved_vs_assist":10.2-e["arrival"]["time"],"alignment_decisions":len(adjustments),"space_outside_band_seconds":len(outside)/60,"lock_drop_samples":drops,"min_key_interval":r["min_key_interval"]})
                row={"plan":plan,"profile":profile,"stage":stage,"id":r["id"],"manual_lock":not e["assisted"],"arrival_seconds":e["arrival"]["time"],"success":r["success"],"seconds":r["seconds"],"total_with_briefing_seconds":r["total_model_seconds"],"fuel":r["fuel"],"hull":r["hull"],"recovered":r["recovered"],"target_count":r["target_count"],"reward":checkpoint["reward"],"reason":r["reason"]};rows.append(row)
                if not r["success"] or stage==5:
                    diagnoses.append({**row,"milestones":r["milestones"],"final_targets":r["final_targets"],"commands":dict(collections.Counter(x["kind"] for x in decisions)),"observed_objects":r["observed_objects"],"field_peak":r["field_peak"]})
    stage_summary=[]
    for stage in range(6):
        items=[r for r in rows if r["stage"]==stage];metrics=[r for r in entry_metrics if r["stage"]==stage]
        stage_summary.append({"stage":stage,"n":len(items),"manual_locks":sum(r["manual_lock"] for r in items),"success":sum(r["success"] for r in items),"min_hull":min(r["hull"] for r in items),"min_fuel":min(r["fuel"] for r in items),"min_assist_margin":min(r["assist_deadline_margin"] for r in metrics)})
    replays=[]
    for label in ["rendered/plan1/deliberate","rendered/plan2/deliberate"]:
        baseline=label.replace("rendered/","final/");rendered=load_batches(root/label)
        check(len(rendered)==1 and not read(root/label/"trace_audit.json")["Failures"],"Reduced native replay: "+label)
        comparisons=compare_replays(root,groups[baseline],rendered,baseline,label)
        for c in comparisons:
            c["briefing_trace_identical"]=read(root/baseline/(c["id"]+"_briefing_trace.json"))==read(root/label/(c["id"]+"_briefing_trace.json"))
            c["persistent_input_disagreements"]=read(root/label/(c["id"]+"_input_sync.json"))["disagreements"]
            original=read(root/baseline/(c["id"]+"_trace.json"));native=read(root/label/(c["id"]+"_trace.json"))
            entry=next(e for e in read(root/baseline/"entry_sessions.json")["sessions"] if e["id"]==c["id"])
            end=entry["arrival"]["time"]
            def entry_trace(t):
                return {"observations":[o for o in t["observations"] if o["phase"]==0],
                        "events":[e for e in t["events"] if (e.get("event")=="decision" and e.get("evidence_phase")==0) or (e.get("event")=="key" and e["time"]<end)]}
            c["entry_trace_identical"]=entry_trace(original)==entry_trace(native)
            c["entry_evaluation_identical"]=read(root/baseline/(c["id"]+"_entry_evaluation.json"))==read(root/label/(c["id"]+"_entry_evaluation.json"))
            replay=next(r for r in rendered if r["id"]==c["id"])
            c["rendered_final"]={k:replay[k] for k in ["success","seconds","fuel","hull","recovered","target_count"]}
            check(c["entry_trace_identical"] and c["entry_evaluation_identical"] and not c["persistent_input_disagreements"],"Native entry equivalence: "+c["id"])
            # Recovery differences are retained, never promoted to full equivalence.
        replays.extend(comparisons)
    preliminary_comparison=[]
    for label,runs in groups.items():
        preliminary=load_batches(root/label.replace("final/","formal/"));by_id={r["id"]:r for r in preliminary}
        for r in runs:
            old=by_id[r["id"]]
            preliminary_comparison.append({"plan_profile":label,"id":r["id"],"same_outcome":r["success"]==old["success"],"same_seconds":r["seconds"]==old["seconds"],"game_trace_identical":read(root/label/(r["id"]+"_trace.json"))==read(root/label.replace("final/","formal/")/(r["id"]+"_trace.json"))})
    ui=read(root/"ui/checks.json")
    check(len(ui["checks"])==22 and ui["failures"]==0 and all(c["passed"] for c in ui["checks"]),"Current 22 minigame fixture checks")
    result={"human_participants":0,"fixture_checks":len(ui["checks"]),"frozen_files_checked":len(manifest["frozen_files"]),"formal_n":len(rows),"formal_success":sum(r["success"] for r in rows),"manual_entry_locks":sum(r["manual_lock"] for r in rows),"stages":stage_summary,"rows":rows,"entry_metrics":entry_metrics,"diagnoses":diagnoses,"trace_audits":audits,"traces":sum(a["Traces"] for a in audits.values()),"decisions":sum(a["Decisions"] for a in audits.values()),"key_edges":sum(a["KeyEdges"] for a in audits.values()),"rendered_replays":replays,"preliminary_runs_excluded":24,"preliminary_comparison":preliminary_comparison,"integrity_failures":errors,"no_forced_entry_errors":True,"scope":"isolated checkpoints; default central sites; one seed per condition"}
    (root/"summary.json").write_text(json.dumps(result,ensure_ascii=False,indent=2),encoding="utf-8")
    with (root/"trials.csv").open("w",encoding="utf-8-sig",newline="") as f:
        writer=csv.DictWriter(f,fieldnames=list(rows[0]));writer.writeheader();writer.writerows(rows)
    print(json.dumps({k:v for k,v in result.items() if k in ["formal_n","formal_success","manual_entry_locks","stages","traces","decisions","key_edges","rendered_replays","integrity_failures"]},ensure_ascii=False,indent=2))
    if errors:raise SystemExit(1)

if __name__=="__main__":main()
