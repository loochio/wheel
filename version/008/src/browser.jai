// browser plugin
// 10 April 2026

browser_plugin := EnginePlugin.{
	name = "browser",
	proc_init 	= browser_init,
	proc_deinit = browser_deinit,
	proc_tick 	= browser_tick,
	proc_render = browser_render,
};

browser_init :: () {
	log("clip browser init\n");

	// scene init
	scene = .{};
	scene.root = entity_new();

	success, clip := browser_parse("E:/dev/jengA11/assets/content/empty.clip");
	//assert(success);
};

browser_deinit :: () {
	//traverse entire scene, free all entites and resources
	free(scene.root);

	//@CLEAN array_reset(*scene.clips);
};

browser_tick :: (dt : float) {};

browser_render :: (dt : float) {
	hud_text("Clip Browser");
};


// Top level scene of the entire browser session
BrowserScene :: struct {
	root : *Entity;
}
scene : BrowserScene;

browser_parse :: (path : string) -> (success : bool, *Entity) {
	log("parse file, path=%\n", path);

	buffer, success := read_entire_file(path);
	defer string_reset(*buffer);

	if !success || buffer.count == 0 {
		log_error("Failed to load asset: %\n", path);
		return false, null;
	}

	//@TOOD parse each tag
	// build struct for each tag
	print("%\n\n", buffer);

	n := buffer.count;
	start := 0;
	end := 0;
	for buffer {
		if it == ">" {
			start = it_index+1;
			break;
		}
	}

	while buffer[start] == " " {
		start += 1;
	}

	for start..buffer.count {
		if buffer[it] == "<" {
			end = it-1;
			break;
		}
	}

	content : string;
	content.data = buffer.data + start;
	content.count = buffer.count - start - end;
	print("parsed, start=% end=%: %\n", start, end, content);

	//@TODO
	return false, null;
}
