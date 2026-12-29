"""Audit declared support/field strategies and paid-rank effect ablations."""
import csv,hashlib,json,collections
from pathlib import Path
from summarize_stage_human_playtest import read,load_batches,compare_replays
P=Path(__file__).resolve().parents[1];R=P/"build/field_support_balance_20261014"

def main():
    manifest=read(R/"manifest.json");errors=[];rows=[];audits={};groups={};historical=[]
    def check(ok,why):
        if not ok:errors.append(why)
    for name,digest in {**manifest["frozen_files"],**manifest["comparison_tools"]}.items():
        check(hashlib.sha256((P/name).read_bytes()).hexdigest()==digest,"Frozen file changed: "+name)
    check(hashlib.sha256((P/manifest["exe"]["path"]).read_bytes()).hexdigest()==manifest["exe"]["sha256"],"EXE changed during read-only balance review")
    for plan in manifest["plans"]:
        for profile in manifest["profiles"]:
            label=f"final/plan{plan}/{profile}";folder=R/label;runs=groups[label]=load_batches(folder)
            metrics={m["id"]:m for m in read(folder/"field_metrics.json")["reports"]}
            prep={c["case_id"]:c for c in read(folder/"upgrade_checkpoints.json")["preparation"]}
            sessions={s["id"]:s for s in read(folder/"entry_sessions.json")["sessions"]}
            audit=audits[label]=read(folder/"trace_audit.json")
            if plan==2:
                extra=R/f"upgrade_off/plan2/{profile}"
                supplements=load_batches(extra)
                check(len(supplements)==1,"One supplemental anti rank contrast")
                runs+=supplements
                metrics.update({x["id"]:x for x in read(extra/"field_metrics.json")["reports"]})
                prep.update({x["case_id"]:x for x in read(extra/"upgrade_checkpoints.json")["preparation"]})
                sessions.update({x["id"]:x for x in read(extra/"entry_sessions.json")["sessions"]})
                supplemental_audit=read(extra/"trace_audit.json")
                check(not supplemental_audit["Failures"],"Supplemental trace rules")
                audit={**audit,**{k:audit[k]+supplemental_audit[k] for k in ["Traces","Decisions","KeyEdges"]}}
                audits[label]=audit
            expected=14 if plan==1 else 16
            check(len(runs)==len(metrics)==len(prep)==expected,"Expected predeclared cases: "+label)
            check(audit["Traces"]==2*expected and not audit["Failures"],"Complete delay/key trace: "+label)
            old=load_batches(P/f"build/rotation_handoff_20261014/final2/plan{plan}/{profile}")
            for run in runs:
                cfg=run["scenario"];case=cfg["id"];m=metrics[run["id"]];c=prep[case];e=sessions[run["id"]]
                check(run["seed"]==1209 and run["error"]=="none" and not run["violations"],"Same seed and reaction rules: "+case)
                trace_folder=folder if (folder/(run["id"]+"_input_sync.json")).exists() else R/f"upgrade_off/plan2/{profile}"
                check(not read(trace_folder/(run["id"]+"_input_sync.json"))["disagreements"],"Native key consistency: "+case)
                check(m["actual_rotation_enabled"]==(cfg["support"]=="on") and m["actual_handoff_enabled"]==(cfg["support"]!="off"),"Real support gates: "+case)
                check(m["paid_levels"]==c["levels"] and sum(c["levels"].values())==cfg["stage"]*plan and all(x["bought"] for x in c["purchases_after_clear"]),"Same affordable paid checkpoint: "+case)
                check(e["minigame_completed"] and not e["assisted"] and e["lock"]==1,"Real manual signal entry: "+case)
                check(all(run["briefing"][k] for k in ["physics_paused_while_reading","no_fuel_or_position_change","departed","attempt_counted_once","physics_resumes_on_enter"]),"Real briefing/departure: "+case)
                if run["success"]:check(run["recovered"]==run["target_count"] and c["settlement"]["status"]=="paid","Actual recovery and production settlement")
                else:check(run["outcome"] in ["game_failure","test_timeout"] and run["final_phase"] in [1,2],"Retain all performance failures")
                deploy=collections.Counter(d["kind"] for d in m["deployments"])
                if cfg["fields"] in ["no_slow","none"]:check(deploy[6]==0,"Declared slow omission")
                if cfg["fields"] in ["no_anti","none"]:check(deploy[7]==0,"Declared anti omission")
                if cfg["support"]!="on":check(m["rotation_support_seconds"]==0,"No hidden rotation reserve in disabled cases")
                for kind,key in [(6,"resolved_slow"),(7,"resolved_anti")]:
                    rank=c["levels"].get(f"beam_{kind}_effect",0)
                    effect_rank=0 if cfg["downgrade"]==kind else rank
                    resolved=m[key]
                    check(resolved["radius"]==(150 if kind==6 else 160)+10*effect_rank and resolved["duration"]==4+0.5*effect_rank,"Actual field effect rank: "+case)
                    check(abs(resolved["cost"]-(1 if kind==6 else 2)*(1-.08*c["levels"].get(f"beam_{kind}_efficiency",0)))<1e-6,"Installation cost unaffected by effect ablation")
                check(0<=m["anti_overlap_beam_support_seconds"]<=m["anti_contact_seconds"]+1e-6,"Coverage/support overlap bounds")
                row={"plan":plan,"profile":profile,"stage":cfg["stage"],"case":case,"support":cfg["support"],"fields":cfg["fields"],"downgrade":cfg["downgrade"],"id":run["id"],"success":run["success"],"outcome":run["outcome"],"final_phase":run["final_phase"],"reason":run["reason"],"seconds":run["seconds"],"fuel":run["fuel"],"hull":run["hull"],"recovered":run["recovered"],"target_count":run["target_count"],"reward":c["reward"],"salvage":c["settlement"].get("salvage_amount",0),"slow_installs":deploy[6],"anti_installs":deploy[7],"slow_contact_seconds":m["slow_contact_seconds"],"anti_contact_seconds":m["anti_contact_seconds"],"anti_overlap_seconds":m["anti_overlap_beam_support_seconds"],"rotation_support_seconds":m["rotation_support_seconds"],"translation_support_seconds":m["translation_support_seconds"],"max_slow_speed":m["max_slow_speed"],"max_slow_spin":m["max_slow_spin"],"paid_levels":c["levels"],"purchases":c["purchases_after_clear"],"deployment_details":m["deployments"],"fuel_by_beam":m["fuel_by_beam"],"final_targets":run["final_targets"],"milestones":run["milestones"]}
                rows.append(row)
                if cfg["support"]=="on" and cfg["fields"]=="both" and cfg["downgrade"]==-1:
                    baseline=next(x for x in old if x["scenario"]["stage"]==cfg["stage"])
                    diffs=[k for k in ["success","seconds","fuel","hull"] if (run[k]!=baseline[k] if k=="success" else abs(run[k]-baseline[k])>.001)]
                    historical.append({"plan":plan,"profile":profile,"stage":cfg["stage"],"different_performance_fields":diffs})
    check(len(rows)==60 and len({(r["plan"],r["profile"],r["case"]) for r in rows})==60,"60 unique comparisons")
    # Only pair observations within the same paid checkpoint and profile.
    pairs=[]
    for row in rows:
        if row["stage"]!=5:continue
        base=next(r for r in rows if r["plan"]==row["plan"] and r["profile"]==row["profile"] and r["case"]=="M5_on_both")
        if row is base:continue
        pairs.append({"plan":row["plan"],"profile":row["profile"],"variant":row["case"],"reference":"M5_on_both","same_paid_checkpoint":row["paid_levels"]==base["paid_levels"],"same_outcome":row["success"]==base["success"],"seconds_delta":row["seconds"]-base["seconds"],"fuel_delta":row["fuel"]-base["fuel"],"hull_delta":row["hull"]-base["hull"],"reward_delta":row["reward"]-base["reward"]})
    rank_pairs=[]
    for row in rows:
        if row["downgrade"]<0:continue
        base_case="M5_off_both" if row["support"]=="off" else "M5_on_both"
        base=next(r for r in rows if r["plan"]==row["plan"] and r["profile"]==row["profile"] and r["case"]==base_case)
        rank_pairs.append({"plan":row["plan"],"profile":row["profile"],"kind":row["downgrade"],"support":row["support"],"base_case":row["case"],"upgraded_case":base_case,"upgrade_seconds_saved":row["seconds"]-base["seconds"],"upgrade_fuel_saved":base["fuel"]-row["fuel"],"upgrade_reward_delta":base["reward"]-row["reward"],"upgrade_hull_delta":base["hull"]-row["hull"]})
    rendered=load_batches(R/"rendered/plan1/learning")
    check(len(rendered)==2 and not read(R/"rendered/plan1/learning/trace_audit.json")["Failures"],"Two reduced rendered comparisons")
    replays=compare_replays(R,groups["final/plan1/learning"],rendered,"final/plan1/learning","rendered/plan1/learning")
    for c in replays:
        rr=next(r for r in rendered if r["id"]==c["id"])
        c["rendered_final"]={k:rr[k] for k in ["success","seconds","fuel","hull"]}
        c["input_disagreements"]=read(R/"rendered/plan1/learning"/(c["id"]+"_input_sync.json"))["disagreements"]
        c["entry_evaluation_identical"]=read(R/"final/plan1/learning"/(c["id"]+"_entry_evaluation.json"))==read(R/"rendered/plan1/learning"/(c["id"]+"_entry_evaluation.json"))
        check(c["same_outcome"] and not c["input_disagreements"] and c["entry_evaluation_identical"],"Native outcome, entry and input")
    fixtures=read(R/"fixture/checks.json");contact=read(R/"fixture/contact_checks.json")
    check(len(fixtures["checks"])==46 and fixtures["failures"]==0,"46 fixture gates/upgrades/wiring checks")
    check(len(contact["checks"])==8 and contact["failures"]==0,"Eight direct contact-observer checks")
    current=[r for r in rows if r["support"]=="on" and r["fields"]=="both" and r["downgrade"]==-1]
    result={"human_participants":0,"formal_n":len(rows),"completed":sum(r["success"] for r in rows),"current_default_n":len(current),"current_default_completed":sum(r["success"] for r in current),"rows":rows,"paired_differences":pairs,"field_rank_effect_pairs":rank_pairs,"current_vs_historical":historical,"rendered_replays":replays,"fixture_checks":46,"contact_checks":8,"trace_audits":audits,"traces":sum(a["Traces"] for a in audits.values()),"decisions":sum(a["Decisions"] for a in audits.values()),"key_edges":sum(a["KeyEdges"] for a in audits.values()),"production_and_exe_unchanged":not errors,"integrity_failures":errors,"excluded_pilots":{"technical":1,"valid":1},"scope":manifest["scope"]}
    (R/"summary.json").write_text(json.dumps(result,ensure_ascii=False,indent=2),encoding="utf-8")
    scalar=[k for k in rows[0] if k not in ["paid_levels","purchases","deployment_details","fuel_by_beam","final_targets","milestones"]]
    with (R/"trials.csv").open("w",encoding="utf-8-sig",newline="") as f:
        w=csv.DictWriter(f,fieldnames=scalar,extrasaction="ignore");w.writeheader();w.writerows(rows)
    print(json.dumps({k:v for k,v in result.items() if k not in ["rows","paired_differences","trace_audits"]},ensure_ascii=False,indent=2))
    if errors:raise SystemExit(1)

if __name__=="__main__":main()
