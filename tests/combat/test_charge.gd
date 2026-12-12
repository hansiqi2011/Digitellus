extends Node

var _failures: Array[String] = []

func _ready() -> void:
	_test_linear_charge_gain()
	_test_attack_mode_snapshot_isolation()
	_test_combo_graph_resource()
	_test_combo_graph_validation()
	_test_entity_charge_outcomes()
	_test_charge_graph_branches()
	if _failures.is_empty():
		print("PASS: charge/combo focused checks")
		get_tree().quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		get_tree().quit(1)

func _test_linear_charge_gain() -> void:
	var left := ChargeGainPoint.new()
	left.time = 0.25
	left.value = 1.0
	var right := ChargeGainPoint.new()
	right.time = 1.25
	right.value = 3.0
	var gain := ChargeGain.new()
	gain.parameter = &"damage"
	gain.points = [left, right]
	_expect(is_equal_approx(gain.evaluate(0.0), 1.0), "curve must clamp before first point")
	_expect(is_equal_approx(gain.evaluate(0.75), 2.0), "curve must interpolate between points")
	_expect(is_equal_approx(gain.evaluate(2.0), 3.0), "curve must clamp after last point")

func _test_attack_mode_snapshot_isolation() -> void:
	var mode := AttackMode.new()
	mode.damage = 20
	mode.attack_range = 80.0
	mode.knockback = KnockbackData.new()
	mode.knockback.force_x = 200.0
	var resolved := ResolvedAttackMode.from_mode(mode)
	resolved.damage = 99
	resolved.knockback.force_x = 999.0
	_expect(mode.damage == 20, "resolved damage must not mutate AttackMode")
	_expect(is_equal_approx(mode.knockback.force_x, 200.0), "resolved knockback must be deep-copied")

func _test_combo_graph_resource() -> void:
	var graph := load("res://data/combos/sword_basic_combo.tres") as ComboGraph
	_expect(graph != null, "sword combo graph must load")
	if graph == null:
		return
	var state_ids: Dictionary = {}
	for state in graph.states:
		if state != null:
			state_ids[state.state_id] = true
	_expect(state_ids.has(&"entry"), "combo graph must contain entry")
	_expect(state_ids.has(&"charge_down"), "combo graph must contain charged input state")
	_expect(state_ids.has(&"charged_down_attack"), "combo graph must contain charged attack state")

func _test_combo_graph_validation() -> void:
	var graph := ComboGraph.new()
	graph.entry_state_id = &"entry"
	var entry := ComboState.new()
	entry.state_id = &"entry"
	entry.editor_position = Vector2(32.0, 48.0)
	graph.states = [entry]
	_expect(graph.validate().is_empty(), "minimal combo graph must pass reusable validation")
	var unreachable := ComboState.new()
	unreachable.state_id = &"orphan"
	var broken := ComboTransition.new()
	broken.target_state_id = &"missing"
	entry.transitions = [broken]
	graph.states = [entry, unreachable]
	var errors := graph.validate()
	_expect(_has_error(errors, "missing state"), "validator must report dangling transition targets")
	_expect(_has_error(errors, "unreachable"), "validator must report unreachable states")
	_expect(entry.editor_position == Vector2(32.0, 48.0), "editor layout must be stored on ComboState")

func _has_error(errors: PackedStringArray, fragment: String) -> bool:
	for error in errors:
		if error.contains(fragment):
			return true
	return false

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

func _test_entity_charge_outcomes() -> void:
	var config := ChargeConfig.new()
	config.required_duration = 0.35
	config.max_duration = 1.2
	var entity := Entity.new()
	_expect(entity.begin_charge(config, &"charge", &"attack"), "entity must enter charge from IDLE")
	entity._tick_charge(0.2)
	var failed := entity.release_charge()
	_expect(failed != null and failed.outcome == ChargeResult.Outcome.FAILED, "release below required duration must fail")
	_expect(entity.begin_charge(config, &"charge", &"attack"), "entity must be reusable after failed charge")
	entity._tick_charge(0.35)
	var succeeded := entity.release_charge()
	_expect(succeeded != null and succeeded.outcome == ChargeResult.Outcome.SUCCEEDED, "release at required duration must succeed")
	_expect(entity.begin_charge(config, &"charge", &"attack"), "entity must begin HOLD charge")
	entity._tick_charge(2.0)
	_expect(entity.is_charging() and is_equal_approx(entity.get_charge_ratio(), 1.0), "HOLD must remain active at full charge")
	entity.cancel_charge(&"test")
	var auto_config := ChargeConfig.new()
	auto_config.max_duration = 0.5
	auto_config.full_policy = ChargeConfig.FullPolicy.AUTO_RELEASE
	_expect(entity.begin_charge(auto_config, &"auto", &"attack"), "entity must begin AUTO_RELEASE charge")
	entity._tick_charge(0.5)
	_expect(not entity.is_charging(), "AUTO_RELEASE must resolve at max duration")
	entity.free()

func _reachable_subgraph(source: ComboGraph) -> ComboGraph:
	var filtered := ComboGraph.new()
	filtered.entry_state_id = source.entry_state_id
	var index: Dictionary = {}
	for state in source.states:
		if state != null and not index.has(state.state_id):
			index[state.state_id] = state
	var pending: Array[StringName] = [source.entry_state_id]
	var included: Dictionary = {}
	while not pending.is_empty():
		var state_id: StringName = pending.pop_back()
		if included.has(state_id) or not index.has(state_id):
			continue
		included[state_id] = true
		var state := index[state_id] as ComboState
		filtered.states.append(state)
		for transition in state.transitions:
			if transition != null:
				pending.append(transition.target_state_id)
	return filtered

func _test_charge_graph_branches() -> void:
	var graph := _reachable_subgraph(load("res://data/combos/sword_basic_combo.tres") as ComboGraph)
	var entity := Entity.new()
	var runtime := ComboRuntime.new()
	runtime.configure(entity, graph, null)
	var pressed := ComboEvent.make(ComboEvent.Kind.ATTACK_PRESSED, &"slash_down", &"attack", &"", true)
	_expect(runtime.handle_event(pressed), "slash_down press must enter charge graph state")
	_expect(runtime.get_current_state().state_id == &"charge_down" and entity.is_charging(), "charge graph state must start Entity charge")
	entity._tick_charge(0.1)
	var result := entity.release_charge()
	var failed_event := ComboEvent.make(ComboEvent.Kind.CHARGE_FAILED, &"", &"", &"", false, result)
	_expect(runtime.handle_event(failed_event), "failed charge event must be consumed")
	_expect(runtime.get_current_state().state_id == &"charge_failed", "failed charge must branch to recovery")
	entity.free()
