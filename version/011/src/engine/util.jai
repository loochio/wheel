// util.jai - general helper utilities for arrays, strings

string_reset :: (str : *string) {
	if str.count free(str.data);
	str.count = 0;
}

is_valid :: (str : string) -> bool{
	return str.count > 0;
}


Camera :: struct {
	position : Vector2;
	zoom := 1.0;
}

// ~~~~ Grids ~~~~

// Take from how_to/730_for_expansions
Grid :: struct (count_x: s64, count_y: s64, T: Type) {
    NUM_CELLS :: count_x*count_y;
    occupied : [NUM_CELLS] bool;
    values :   [NUM_CELLS] T;
}

grid_set :: (grid: *Grid, x: s64, y: s64, value: grid.T) {
    assert((x >= 0) && (x < grid.count_x));
    assert((y >= 0) && (y < grid.count_y));

    index := y*grid.count_x + x;
    grid.occupied[index] = true;
    grid.values[index] = value;
}

grid_remove :: (grid: *Grid, x: s64, y: s64) {
	assert((x >= 0) && (x < grid.count_x));
    assert((y >= 0) && (y < grid.count_y));

    index := y*grid.count_x + x;
    grid.occupied[index] = false;
    grid.values[index] = .{};
}

grid_get :: (grid : *Grid, x : s64, y : s64) -> grid.T {
	assert((x >= 0) && (x < grid.count_x));
    assert((y >= 0) && (y < grid.count_y));

    index := y*grid.count_x + x;
    return grid.values[index];
}

grid_occupied :: (grid : *Grid, x : s64, y : s64) -> bool {
	if x < 0 || x >= grid.count_x return false;
	if y < 0 || y >= grid.count_y return false;

    index := y*grid.count_x + x;
    return grid.occupied[index];
}

Coordinates :: struct {
    x, y: s64;
}

for_expansion :: (grid: Grid, body: Code, flags: For_Flags) #expand {
    for y: 0..grid.count_y-1 {
        for x: 0..grid.count_x-1 {
            index := y*grid.count_x + x;
            if !grid.occupied[index] continue;

            `it := grid.values[index];
            
            `it_index: Coordinates;  // Let's make a new type to provide as it_index.
            it_index.x = x;
            it_index.y = y;

            #insert body;
        }
    }
}

GridDirection :: enum_flags u8 {
	None 	:: 0;
	North 	:: 1;
	East 	:: 1<<1;
	South 	:: 1<<2;
	West 	:: 1<<3;
}

has_neighbor :: (grid : *Grid, x : s64, y : s64, direction : GridDirection) -> bool {
	result := true;
	if direction & .North 	{ result &= grid_occupied(grid, x, y+1); }
	if direction & .East 	{ result &= grid_occupied(grid, x+1, y); }
	if direction & .South 	{ result &= grid_occupied(grid, x, y-1); }
	if direction & .West 	{ result &= grid_occupied(grid, x-1, y); }
	return result;
}

