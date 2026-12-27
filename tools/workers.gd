extends RefCounted
## Runs a tool script several times at once. Separate processes, because the rules run no faster on
## several threads: Godot makes them wait for each other.

## Leaves enough of the computer free to keep working on it.
static func how_many() -> int:
	return clampi(OS.get_processor_count() / 3, 1, 8)


## One process for each list of arguments, as many at a time as how_many() says. Gives what each of them printed.
## Every frame counts as 1/60 of a second, however long it took, so animations play the same on a busy computer,
## and nobody waits for them.
static func run(script: String, jobs: Array[PackedStringArray]) -> Array[String]:
	var printed: Array[String] = []
	printed.resize(jobs.size())
	var next := [0]
	var lock := Mutex.new()
	var work := func() -> void:
		while true:
			lock.lock()
			var i: int = next[0]
			next[0] += 1
			lock.unlock()
			if i >= jobs.size():
				return
			var text := _run_one(PackedStringArray(["--headless", "--fixed-fps", "60",
				"--path", ProjectSettings.globalize_path("res://"), "-s", script, "--"]) + jobs[i])
			lock.lock()
			printed[i] = text
			lock.unlock()
	var threads: Array[Thread] = []
	for i in mini(how_many(), jobs.size()):
		threads.append(Thread.new())
		threads[-1].start(work)
	for thread in threads:
		thread.wait_to_finish()
	return printed


## The numbered rooms to check, one job each: those that were asked for, or else all of them.
static func rooms(asked: PackedStringArray) -> Array[PackedStringArray]:
	var jobs: Array[PackedStringArray] = []
	for number in Array(asked) if not asked.is_empty() else Floors.order():
		if not Floors.is_boss(int(number)):
			jobs.append(PackedStringArray([str(number)]))
	return jobs


static func _run_one(arguments: PackedStringArray) -> String:
	var output := []
	OS.execute(OS.get_executable_path(), arguments, output, true)
	return "".join(output)
