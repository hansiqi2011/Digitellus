class_name ComboRuntime
extends RefCounted

const MAX_EVENTS_PER_DRAIN := 64

var _owner: Entity = null
var _graph: ComboGraph = null
var _affinity: WeaponAffinity = null
var _state_index: Dictionary = {}
var _current_state: ComboState = null
var _state_elapsed: float = 0.0
var _history := ComboHistory.new()
var _event_queue: Array[ComboEvent] = []
var _processing_events: bool = false
var _latest_attack_result: AttackResult = null
var _combo_index: int = -1

var last_was_accidental: bool = false

func configure(owner: Entity, graph: ComboGraph, affinity: WeaponAffinity) -> void:
	_owner = owner
	_graph = graph
	_affinity = affinity
	_state_index = graph.build_index() if graph != null else {}
	reset(&"configure")

func reset(_reason: StringName = &"") -> void:
	_history.clear()
	_latest_attack_result = null
	_combo_index = -1
	_state_elapsed = 0.0
	_event_queue.clear()
	last_was_accidental = false
	_current_state = _state_index.get(_graph.entry_state_id, null) as ComboState if _graph != null else null

func tick(delta: float) -> void:
	if _current_state == null:
		return
	_state_elapsed += delta
	if _current_state.timeout > 0.0 and _state_elapsed >= _current_state.timeout:
		_state_elapsed = 0.0
		handle_event(ComboEvent.make(ComboEvent.Kind.STATE_TIMEOUT))

func handle_event(event: ComboEvent) -> bool:
	if event == null or _current_state == null:
		return false
	_event_queue.append(event)
	if _processing_events:
		return true
	_processing_events = true
	var first_consumed := false
	var processed := 0
	while not _event_queue.is_empty():
		var queued := _event_queue.pop_front() as ComboEvent
		var consumed := _process_event(queued)
		if processed == 0:
			first_consumed = consumed
		processed += 1
		if processed >= MAX_EVENTS_PER_DRAIN:
			push_error("ComboRuntime stopped a probable zero-time event cycle.")
			_event_queue.clear()
			break
	_processing_events = false
	return first_consumed

func _process_event(event: ComboEvent) -> bool:
	var transition := _find_transition(_current_state, event)
	# 普通攻击入口是全局后备；具体连招状态的边优先。
	if transition == null and _graph != null and _current_state.state_id != _graph.entry_state_id:
		if event.kind in [ComboEvent.Kind.ATTACK_PRESSED, ComboEvent.Kind.BUFFERED_ATTACK]:
			var entry := _state_index.get(_graph.entry_state_id, null) as ComboState
			transition = _find_transition(entry, event)
	if transition == null:
		return false
	var target := _state_index.get(transition.target_state_id, null) as ComboState
	if target == null or not _can_enter(target):
		return false
	var old_state := _current_state
	var result: ComboStepResult = null
	if old_state.behavior != null:
		result = old_state.behavior.exit(self, event)
	if result != null:
		result.source_state_id = old_state.state_id
		_history.set_result(old_state.state_id, result)
	_current_state = target
	_state_elapsed = 0.0
	if target.behavior != null:
		target.behavior.enter(self, event)
	return true

func _find_transition(state: ComboState, event: ComboEvent) -> ComboTransition:
	if state == null:
		return null
	var matched: ComboTransition = null
	for transition in state.transitions:
		if transition != null and transition.matches(self, event):
			if matched != null:
				push_error("ComboRuntime: state '%s' has ambiguous transitions for event %s." % [state.state_id, ComboEvent.Kind.keys()[event.kind]])
				return null
			matched = transition
	return matched

func _can_enter(state: ComboState) -> bool:
	last_was_accidental = false
	if state.unlock_id == &"" or _affinity == null or _affinity.is_node_unlocked(state.unlock_id):
		return true
	if _affinity.try_accidental_trigger(state.unlock_id):
		last_was_accidental = true
		return true
	return false

func start_attack(behavior: AttackBehavior, cause: ComboEvent) -> void:
	_combo_index += 1
	if _owner != null and _owner.has_method("start_combo_attack"):
		_owner.call("start_combo_attack", behavior, cause, self)

func begin_charge(config: ChargeConfig, cause: ComboEvent) -> void:
	if _owner == null:
		return
	if not _owner.begin_charge(config, _current_state.state_id, cause.action_name):
		reset(&"charge_rejected")
		return
	if not cause.held:
		_owner.release_charge()

func begin_recovery(duration: float) -> void:
	if _owner != null:
		_owner.begin_recovery(duration)

func record_attack_result(result: AttackResult) -> void:
	_latest_attack_result = result
	if result != null and result.source_state_id != &"":
		_history.set_result(result.source_state_id, result)

func get_result(state_id: StringName) -> ComboStepResult:
	return _history.get_result(state_id)

func get_charge_result(state_id: StringName) -> ChargeResult:
	return _history.get_result(state_id) as ChargeResult

func get_latest_attack_result() -> AttackResult:
	return _latest_attack_result

func get_combo_index() -> int:
	return maxi(_combo_index, 0)

func get_current_state() -> ComboState:
	return _current_state

func has_graph() -> bool:
	return _graph != null and _current_state != null
