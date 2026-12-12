@tool
class_name ComboEvent
extends RefCounted

enum Kind {
	ATTACK_PRESSED,
	ATTACK_RELEASED,
	BUFFERED_ATTACK,
	CHARGE_READY,
	CHARGE_FULL,
	CHARGE_SUCCEEDED,
	CHARGE_FAILED,
	CHARGE_INTERRUPTED,
	SWING_STARTED,
	HIT_REGISTERED,
	PARRY_SUCCEEDED,
	ATTACK_FINISHED,
	STATE_TIMEOUT,
	STUNNED,
	DIED,
}

var kind: Kind = Kind.ATTACK_PRESSED
var attack_id: StringName = &""
var action_name: StringName = &""
var direction: StringName = &""
var held: bool = false
var payload: Variant = null

static func make(
	p_kind: Kind,
	p_attack_id: StringName = &"",
	p_action_name: StringName = &"",
	p_direction: StringName = &"",
	p_held: bool = false,
	p_payload: Variant = null
) -> ComboEvent:
	var event := ComboEvent.new()
	event.kind = p_kind
	event.attack_id = p_attack_id
	event.action_name = p_action_name
	event.direction = p_direction
	event.held = p_held
	event.payload = p_payload
	return event
