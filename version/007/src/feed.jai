/* feed.jai - feed of available clips

4 April 2026 - prototype

Clip feed
1. display clip metadata, previews
2. click to play

*/

feed_plugin := EnginePlugin.{
	name = "feed",
	proc_init 	= feed_init,
	proc_deinit = feed_deinit,
	proc_tick 	= feed_tick,
	proc_render = feed_render,
};

feed_init :: () {
	clip_add("c_test");
	clip_add("c_meme");
	clip_add("c_meme2");

	//@TODO temp while working on editor
	clip := asset_get("c_test", Clip);
	editor_edit(clip);
}

feed_deinit :: () {}

feed_tick :: (dt : float) { }

feed_render :: (dt : float) {
	y := window.height - 200;

	for clips {
		if button(Rect.{200, xx y,400,100}, it.guid, identifier=it_index) {
			clip := asset_get(it.guid, Clip);
			editor_edit(clip);
		}
		y -= 100;
	}

	ui_text_line(1, "ClipIt Feed");
}

clips : [..]*Clip;

// create and register a clip in our asset manager
clip_add :: (guid : string) {
	success, clip := clip_init(guid);
	if success {
		array_add(*clips, clip);
	}
}