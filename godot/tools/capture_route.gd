extends SceneTree
## Developer contact sheets, taken from the running game viewport.
var game
var out := ''

func _initialize() -> void:
	if not '--test-run' in OS.get_cmdline_user_args():
		push_error('Pass --test-run to keep viewport captures isolated from player saves.')
		quit(2)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with('--frames='): out = arg.trim_prefix('--frames=')
	call_deferred('run_capture')

func snap(id: String) -> void:
	if game != null and id not in ['title','letter','book','garden-grown']:
		game.hud.notice_left = 0
	for _i in 5: await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var status := frame.save_png(out.path_join(id+'.png'))
	print('Frame ',id,' ',frame.get_size(),' status ',status)

func run_capture() -> void:
	if out.is_empty(): quit(2); return
	root.unfocusable = true
	await process_frame
	game = load('res://coast.tscn').instantiate()
	root.add_child(game)
	await snap('title')
	game.begin()
	game.hud.notice_left = 0
	await snap('street')
	if '--benchmark' in OS.get_cmdline_user_args():
		var frame_times: Array[float] = []
		var previous := Time.get_ticks_usec()
		for _i in 180:
			await process_frame
			var now := Time.get_ticks_usec()
			frame_times.append((now-previous)/1000.0)
			previous = now
		frame_times.sort()
		print('ART FRAME TIMING: ',JSON.stringify({'samples':frame_times.size(),'median_ms':frame_times[90],'p95_ms':frame_times[171],'viewport':str(root.size),'msaa_2d':root.msaa_2d}))
	game.set_location(true,558)
	await snap('mailroom')
	game.use_nearby()
	await snap('letter')
	game.close_panel()
	game.open_book()
	await snap('book')
	game.close_panel()
	game.open_terminal()
	await snap('terminal')
	game.close_terminal()
	game.set_location(false,1050)
	game.journey.interact('harbor',1050)
	game.update_display()
	await snap('harbor')
	game.journey.action('cancel',1050)
	game.set_location(false,1750)
	await snap('garden')
	for bed in ['west','east']:
		game.journey.state.garden.beds[bed].growth = 1.0
		game.journey.state.garden.beds[bed].watered = true
	game.journey.state.garden.broadcast = true
	game.update_display()
	await snap('garden-grown')
	game.set_location(false,2210)
	for count in range(4):
		game.journey.state.bridge.boards = count
		game.journey.state.bridge.built = count == 3
		game.update_display()
		await snap('bridge-%d' % count)
	game.set_location(false,3040)
	await snap('lighthouse')
	game.hud.mode = 'pause'
	await snap('pause')
	game.hud.mode = 'route'
	game.set_location(false,860)
	game.launch_skiff(0)
	await snap('bay')
	game.bay.toggle_chart()
	await snap('chart')
	game.queue_free()
	game = null
	for _i in 3: await process_frame
	var audio_deadline := Time.get_ticks_msec() + 100
	while Time.get_ticks_msec() < audio_deadline: await process_frame
	quit(0)
