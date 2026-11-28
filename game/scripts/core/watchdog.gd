extends Node
## Closes automated runs (screenshots, benchmarks, screen checks, the flow test) after a hard
## time limit. It has no dependencies on the rest of the game on purpose: if a script fails to
## compile, the game window would otherwise sit open doing nothing until someone closed it.
## Autoloaded as `Watchdog`. Normal play (no such switches) is never affected.

var _limit: float = 0.0
var _elapsed: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var delay := 6.0
	var automated := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot-delay="):
			delay = float(arg.get_slice("=", 1))
		elif arg.begins_with("--shot=") or arg.begins_with("--screen="):
			automated = true
		elif arg.begins_with("--bench"):
			automated = true
			delay = maxf(delay, (float(arg.get_slice("=", 1)) if arg.contains("=") else 12.0) + 10.0)
		elif arg == "--flow-test":
			automated = true
			delay = maxf(delay, 1500.0)
	if automated:
		_limit = delay + 45.0
	else:
		set_process(false)


func _process(delta: float) -> void:
	# Real time, so a changed Engine.time_scale does not stretch the limit.
	_elapsed += delta / maxf(Engine.time_scale, 0.01)
	if _elapsed >= _limit:
		push_error("Watchdog: automated run exceeded %d s and was closed" % int(_limit))
		get_tree().quit(3)
