/* GameH prototype

29 Mar 2026 - implementing ECS
Trying to replace the messy Actor/Entity relationship from previous versions.
Entity exists at the engine level. 
Attach components to generic entities. 
Let the ECS manage the homogenous components.

27 Mar 2026 - idle engine tinkerkering
*/

#load "engine.jai";

game_plugin := EnginePlugin.{
	name = "game",
	proc_init 	= game_init,
	proc_deinit = game_deinit,
	proc_tick 	= game_tick,
	proc_render = game_render,
};

// ~~~~~~~ Colors ~~~~~~~ 
//https://lospec.com/palette-list/pico-8
C_BLACK 	:: Vector4.{0,0,0, 1};
C_WHITE 	:: Vector4.{1, 0.945, 0.91, 1};
C_GREY 		:: Vector4.{0.761, 0.765, 0.78, 1};
C_GREY2 	:: Vector4.{0.514, 0.463, 0.612, 1}; // purple
C_GREY3 	:: Vector4.{0.373, 0.341, 0.31, 1};
C_BLUE		:: Vector4.{0.161, 0.678, 1, 1};
C_BLUE2		:: Vector4.{0.114, 0.169, 0.325, 1};
C_RED		:: Vector4.{1, 0, 0.302, 1};
C_RED2		:: Vector4.{0.494, 0.145, 0.325, 1};
C_PINK		:: Vector4.{1, 0.467, 0.659, 1};
C_GREEN 	:: Vector4.{0, 0.894, 0.212, 1};
C_GREEN2 	:: Vector4.{0, 0.529, 0.318, 1};
C_YELLOW 	:: Vector4.{1, 0.925, 0.153, 1};
C_ORANGE 	:: Vector4.{1, 0.639, 0, 1};
C_ORANGE2 	:: Vector4.{0.671, 0.322, 0.212, 1};
C_ORANGE3 	:: Vector4.{1, 0.8, 0.667, 1};

GameState :: struct {
	paused := false;
	world : *World;
	player : *Entity;
}
game := GameState.{};

game_init :: () {
	log("~~ Game Init ~~ \n");
	
	register_cmd("reset", (cmd : TerminalCommand, args: .. Any) { game_restart(); });

	game_begin();
}

game_deinit :: () {
	game_end();
	log("~~ Game Deinit ~~\n");
}

game_begin :: () {
	log("~~ Game Begin ~~\n");
	game = .{};

	game.world = world_init();
	assert(game.world != null);

	// Entity definitions
	game.player = entity_init(game.world);
	game.player.position = Vector3.{400, 200, 0};

	//@TODO bad interface for specifying SpriteComponent
	component : *SpriteComponent = add_sprite_component(game.player);
	//component.sprite = asset_get("s_bug", Sprite);

	//@TODO using new asset manager, still don't have serialized sprite assets
	component.sprite = Sprite.{
		texture_guid = "t_bug",
		frame_count = 4,
		frame_size = .{32,32},
		play_length = 0.4,
	};
	asset_register("s_bug2", *component.sprite);
	sprite_rebuild(*component.sprite);
}

game_end :: () {
	log("~~ Game End ~~\n");
	worlds_end();
}

game_restart :: () {
	log("Game Restart\n");
	game_end();
	game_begin();
}

game_tick :: (dt : float) {
	if is_input_pressed(.TAB) {
		game.paused = !game.paused;
		play_sound("SFX_pause");

		if game.paused 	log("Game paused\n");
		else 			log("Game unpaused\n");
	}
	if is_input_pressed(.ENTER) game_restart();

	if game.paused  return;

	speed := 1000*dt;
	if is_input_down(.ARROW_UP) 	game.player.position.y += speed;
	if is_input_down(.ARROW_DOWN) 	game.player.position.y -= speed;
	if is_input_down(.ARROW_LEFT) 	game.player.position.x -= speed;
	if is_input_down(.ARROW_RIGHT) 	game.player.position.x += speed;

	if is_input_pressed(.F2) 	game.player.scale = .{1,1,1};
	if is_input_pressed(.F3) 	game.player.scale *= 1.25;
	if is_input_pressed(.F4) 	game.player.scale *= 0.75;
}

game_render :: (dt : float) {
	world_render(game.world, dt);

	ui_text_line(1, "GamaH");
	ui_text_line(2, "[TAB] pause=%", game.paused);
	ui_text_line(3, "[Enter] restart");
	ui_text_line(4, "[F2] Scale reset");
	ui_text_line(5, "[F3/F4] Scale");
	ui_text_line(6, "[ARROWS] move");
}
