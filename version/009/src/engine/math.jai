// math.jai - common math util, collisions
// 2 Dec 2026

EPS_HIGH 	:: 0.0001;
EPS_LOW 	:: 0.01;

Box :: struct {
	x : float = 0;
	y : float = 0;
	w : float = 0;
	h : float = 0;
}

AABB :: struct {
	lower : Vector2;
	upper : Vector2;
}

Collider :: struct {
	type := ColliderType.Inactive;
	shape := ColliderShape.Circle;
	size : Vector2;
	flags : ColliderFlags;
	enabled := true;
	asleep := false;

	//@TODO maybe store in global map so we don't need to set this for every collider
	is_a : ColliderMask;
	collides_with : ColliderMask;
}

ColliderType :: enum u8 {
	Inactive;
	Static;
	Dynamic;
	Kinematic;
	Trigger;
}

ColliderShape :: enum u8 {
	Circle;
	Box; //@TODO
}

ColliderMask :: enum_flags u8 {
	Pawn;
	Wall;
	Hero;
}

ColliderFlags :: enum_flags u8 {
	//Enabled; @TODO add these eventually
	//Asleep;
	Overlapping;
}

collider_reset :: (c : *Collider) {
	c.type = ColliderType.Inactive;
	c.shape = ColliderShape.Circle;
	c.size = Vector2.{0,0};
	c.enabled = true;
	c.asleep = false;
	c.is_a = 0;
	c.collides_with = 0;
}

is_overlap :: (apos : Vector2, a : *Collider, bpos : Vector2, b : *Collider) -> bool{
	if !b.enabled return false;
	if b.type == .Inactive return false;
	if a.is_a & b.collides_with == 0 return false;

	if a.shape == .Circle && b.shape == .Circle {
		return is_overlap_circle(apos, a.size.x, bpos, b.size.x);
	}

	if a.shape == .Box && b.shape == .Box {
		//@TODO
		//return is_overlap_aabb();
	}

	if a.shape == .Circle && b.shape == .Box {
		return is_overlap_circle_box(apos, a.size.x, bpos, b.size);
	}
	if b.shape == .Circle && a.shape == .Box {
		return is_overlap_circle_box(bpos, b.size.x, apos, a.size);
	}

	assert(false, "Unsupported combo, a=% b=%", a.shape, b.shape);
	return false;
}

is_in_circle :: (pos : Vector2, circle_center : Vector2, radius : float) -> bool {
	dist2 := distance_squared(pos, circle_center);
	return dist2 < (radius*radius);
}

is_overlap_circle :: (c0 : Vector2, r0 : float, c1 : Vector2, r1 : float) -> bool {
	dist := distance(c0, c1);
	return dist < (r0 + r1);
}

is_overlap_circle_box :: (p0 : Vector2, r0 : float, p1 : Vector2, size1 : Vector2) -> bool{
	edge_x := clamp(p0.x, p1.x-size1.x/2., p1.x+size1.x/2.);
	edge_y := clamp(p0.y, p1.y-size1.y/2., p1.y+size1.y/2.);
	dx := p0.x - edge_x;
	dy := p0.y - edge_y;
	dist2 := dx*dx + dy*dy;
	return dist2 <= (r0*r0);
}

is_in_box :: (pos : Vector2, box : Box) -> bool {
	return pos.x > box.x-box.w/2. && pos.x < box.x+box.w/2.
		&& pos.y > box.y-box.h/2. && pos.y < box.y+box.h/2.;
}

get_box_intersection :: (a : Box, b : Box) -> bool, Box {
	xmin := max(a.x-a.w/2., b.x-b.w/2.);
	xmax := min(a.x+a.w/2., b.x+b.w/2.);
	ymin := max(a.y-a.h/2., b.y-b.h/2.);
	ymax := min(a.y+a.h/2., b.y+b.h/2.);

	if xmin < xmax && ymin < ymax {
		w := xmax-xmin;
		h := ymax-ymin;
		return true, Box.{xmin+w/2., ymin+h/2., w, h};
	}
	return false, Box.{};
}

linear_move :: (position : *Vector2, velocity : *Vector2, dt : float) {
    position.x += velocity.x * dt;
    position.y += velocity.y * dt;
}

is_nearly_zero :: (value : float) -> bool {
	return value < EPS_HIGH && value > -EPS_HIGH;
}

is_nearly_zero :: (value : float64) -> bool {
	return value < EPS_HIGH && value > -EPS_HIGH;
}

is_nearly_equal :: (a : float, b : float) -> bool {
	return is_nearly_zero(a - b);
}

is_nearly_equal :: (a : float64, b : float64) -> bool {
	return is_nearly_zero(a - b);
}
