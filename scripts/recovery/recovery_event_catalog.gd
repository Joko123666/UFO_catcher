extends RefCounted

const DEFAULT_PATH := "res://data/events/campaign_events.json"
const TRIGGERS := ["before_stage", "after_clear", "after_failure", "manual"]
const Content:=preload("res://scripts/recovery/recovery_event_content.gd")
var events: Array[Dictionary] = []
var errors: Array[String] = []

func load_file(path := DEFAULT_PATH) -> bool:
	events.clear(); errors.clear()
	if not FileAccess.file_exists(path): errors.append("Event file not found: "+path); return false
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK:
		errors.append("Event JSON line%d: %s" % [parser.get_error_line(),parser.get_error_message()]); return false
	return load_data(parser.data)

func load_data(data: Variant) -> bool:
	events.clear(); errors.clear()
	if not data is Dictionary or not (data.get("version") is int or data.get("version") is float) or data.get("version") != 1 or not data.get("events") is Array:
		errors.append("Expected event document version1 and events array"); return false
	if data.events.size()>128: errors.append("Too many events");return false
	var ids: Dictionary={}
	for source in data.events:
		var error:=_validate(source)
		if not error.is_empty():errors.append(error);continue
		if ids.has(source.id):errors.append("Duplicate event id: "+source.id);continue
		ids[source.id]=true
		var entry: Dictionary=source.duplicate(true)
		entry["enabled"]=entry.get("enabled",true)
		entry["once"]=entry.get("once",true)
		entry["skip_if_stage_cleared"]=entry.get("skip_if_stage_cleared",false)
		events.append(entry)
	return errors.is_empty()

func _validate(value: Variant) -> String:
	if not value is Dictionary:return "Event must be an object"
	var id: Variant=value.get("id")
	if not id is String or id.is_empty() or id.length()>64 or not id.is_valid_identifier():return "Invalid event id"
	if not value.get("title","") is String or str(value.get("title","")).length()>80:return id+": invalid title"
	if value.get("trigger","") not in TRIGGERS:return id+": unknown trigger"
	var stage: Variant=value.get("stage_id","")
	if not stage is String or (value.trigger!="manual" and stage!="*" and not preload("res://scripts/recovery/recovery_data.gd").get_stage_ids().has(stage)):return id+": unknown stage id"
	for flag in ["enabled","once","skip_if_stage_cleared"]:
		if value.has(flag) and not value[flag] is bool:return id+": invalid "+flag
	if not value.get("steps") is Array or value.steps.is_empty() or value.steps.size()>128:return id+": steps must contain1~128 entries"
	for step in value.steps:
		if not step is Dictionary or step.get("type","") not in ["dialogue","image","wait","scene"]:return id+": unknown step type"
		for key in ["speaker","text"]:
			if not step.get(key,"") is String or str(step.get(key,"")).length()>(48 if key=="speaker" else 320):return id+": invalid "+key
		if step.type=="dialogue" and str(step.get("text","")).strip_edges().is_empty():return id+": dialogue needs text"
		for key in ["portrait","image","sound"]:
			var path: Variant=step.get(key,"")
			if not path is String:return id+": invalid "+key
			if not path.is_empty() and (not path.begins_with("res://") or not ResourceLoader.exists(path)):return id+": missing project asset "+path
			if not path.is_empty():
				var resource:=load(path)
				if key=="sound" and not resource is AudioStream:return id+": sound must be AudioStream"
				if key!="sound" and not resource is Texture2D:return id+": image must be Texture2D"
		if step.type=="image" and str(step.get("image","")).is_empty():return id+": image step needs image"
		if step.type=="scene":
			var path: Variant=step.get("scene","")
			if not path is String or not path.begins_with("res://") or not ResourceLoader.exists(path,"PackedScene"):return id+": missing scene"
			var packed:=load(path) as PackedScene
			if packed==null or not packed.can_instantiate():return id+": invalid scene"
			# Inspect the root script without invoking constructors from invalid scenes.
			var state:=packed.get_state()
			var root_script: Script
			while state!=null and root_script==null:
				for property in range(state.get_node_property_count(0)):
					if state.get_node_property_name(0,property)=="script":
						root_script=state.get_node_property_value(0,property) as Script
				state=state.get_base_scene_state()
			while root_script!=null and root_script!=Content:root_script=root_script.get_base_script()
			if root_script==null:return id+": scene root must inherit recovery_event_content.gd"
		for key in ["duration","min_seconds"]:
			var number: Variant=step.get(key,0.5 if key=="duration" else 0.2)
			if not (number is float or number is int) or not is_finite(float(number)) or float(number)<0 or float(number)>(30 if key=="duration" else 3):return id+": invalid "+key
	return ""

func find(id: String) -> Dictionary:
	for event in events:
		if event.id==id:return event.duplicate(true)
	return {}

func for_hook(trigger: String, stage_id: String, tracker: RefCounted) -> Array[Dictionary]:
	var result: Array[Dictionary]=[]
	for event in events:
		if not event.enabled or event.trigger!=trigger or event.stage_id not in [stage_id,"*"]:continue
		if event.once and tracker.is_event_seen(event.id):continue
		if event.skip_if_stage_cleared and tracker.upgrades.claimed_stages.has(stage_id):continue
		result.append(event.duplicate(true))
	return result

func preview_items() -> Array[Dictionary]:
	var result: Array[Dictionary]=[]
	for event in events:result.append({"id":event.id,"title":event.get("title",event.id)})
	return result
