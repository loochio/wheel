// sound.jai
// 2 Dec 2026

using JaiSound :: #import "Sound_Player";

SYSTEM_SOUND :: EngineSystem.{
	name = "sound",
	proc_init 	= sound_init,
	proc_deinit = sound_deinit,
	proc_tick 	= sound_tick,
	proc_render = (dt : float){},
	flags = .RenderDisabled,
};

EngineSound :: struct {
	mute := false;
	music_stream : *Sound_Stream; //@TODO reimplment, disabled for now
}
sound := EngineSound.{};

SoundAsset :: struct {
	VERSION :: 1;
	guid : string;
	path : string; //relative path of this asset
	source_path : string; //path to source .wav this asset wraps
	sound : Sound_Data;
}

SOUNDS_EXT :: "sfxasset";

sound_init :: () {
	log("++ sound initialized");
	JaiSound.sound_player_init(.{update_from_a_thread = true});
}

sound_deinit :: () {
	log("-- sound deinitialized");
	JaiSound.sound_player_shutdown();
}

sound_tick :: (dt : float) {
	JaiSound.update();
}

is_valid :: (sfx : *SoundAsset) -> bool {
	return is_valid(sfx.guid);
}

sound_alloc :: () -> *SoundAsset {
	return pool_alloc(*assets.sounds);
}

sound_free :: (sfx : *SoundAsset) {
	string_reset(*sfx.guid);
	string_reset(*sfx.path);
	string_reset(*sfx.source_path);

	// note
	// sfx.sound Sound_Data gets cleaned up by the SoundPlayer module.
}

sound_save :: (sfx : *SoundAsset) {
	builder: String_Builder;
	init_string_builder(*builder);

	ver := sfx.VERSION;
	append(*builder, cast(*u8)*ver, size_of(s64));

	guid_len := cast(*u8)*sfx.guid.count;
	append(*builder, guid_len, size_of(s64));
	append(*builder, sfx.guid);

	src_len := cast(*u8)*sfx.source_path.count;
	append(*builder, src_len, size_of(s64));
	append(*builder, sfx.source_path);

	path := tprint("%/%.%", cfg.asset_folder, sfx.guid, SOUNDS_EXT);
	write_entire_file(path, *builder);
	reset(*builder);
	log("Saved %\n", path);

	if !table_contains(*assets.sounds_table, sfx.guid) {
		log("\tSFX table, initial update, %", sfx.guid);
		table_set(*assets.sounds_table, sfx.guid, sfx);
	}
}

sound_load :: (filename : string) -> *SoundAsset{
	path := tprint("%/%", cfg.asset_folder, filename);
	buffer, success := read_entire_file(path);

	if !success {
		log_error("Failed to load asset: %\n", path);
		return null;
	}

	sfx := sound_alloc();

	// version
	VERSION := 0;
	consume_u8_and_length(*buffer, cast(*u8)*VERSION, size_of(s64));
	assert(VERSION == sfx.VERSION, "ver=%", VERSION);

	// guid
	guid_len := 0;
	consume_u8_and_length(*buffer, cast(*u8)*guid_len, size_of(s64));
	sfx.guid = alloc_string(guid_len);
	consume_u8_and_length(*buffer, sfx.guid.data, guid_len);
	
	// texture source
	src_len := 0;
	consume_u8_and_length(*buffer, cast(*u8)*src_len, size_of(s64));
	sfx.source_path = alloc_string(src_len);
	consume_u8_and_length(*buffer, sfx.source_path.data, src_len);

	sound_resolve(sfx);

	sfx.path = sprint("%/%.%", cfg.asset_folder, sfx.guid, TEXTURE_EXT);

	assert(!table_contains(*assets.sounds_table, sfx.guid), "%", sfx.guid);
	table_set(*assets.sounds_table, sfx.guid, sfx);

	return sfx;
}

sound_load_from_file :: (name: string) -> Sound_Data {
	//@TODO move this "sound" hardcoding to paths
    path := tprint("%/sound/%", paths.asset, name);
    return load_audio_file(path);
}

sound_resolve :: (sfx : *SoundAsset) {
	sfx.sound = sound_load_from_file(sfx.source_path);
	assert(sfx.sound.loaded, "Sound data was not loaded, path=%", sfx.path);
}

sound_set_guid :: (sfx : *SoundAsset, guid : string) {
	string_reset(*sfx.guid);
	sfx.guid = sprint(guid);
	string_reset(*sfx.path);
	sfx.path = sprint("%/%.%", cfg.asset_folder, guid, SOUNDS_EXT);
}

sound_get :: (guid : string) -> *SoundAsset {
	success, result := table_find(*assets.sounds_table, guid);
	assert(success, "%", guid);
	assert(result != null);
	return result;
}

sound_play :: (guid : string) -> *Sound_Stream {
	sfx := sound_get(guid);
	return sound_play(sfx);
}

sound_play :: (sfx : *SoundAsset) -> *Sound_Stream {
	return sound_play(*sfx.sound);
}

//@TODO need play_sound_random(pitch_min, pitch_max, vol_min, vol_max)
sound_play :: (data: *Sound_Data, category := Sound_Category.GENERAL_SFX) -> *Sound_Stream  {
	assert(data.loaded, "Sound data was not loaded");
    stream := JaiSound.make_stream(data, category);
    start_playing(stream);
    return stream;
}

sound_play_music :: (data: *Sound_Data) {
	assert(sound.music_stream == null);
	sound.music_stream = JaiSound.make_stream(data, .MUSIC);
	set_repeating(sound.music_stream, true);
    sound.music_stream.user_volume_scale *= 0.15;
    start_playing(sound.music_stream);
}

sound_mute_toggle :: () {
	if sound.mute {
		log("~~~ Sound UNMUTED ~~~\n");
		sound.mute = false;
		set_master_volume(1);
	}
	else {
		log("~~~ Game MUTED ~~~\n");
		sound.mute = true;
		set_master_volume(0);
	}
}

