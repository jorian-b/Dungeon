extends RefCounted
## Runs a tool script several times at once. Separate processes, because the rules run no faster on
## several threads: Godot makes them wait for each other.

## Leaves enough of the computer free to keep working on it.
static func how_many() -> int:
	return clampi(OS.get_processor_count() / 3, 1, 8)


## One process for each list of arguments. Gives what each of them printed. Every frame counts as 1/60 of a
## second, however long it took, so animations play the same on a busy computer, and nobody waits for them.
static func run(script: String, jobs: Array[PackedStringArray]) -> Array[String]:
	var threads: Array[Thread] = []
	for job in jobs:
		var arguments := PackedStringArray(["--headless", "--fixed-fps", "60", "--path", ProjectSettings.globalize_path("res://"), "-s", script, "--"])
		arguments.append_array(job)
		var thread := Thread.new()
		thread.start(_run_one.bind(arguments))
		threads.append(thread)
	var printed: Array[String] = []
	for thread in threads:
		printed.append(thread.wait_to_finish())
	return printed


static func _run_one(arguments: PackedStringArray) -> String:
	var output := []
	OS.execute(OS.get_executable_path(), arguments, output, true)
	return "".join(output)
