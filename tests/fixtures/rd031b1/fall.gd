extends "res://tests/fixtures/rd031b1/replay.gd"
## This writer stops before any key can repair a part. The following cold
## reader exercises a real, unassisted recovery from the saved impact.
func run() -> void:
	var resume:=OS.get_cmdline_user_args().has("--restore")
	if await open(resume):
		if resume:
			await verify_resume(false)
			await repair()
			await leave()
		else:
			await play_intro()
	await stop()
	print("RD-031B.1 fall · ",checks," checks · ",failures," failures")
	quit(1 if failures else 0)
