/* editor.jai

4 April 2026 - clipit editor prototype

*/

editor_plugin := EnginePlugin.{
	name = "editor",
	proc_init 	= editor_init,
	proc_deinit = editor_deinit,
	proc_tick 	= editor_tick,
	proc_render = editor_render,
};

EditorState :: struct {
	clip : *Clip;
	selection : *Entity;
	panning := false;

	popups : [..]Subwindow_Info;
	win_import : Subwindow_Info;
}
editor : EditorState;

CLIP_DEFAULT_GUID :: "c_default";

editor_init :: () {
	editor = .{};

	if asset_exists(CLIP_DEFAULT_GUID) {
		clip := asset_get(CLIP_DEFAULT_GUID, Clip);
		editor_set_clip(clip);
	}

	window_camera_center();
	window_camera_zoom_reset();

	{ // commands
        win := array_add(*editor.popups);
        win.rect = get_rect(0, 0, 200, 200);
        win.title_text = "Commands";
        win.draw = render_win_cmd;
    }
    { // timeline
    	win := array_add(*editor.popups);
        win.rect = get_rect(200, 0, 400, 200);
        win.title_text = "timeline";
        win.draw = render_win_timeline;
    }
    { // entity
    	win := array_add(*editor.popups);
        win.rect = get_rect(0, 200, 200, 400);
        win.title_text = "entities";
        win.draw = render_win_entity;
    }
    { // entity details
    	win := array_add(*editor.popups);
        win.rect = get_rect(200, 200, 200, 400);
        win.title_text = "entity details";
        win.draw = render_win_entity_details;
    }
    { // library
    	win := array_add(*editor.popups);
        win.rect = get_rect(xx (window.width-300), 0, 300, 400);
        win.title_text = "library";
        win.draw = render_win_library;
    }
    { // clip
    	win := array_add(*editor.popups);
        win.rect = get_rect(xx (window.width-500), 0, 200, 400);
        win.title_text = "clip";
        win.draw = render_win_clip;
    }
    { // import image
        editor.win_import.rect = get_rect(window.center.x, window.center.y, 500, 500);
        editor.win_import.title_text = "import texture";
        editor.win_import.draw = render_win_import;
        editor.win_import.open = false;
    }
}

editor_deinit :: () {
	window_camera_center();
	window_camera_zoom_reset();

	editor.clip.clipflags &= ~.RenderStageBG;
	array_reset(*editor.popups);
}

editor_render :: (dt : float) {
	if editor.clip == null {
		ui_text_line(1, "ClipIt Editor - NO CLIP FOUND");
		ui_text_line(2, "[Ctrl+N] new clip");
		return;
	}

	clip_render(editor.clip, dt);

	if editor.popups[0].open { add_subwindow(*editor.popups[0], *hud_theme.subwindow_theme); }
    if editor.popups[1].open { add_subwindow(*editor.popups[1], *hud_theme.subwindow_theme); }
    if editor.popups[2].open { add_subwindow(*editor.popups[2], *hud_theme.subwindow_theme); }
    if editor.popups[3].open { add_subwindow(*editor.popups[3], *hud_theme.subwindow_theme); }
    if editor.popups[4].open { add_subwindow(*editor.popups[4], *hud_theme.subwindow_theme); }
    if editor.popups[5].open { add_subwindow(*editor.popups[5], *hud_theme.subwindow_theme); }

    if editor.win_import.open { add_subwindow(*editor.win_import, *hud_theme.subwindow_theme); }

    //@TODO confused why this loop doesn't work
	//for * editor.popups {
	//	if it.open { 
	//		add_subwindow(it, *hud_theme.subwindow_theme); 
	//	}
	//}
    draw_popups();

	if editor.selection {
		sv := local_to_window(editor.selection.owner, editor.selection.position);
		draw_box(Box.{sv.x, sv.y, 20,20}, GREEN);
	}

	ui_text_line(1, "ClipIt Editor");
	ui_text_line(2, "[F2] Feed");
	ui_text_line(3, "[F5] Play");

	ui_text_line(4, "Selection: %", editor.selection);
	if editor.selection {
		ui_text_line(5, "Selection POS: %", editor.selection.position);
	}

	ui_text_line(11, "[2] clear selection");
	ui_text_line(12, "[ARROWS] selection - move");
	ui_text_line(13, "[Q] clip stage rendering");
	ui_text_line(14, "[SPACE] pan [%]", editor.panning);
	ui_text_line(15, "[R] reload");
}

editor_tick :: (dt : float) { 
	if is_input_pressed(.F1) set_plugin("feed");
	if is_input_pressed(.F5) player_init_and_play(editor.clip);

	//if is_input_pressed(49 /*1*/)  editor_add_image("t_human"); @CLEAN
	if is_input_pressed(50 /*2*/)  editor_selection_clear();

	editor.panning = is_input_down(32 /*space*/);
	offset :: 1.;
	offset_mult := ifx input_mod_shift then 10. else 1.;
	offset_move := offset * offset_mult;

	if editor.panning {
		if is_input_down(.ARROW_UP)  window_camera_move(.{0,-offset_move});
		if is_input_down(.ARROW_DOWN)  window_camera_move(.{0,offset_move});
		if is_input_down(.ARROW_LEFT)  window_camera_move(.{offset_move,0});
		if is_input_down(.ARROW_RIGHT)  window_camera_move(.{-offset_move,0});
	}
	else {
		if is_input_down(.ARROW_UP)  editor_selection_move(.{0,offset_move});
		if is_input_down(.ARROW_DOWN)  editor_selection_move(.{0,-offset_move});
		if is_input_down(.ARROW_LEFT)  editor_selection_move(.{-offset_move,0});
		if is_input_down(.ARROW_RIGHT)  editor_selection_move(.{offset_move,0});
	}
	
	if input_mod_ctrl && is_input_pressed(83 /*s*/)  editor_save();
	if input_mod_ctrl && is_input_pressed(78 /*n*/)  editor_new();

	if is_input_pressed(81 /*Q*/) clip_toggle(editor.clip, .RenderWithStageOnly);
	if is_input_pressed(82 /*R*/) 	editor_reload();
	if is_input_down(.PAGE_UP)  	window_camera_zoom(0.05);
	if is_input_down(.PAGE_DOWN)  	window_camera_zoom(-0.05);
	if is_input_pressed(.DELETE) 	editor_selection_delete();
}

editor_edit :: (clip : *Clip) {
	assert(clip != null);
	log("Selected [%] to edit.\n", clip.guid);
	set_plugin(editor_plugin.name);
	editor_set_clip(clip);
}

editor_set_clip :: (clip : *Clip) {
	assert(clip != null);

	EDITOR_FLAGS : ClipFlags : .RenderStageBG | .RenderStageOutline;

	// reset on the existing editted clip
	if editor.clip != null {
		editor.clip.clipflags &= ~EDITOR_FLAGS;
	}

	editor.clip = clip;
	editor.clip.clipflags &= ~.RenderWithStageOnly;
	editor.clip.clipflags |= EDITOR_FLAGS;
	editor.clip.position = .{0,0,0};
	//@CLEAN editor.clip.scale = .{0,0,0};
	editor_selection_clear();

	log("[Editor] beginning edit on: %\n", clip.guid);
}

editor_set_clip :: (guid : string) {
	//@TODO needs to accomodate multiple types
	clip := asset_get(guid, Clip);

	if !is_editor_type(clip) {
		log("Editor - failed to edit clip, unsupported type, guid=%\n", guid);
		return;
	}

	editor_set_clip(clip);
}

is_editor_type :: (guid : string) -> bool {
	asset := asset_get(guid, Clip);
	return is_editor_type(asset);
}

is_editor_type :: (asset : *Asset) -> bool {
	return asset.type == "Clip";
}

editor_new :: () {
	log("Create new clip\n");
	success, clip := clip_init(CLIP_DEFAULT_GUID);
	assert(success);
	editor_set_clip(clip);
}

editor_add_from_library :: (guid : string) {
	e := entity_child_init(editor.clip);
	e.label = sprint("%_%", guid, 0);
	e.rid = guid;
	editor_select(e);
}

editor_select :: (entity : *Entity) {
	editor.selection = entity;
}

editor_selection_clear :: () {
	editor.selection = null;
}

editor_selection_move :: (v : Vector2) {
	if editor.selection {
		editor.selection.position.x += v.x;
		editor.selection.position.y += v.y;
	}
}

editor_selection_delete :: () {
	if editor.selection == null return;
	entity_remove(editor.selection);
	editor_selection_clear();
}

editor_save :: () {
	asset_save(editor.clip);
}

editor_reload :: () {
	filename := tprint("%.%", editor.clip.guid, ASSET_EXT);
	clip := cast(*Clip)asset_load(filename);
	editor_set_clip(clip);
}

editor_import_start :: () {
	editor.win_import.open = true;
}

render_win_cmd :: (state: *Subwindow_State, r: Rect, data: *void) {
	layout := VerticalLayout.{ root=.{r.x, r.y, r.w, (cast(float)hud_font_pixel_height+4.)} };
	if button(ui_next(*layout), "New Clip") { editor_new(); }
	if button(ui_next(*layout), "Add Layer") { clip_layer_add(editor.clip); }
	if button(ui_next(*layout), "Add Frame") { clip_frame_add(editor.clip); }
	if button(ui_next(*layout), "Import Image") { editor_import_start(); }
}

render_win_timeline :: (state: *Subwindow_State, r: Rect, data: *void) {
	layout := VerticalLayout.{ root=.{r.x, r.y, r.w, (cast(float)hud_font_pixel_height+4.)} };
	for editor.clip.layers {
		// layer
		text := tprint("Layer[%]%", it_index, ifx it_index == editor.clip.active_layer_idx then " <<<" else "");
		rlayout := Rect.{layout.root.x, layout.root.y, 100, layout.root.h};
		if button(rlayout, text, identifier=it_index) { 
			clip_layer_select(editor.clip, it_index); 
		}

		//@TODO getting an identifier error
		//frames
		//fr := Rect.{layout.root.x+100, layout.root.y, 30, layout.root.h};
		//for frame, fidx : editor.clip.frames {
		//	ftext := ifx fidx == editor.clip.active_frame_idx then "[X]" else "-";
		//	id := fidx*(it_index+1);
		//	if button(fr, ftext, identifier=id) { 
		//		clip_frame_select(editor.clip, fidx); 
		//		clip_layer_select(editor.clip, it_index);
		//	}
		//	fr.x += 30;
		//}

		ui_next(*layout);
	}
}

render_win_entity :: (state: *Subwindow_State, r: Rect, data: *void) {
	layout := VerticalLayout.{ root=.{r.x, r.y, r.w, (cast(float)hud_font_pixel_height+4.)} };

	// entity tree - children of the active clip
	//for editor.clip.entities {
	for editor.clip.children {
		selected := it == editor.selection;
		text := tprint("%[%]", it.label, ifx selected then "SELECTED" else "");
		if button(ui_next(*layout), text, identifier=it_index) {
			editor_select(it);
		}
	}
}

render_win_entity_details :: (state: *Subwindow_State, r: Rect, data: *void) {
	layout := VerticalLayout.{ root=.{r.x, r.y, r.w, (cast(float)hud_font_pixel_height+4.)} };

	e := editor.selection;

	if e == null {
		ui_label(ui_next(*layout), "No entity selected");
		return;
	}

	ui_label(ui_next(*layout), "label: %", e.label);
	ui_label(ui_next(*layout), "pos: %", e.position);
	ui_label(ui_next(*layout), "scale: %", e.scale);
	ui_label(ui_next(*layout), "rotation: %", e.rotation);
	ui_label(ui_next(*layout), "flags: %", e.flags);
	ui_label(ui_next(*layout), "rid: %", e.rid);
	ui_label(ui_next(*layout), "entity: %", e);
	ui_label(ui_next(*layout), "owner: %", e.owner);
	ui_label(ui_next(*layout), "script: %", e.script);

	//@CLEAN
	//ui_label(ui_next(*layout), "clip: %", e.guid_clip);
	//ui_label(ui_next(*layout), "texture: %", e.guid_texture);
	//ui_label(ui_next(*layout), "script: %", e.guid_script);
	//ui_label(ui_next(*layout), "sound: %", e.guid_sound);
	
	//@CLEAN
	//owner : *Clip;
	//label : string; //unique id
	//frame := 0;		//timeline data
	//layer := 0;		//timeline data
}

render_win_library :: (state: *Subwindow_State, r: Rect, data: *void) {
	layout := VerticalLayout.{ root=.{r.x, r.y, r.w, (cast(float)hud_font_pixel_height+4.)} };

	// display all clips in library
	id := 0;
	for assets.table {
		id += 1;
		r := ui_next(*layout);

		if button(Rect.{r.x, r.y, r.w*0.2, r.h}, "Add", identifier=id) {
			editor_add_from_library(it.guid);
		}

		if is_editor_type(it.guid) {
			if button(Rect.{r.x+r.w*0.2, r.y, r.w*0.2, r.h}, "Edit", identifier=id) {
				editor_set_clip(it.guid);
			}
		}

		text := tprint("%", it.guid);
		ui_label(Rect.{r.x+r.w*0.4, r.y, r.w*0.6, r.h}, text);
	}
}

render_win_clip :: (state: *Subwindow_State, r: Rect, data: *void) {
	layout := VerticalLayout.{ root=.{r.x, r.y, r.w, (cast(float)hud_font_pixel_height+4.)} };

	ui_label(ui_next(*layout), "entity: %", editor.clip);
	ui_label(ui_next(*layout), "owner: %", editor.clip.owner);
	ui_label(ui_next(*layout), "GUID: %", editor.clip.guid);
	{
		text := tprint("Stage: %x%", editor.clip.stage_size.x, editor.clip.stage_size.y);
		ui_label(ui_next(*layout), text);
	}
	if button(ui_next(*layout), "Save") editor_save();
	if button(ui_next(*layout), "Reload") editor_reload();
	ui_label(ui_next(*layout), "Script: %", editor.clip.script);
	ui_label(ui_next(*layout), "pos: %", editor.clip.position);
	ui_label(ui_next(*layout), "scale: %", editor.clip.scale);
}

//@TODO hardcoded for t_bomb atm
render_win_import :: (state: *Subwindow_State, r: Rect, data: *void) {
	if button(r, "import") {
		editor.win_import.open = false;

		//@TODO read file
		//list all files
		// button for each one

		//@TODO almost 1:1 with asset_load_texture(..)
		guid := "t_bomb";
		asset := pool_alloc(*assets.textures_v2);
		asset.relative_path_to_src = "bomb.png";
		asset_register(guid, asset);
		path := tprint("%/%", paths.textures, asset.relative_path_to_src);
		texture_load_from_file(*asset.texture, path);
		asset_save(asset);
	}
}
