extends RefCounted
## Input half of the Focus drawing schemes: reads pad frames, answers with one event per step.
## It never equips, fires or touches time; PlayerController does that with the answer.
## All times except the recharge are real seconds.

const HOLD_TO_OPEN := 0.15   # focus_hold: a shorter press is a shot
const REST_TO_FINISH := 0.10 # focus_click: thumb off the stick this long ends the drawing
const UNGATE := 0.25         # an already tilted stick must move this far before it draws

var active := false
var by_mouse := false
var elapsed := 0.0
var charged := true

var _recharge := 0.0
var _trigger := false
var _trigger_time := 0.0
var _press_used := false     # this press opened Focus or was cancelled: letting go must not fire
var _refused := false
var _clicked := false
var _rest := 0.0
var _gate := Vector2.INF

func recharge(delta: float) -> void:
	if charged or active:
		return
	_recharge -= delta
	charged = _recharge <= 0.0

func refill() -> void:
	charged = true

func open(stick: Vector2, deadzone: float, mouse: bool, recharge_time: float) -> void:
	active = true
	by_mouse = mouse
	elapsed = 0.0
	_rest = 0.0
	_press_used = true
	_gate = stick if stick.length() > deadzone * 0.75 else Vector2.INF
	if recharge_time > 0.0:
		charged = false
		_recharge = recharge_time

func close() -> void:
	active = false
	_press_used = true

## Time ran out with nothing drawn and the trigger still down: letting go is a shot again.
func shot_on_release() -> void:
	_press_used = false
	_refused = true

## True while the stick is still where it was when Focus opened: that tilt was aiming, not drawing.
func stick_waits(stick: Vector2, deadzone: float) -> bool:
	if _gate == Vector2.INF:
		return false
	if stick.length() > deadzone * 0.75 and stick.distance_to(_gate) < UNGATE:
		return true
	_gate = Vector2.INF
	return false

## Returns "", "open", "refused", "fire", "finish", "rest" or "timeout".
func step(scheme: String, pad: Dictionary, dt: float, can_open: bool, deadzone: float, has_ink: bool, time_limit: float) -> String:
	var rt := float(pad.get("rt", 0.0))
	var was := _trigger
	_trigger = rt > 0.22 if _trigger else rt > 0.48   # same hysteresis as Classic
	var click := bool(pad.get("rs", false))
	var clicked := click and not _clicked
	_clicked = click
	if active:
		elapsed += dt
		if time_limit > 0.0 and elapsed >= time_limit - 0.0001:
			return "timeout"
		if by_mouse:
			return ""
		if scheme == "focus_hold":
			return "" if _trigger else "finish"
		if clicked:
			return "finish"
		var stick := Vector2(float(pad.get("rx", 0.0)), float(pad.get("ry", 0.0)))
		_rest = _rest + dt if has_ink and stick.length() < deadzone * 0.75 else 0.0
		return "rest" if _rest >= REST_TO_FINISH - 0.0001 else ""
	if scheme == "focus_click":
		if clicked:
			return "open" if can_open else "refused"
		return "fire" if _trigger and not was else ""
	if _trigger and not was:
		_trigger_time = 0.0
		_press_used = false
		_refused = false
	if _trigger:
		_trigger_time += dt
		if _trigger_time > HOLD_TO_OPEN and not _press_used and not _refused:
			_refused = not can_open
			return "open" if can_open else "refused"
	elif was and not _press_used:
		return "fire"
	return ""
