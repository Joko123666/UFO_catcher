"""Compare unchanged constrained policies before/after handling fixes."""
import csv,hashlib,json
from pathlib import Path
from summarize_stage_human_playtest import load_batches,read,compare_replays

PROJECT=Path(__file__).resolve().parents[1]
ROOT=PROJECT/"build/handling_safety_20261014"
BASE=PROJECT/"build/entry_full_playtest_20261014"

def main():
    m=read(ROOT/"manifest.json");errors=[];rows=[];audits={};groups={};entries=[]
    def check(ok,why):
        if not ok:errors.append(why)
    for name,digest in m["frozen_final"].items():
        check(hashlib.sha256((PROJECT/name).read_bytes()).hexdigest()==digest,"Final frozen file changed: "+name)
    changes={name for name,digest in m["frozen_before"].items() if digest!=m["frozen_final"][name]}
    check(changes==set(m["changed_game_files"]),"Only four declared game files changed; policies/rules/economy remain fixed")
    for plan in m["plans"]:
        for profile in m["profiles"]:
            label=f"{m['formal_directory']}/plan{plan}/{profile}";folder=ROOT/label
            before=load_batches(BASE/f"final/plan{plan}/{profile}");runs=groups[label]=load_batches(folder)
            check(len(before)==len(runs)==6,"Six-stage coverage: "+label)
            check({(r["scenario"]["stage"],r["seed"]) for r in runs}=={(i,1209) for i in range(6)},"Same stage/seed coverage")
            by_id={r["id"]:r for r in before};sessions={e["id"]:e for e in read(folder/"entry_sessions.json")["sessions"]}
            old_sessions={e["id"]:e for e in read(BASE/f"final/plan{plan}/{profile}/entry_sessions.json")["sessions"]}
            old_prep=read(BASE/f"final/plan{plan}/{profile}/upgrade_checkpoints.json")["preparation"]
            prep=read(folder/"upgrade_checkpoints.json")["preparation"]
            audit=audits[label]=read(folder/"trace_audit.json")
            check(audit["Traces"]==12 and not audit["Failures"],"Complete trace/rule audit: "+label)
            for r in runs:
                old=by_id[r["id"]];stage=r["scenario"]["stage"]
                e=sessions[r["id"]];oe=old_sessions[r["id"]]
                check(r["scenario"]==old["scenario"] and r["error"]=="none" and not r["violations"],"Same scenario and rules: "+r["id"])
                check(r["success"] and r["recovered"]==r["target_count"],"Retain final outcome: "+r["id"])
                check(not read(folder/(r["id"]+"_input_sync.json"))["disagreements"],"Real input consistency")
                check(e["entry_policy"]==oe["entry_policy"] and e["recovery_policy"]==oe["recovery_policy"],"Same policy: "+r["id"])
                check(not e["assisted"] and e["minigame_completed"] and e["lock"]==1,"Manual entry: "+r["id"])
                check(e["arrival"]["time"]==oe["arrival"]["time"],"Entry timing unaffected")
                new_cp=next(c for c in prep if c["stage"]==stage);old_cp=next(c for c in old_prep if c["stage"]==stage)
                for k in ["levels","balance","invested","earned_total","purchases_after_clear"]:
                    check(new_cp[k]==old_cp[k],"Same affordable upgrade checkpoint: "+r["id"]+" "+k)
                check(new_cp["settlement"]["status"]=="paid","Production settlement")
                check(all(r["briefing"][k] for k in ["physics_paused_while_reading","no_fuel_or_position_change","departed","attempt_counted_once","physics_resumes_on_enter"]),"Briefing and real departure")
                row={"plan":plan,"profile":profile,"stage":stage,"id":r["id"],"before_success":old["success"],"after_success":r["success"],"before_seconds":old["seconds"],"after_seconds":r["seconds"],"before_fuel":old["fuel"],"after_fuel":r["fuel"],"before_hull":old["hull"],"after_hull":r["hull"],"recovered":r["recovered"],"targets":r["target_count"],"reward":new_cp["reward"],"damage":r["damage"],"milestones":r["milestones"]}
                rows.append(row);entries.append({"id":r["id"],"plan":plan,"arrival":e["arrival"]["time"],"manual":not e["assisted"]})
    replays=[]
    for plan,profile,stage in [(1,"deliberate",1),(1,"learning",5)]:
        label=f"rendered_final/plan{plan}/{profile}";baseline=f"{m['formal_directory']}/plan{plan}/{profile}"
        rendered=load_batches(ROOT/label)
        check(len(rendered)==1 and not read(ROOT/label/"trace_audit.json")["Failures"],"Rendered trace: "+label)
        for c in compare_replays(ROOT,groups[baseline],rendered,baseline,label):
            c["plan"]=plan;c["profile"]=profile;c["stage"]=stage
            c["rendered_final"]={k:rendered[0][k] for k in ["success","seconds","fuel","hull"]}
            c["entry_evaluation_identical"]=read(ROOT/baseline/(c["id"]+"_entry_evaluation.json"))==read(ROOT/label/(c["id"]+"_entry_evaluation.json"))
            c["briefing_identical"]=read(ROOT/baseline/(c["id"]+"_briefing_trace.json"))==read(ROOT/label/(c["id"]+"_briefing_trace.json"))
            c["input_disagreements"]=read(ROOT/label/(c["id"]+"_input_sync.json"))["disagreements"]
            check(c["same_outcome"] and c["entry_evaluation_identical"] and not c["input_disagreements"],"Native outcome/input/entry verification")
            replays.append(c)
    fixtures=read(ROOT/"checks/handoff_safety.json")
    check(len(fixtures["checks"])==23 and fixtures["failures"]==0,"23 focused safety checks")
    validation=read(ROOT/"validation_summary.json")
    check(validation["count"]==40 and validation["validation_tools_pass"],"Full final regression: 40 checks")
    package=read(ROOT/"package_checks/handoff_safety.json")
    check(len(package["checks"])==24 and package["failures"]==0,"Isolated package: 24 checks")
    check(hashlib.sha256((PROJECT/m["exe_final"]["path"]).read_bytes()).hexdigest()==m["exe_final"]["sha256"],"Final EXE matches the exported build")
    summary={"human_participants":0,"regression_checks":validation["count"],"package_checks":len(package["checks"]),"exe":m["exe_final"],"formal_n":len(rows),"before_completed":sum(r["before_success"] for r in rows),"after_completed":sum(r["after_success"] for r in rows),"manual_entry_locks":sum(e["manual"] for e in entries),"rows":rows,"entry":entries,"trace_audits":audits,"traces":sum(a["Traces"] for a in audits.values()),"decisions":sum(a["Decisions"] for a in audits.values()),"key_edges":sum(a["KeyEdges"] for a in audits.values()),"rendered_replays":replays,"fixture_checks":len(fixtures["checks"]),"candidate_n":m["candidate_n"],"excluded_intermediate_n":m["excluded_intermediate_n"],"integrity_failures":errors}
    (ROOT/"summary.json").write_text(json.dumps(summary,ensure_ascii=False,indent=2),encoding="utf-8")
    scalar=[k for k in rows[0] if k not in ["damage","milestones"]]
    with (ROOT/"trials.csv").open("w",encoding="utf-8-sig",newline="") as f:
        w=csv.DictWriter(f,fieldnames=scalar,extrasaction="ignore");w.writeheader();w.writerows(rows)
    print(json.dumps({k:v for k,v in summary.items() if k not in ["rows","entry","trace_audits"]},ensure_ascii=False,indent=2))
    if errors:raise SystemExit(1)

if __name__=="__main__":main()
