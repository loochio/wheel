// tilemap.jai
// 2 Dec 2026

// TileGrid layout of indices, represents the object that exists in the world
// id is mapped to a unique Tilemap
// index is looked up in a TileMap, Tilemap translates index to tex slice
TileGrid :: struct () {
	layers : [..] TileGridLayer;
	position : Vector2; // world position origin
	CELL_SIZE :: 32.0;
}

TileGridLayer :: struct {
	grid : Grid(MAX_TILEGRID_CELLS, MAX_TILEGRID_CELLS, TileGridEntry);
	name : string;
	flags : TileGridLayerFlags = 0;
}

TileGridEntry :: struct {
	id := 0; 			// tilemap id
	slice : u8 = 0; 	//[0-15] dependent on neighbors, determines slice of tilemap to draw
}

TileGridLayerFlags :: enum_flags u8 {
	Hidden :: 1;
}

TileMap :: struct {
	texture_guid : string;
	id := 0;
}

MAX_TILEGRID_CELLS :: 128;
MAX_TILEMAPS :: 32;

tilemaps : Table(s64, TileMap);

tilemaps_init :: () {
	//@TODO remove tilemaps from global state.
	// init that Table in this function and return it here.
	// let the caller manage that Table state.
	//init(*tilemaps, MAX_TILEMAPS);

	tilemaps = .{};

	// hard assign these to IDs for serialization
	tilemaps_add("T_tm_grid", 1);
	tilemaps_add("T_tm_grass", 2);
	tilemaps_add("T_tm_brick", 3);
	tilemaps_add("T_tm_brick2", 4);
}

tilemaps_deinit :: () {
	for tilemaps {
		string_reset(*it.texture_guid);
	}
	deinit(*tilemaps);
}

tilemaps_add :: (texture_guid : string, id : s64) -> *TileMap {
	assert(is_valid(texture_guid));
	assert(!table_contains(*tilemaps, id), "id=%", id);
	tm := TileMap.{ 
		sprint(texture_guid), 
		id,
	};
	result := table_add(*tilemaps, id, tm);
	assert(result != null, "Texture GUID=% id=%", texture_guid, id);
	return result;
}

get_tilemap :: (id : s64) -> *TileMap{
	result := table_find_pointer(*tilemaps, id);
	assert(result != null, "Tilemap ID not found: %", id);
	return result;
}

is_valid_tilemap_id :: (id : s64) -> bool {
	return table_contains(*tilemaps, id);
}

is_valid :: (tg : *TileGrid) -> bool{
	return tg.layers.count > 0;
}

tilegrid_reset :: (tg : *TileGrid) {
	for * tg.layers {
		string_reset(*it.name);
	}
	array_reset(*tg.layers);
	tg.position = .{};
}

tilegrid_add_layer :: (tg : *TileGrid, name : string) {
	layer := array_add(*tg.layers);
	layer.name = sprint(name);
}

tilegrid_remove_layer :: (tg : *TileGrid, layer : s64) {
	assert(layer >= 0 && layer < tg.layers.count, "layer=%", layer);
	string_reset(*tg.layers[layer].name);
	array_unordered_remove_by_index(*tg.layers, layer);
}

tilegrid_clear_layer :: (tg : *TileGrid, layer : s64) {
	assert(layer >= 0 && layer < tg.layers.count, "layer=%", layer);
	for tg.layers[layer].grid {
		erase_tilegrid_cell(tg, layer, it_index.x, it_index.y);
	}
}

get_tilegrid_coords_from_pos :: (tg : *TileGrid, pos : Vector2) -> (x : s64, y : s64) {
	assert(is_pos_in_tilegrid(tg, pos));
	p := pos - tg.position;
	x := cast(s64)(p.x / tg.CELL_SIZE);
	y := cast(s64)(p.y / tg.CELL_SIZE);
	return x, y;
}

get_pos_in_tilegrid :: (tg : *TileGrid, x : s64, y : s64) -> Vector2 {
	result := Vector2.{
		(x+0.5) * tg.CELL_SIZE + tg.position.x,
		(y+0.5) * tg.CELL_SIZE + tg.position.y
	};
	assert(is_pos_in_tilegrid(tg, result), "result:% | %,%", result, x, y);
	return result;
}

is_pos_in_tilegrid :: (tg : *TileGrid, pos : Vector2) -> bool {
	assert(is_valid(tg));
	return pos.x >= tg.position.x 
		&& pos.y >= tg.position.y 
		&& pos.x <= tg.position.x+(tg.CELL_SIZE*tg.layers[0].grid.count_x)
		&& pos.y <= tg.position.y+(tg.CELL_SIZE*tg.layers[0].grid.count_y);
}

set_tilegrid_cell :: (tg : *TileGrid, layer : s64, x : s64, y : s64, tm_id : s64) {
	assert(is_valid(tg));
	assert(tm_id >= 0);
	assert(layer >= 0 && layer < tg.layers.count);

	if tm_id != 0 {
		assert(is_valid_tilemap_id(tm_id));

		entry := TileGridEntry.{tm_id, 0};
		grid_set(*tg.layers[layer].grid, x, y, entry);
		assert(grid_occupied(*tg.layers[layer].grid, x, y));
	}
	else {
		grid_remove(*tg.layers[layer].grid, x, y);
	}
	
	// update slice of all surrounding grid cells
	set_tilegrid_slice(tg, layer, x, y);
	set_tilegrid_slice(tg, layer, x+1, y);
	set_tilegrid_slice(tg, layer, x, y+1);
	set_tilegrid_slice(tg, layer, x-1, y);
	set_tilegrid_slice(tg, layer, x, y-1);
}

set_tilegrid_slice :: (tg : *TileGrid, layer : s64, x : s64, y : s64) {
	if !grid_occupied(*tg.layers[layer].grid, x, y) return;

	entry := grid_get(*tg.layers[layer].grid, x, y);
	entry.slice = get_tilegrid_slice(tg, layer, x, y);
	grid_set(*tg.layers[layer].grid, x, y, entry);
}

//@OPTIMIZE not sure if return-by-value is good idea here
get_tilegrid_entry :: (tg : *TileGrid, layer : s64, x : s64, y : s64) -> TileGridEntry {
	return grid_get(*tg.layers[layer].grid, x, y);
}

erase_tilegrid_cell :: (tg : *TileGrid, layer : s64, row : s64, col : s64) {
	set_tilegrid_cell(tg, layer, row, col, 0);
}

get_tilegrid_slice :: (tg : *TileGrid, layer : s64, x : s64, y : s64) -> u8 {
	grid := *tg.layers[layer].grid;
	if(has_neighbor(grid, x, y, .North|.East|.South|.West)) return 9;

	if(has_neighbor(grid, x, y, .North|.West|.South)) return 10;
	if(has_neighbor(grid, x, y, .North|.East|.South)) return 8;
	if(has_neighbor(grid, x, y, .East|.South|.West)) return 13;
	if(has_neighbor(grid, x, y, .North|.East|.West)) return 5;

	if(has_neighbor(grid, x, y, .West|.South)) return 14;
	if(has_neighbor(grid, x, y, .East|.South)) return 12;
	if(has_neighbor(grid, x, y, .North|.South)) return 11;
	if(has_neighbor(grid, x, y, .North|.West)) return 6;
	if(has_neighbor(grid, x, y, .North|.East)) return 4;
	if(has_neighbor(grid, x, y, .East|.West)) return 1;

	if (has_neighbor(grid, x, y, .North)) return 7;
	if (has_neighbor(grid, x, y, .East)) return 0;
	if (has_neighbor(grid, x, y, .South)) return 15;
	if (has_neighbor(grid, x, y, .West)) return 2;
	return 3;
}

tilegrid_shift_layer_up :: (tg : *TileGrid, layer : s64) -> (changed:bool, new_layer_index:s64){
	if layer == tg.layers.count-1 return false, layer;

	assert(layer >= 0 && layer < tg.layers.count-1, "%", layer);
	temp := tg.layers[layer];
	tg.layers[layer] = tg.layers[layer+1];
	tg.layers[layer+1] = temp;
	return true, layer+1;
}

tilegrid_shift_layer_down :: (tg : *TileGrid, layer : s64) -> (changed:bool, new_layer_index:s64){
	if layer == 0 return false, layer;

	assert(layer > 0 && layer <= tg.layers.count-1, "%", layer);
	temp := tg.layers[layer];
	tg.layers[layer] = tg.layers[layer-1];
	tg.layers[layer-1] = temp;
	return true, layer-1;
}

//@TODO just use our wrappers in gfx.jai, don't re-roll all of this logic.
gfx_draw_tilemap :: (tilemap_id : s64, slice : u8, window_pos : Vector2, scale := Vector2.{1,1}, tint := WHITE, use_window_scale := true) {
	tm := get_tilemap(tilemap_id);
	assert(is_valid(tm.texture_guid));
	texture_asset := get_texture(tm.texture_guid);
	texture := texture_asset.texture;
	
	// uv calculation based on slice
	assert(slice >= 0 && slice <= 15, "slice=%", slice);
	slice_x := slice % 4;
	slice_y := slice / 4;
	CELL_SIZE :: 32.;
	subX : float = slice_x*CELL_SIZE;
    subY : float = slice_y*CELL_SIZE;
    subW : float = CELL_SIZE;
    subH : float = CELL_SIZE;

	texW := texture.width;
	texH := texture.height;
	uv0x := Vector2.{subX / texW, subY / texH};
    uv1x := Vector2.{(subX+subW) / texW, subY / texH };
    uv2x := Vector2.{(subX+subW) / texW, (subY+subH) / texH};
    uv3x := Vector2.{subX / texW, (subY+subH) / texH};

    ws := ifx use_window_scale then get_window_aspect_scale() else 1.;
	h := Vector2.{CELL_SIZE*scale.x*ws*0.5, 0};
    v := Vector2.{0, CELL_SIZE*scale.y*ws*0.5};
	p0 := window_pos - h - v;
    p1 := window_pos + h - v;
    p2 := window_pos + h + v;
    p3 := window_pos - h + v;
    //@TODO texture shader
	//gfx_set_shader(*texture, shader);

    gfx_draw_quad(p0, p1, p2, p3, tint, uv0=uv0x, uv1=uv1x, uv2=uv2x, uv3=uv3x);
}

