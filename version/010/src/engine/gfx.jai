// gfx.jai 
// 2 Dec 2026

#import "GL";

// ported from Simp/immediate.jai
GfxVertex :: struct {
    position:    Vector3;
    color_scale: Vector4;
    uv0:         Vector2;
    uv1:         Vector2;

    //@TODO
    //normal:      Vector3;
    //tangent:     Vector4;
}

GfxState :: struct {
	MAX_VERTICES :: 2400;
    vertices : [MAX_VERTICES] GfxVertex;
    vertex_count : s32 = 0;
}
gfxstate : GfxState;


//@TODO SDL port, not used yet
Shader :: struct {
	gl_handle : GLuint;
}

//@TODO SDL port, not used yet
Texture :: struct {
    gl_handle : GLuint;
    width : s32 = 1;
    height : s32 = 1;
    depth : s32 = 1;  // 'depth' is in case this is a 3D texture.
    mipmap_count : u16 = 1;
    array_length : u16 = 1;
    

	// Copied from Simp/texture.jai
    //format: Texture_Format;
    //flags:  Texture_Flags;
    //resource_size : u32;
    //using specific: Texture_Platform_Specific;
}

gfx_init :: () {
	gfxstate = .{};

	//@TODO SDL port
	//set_render_target(window_type);
//
	////@TODO put behind a runtime config, not sure what that default value needs to be
	//if !cfg.vsync {
	//	wglSwapIntervalEXT(0);
	//}
}

gfx_texture_set :: (shader : *Shader, texture : *Texture) {
    loc := glGetUniformLocation(shader.gl_handle, "diffuse_texture");

    if loc < 0 {
        log_error("Unable to find 'diffuse_texture' in the current shader.");
        return;
    }

    glActiveTexture(GL_TEXTURE0);
    glBindTexture(GL_TEXTURE_2D, texture.gl_handle);  // Bind handle to slot 0.
    glUniform1i(loc, 0);
}

gfx_set_scissor :: (x0 : s32, y0 : s32, x1 : s32, y1 : s32) {
	//@TODO SDL port
}

gfx_clear_scissor :: () {
	//@TODO SDL port
}

gfx_set_shader :: () {
	//@TODO SDL port
	//if shader== {
	//	case .Color; 		set_shader_for_color(true);
	//	case .ColorNoBlend; set_shader_for_color(false);
	//}
}

gfx_set_shader :: (texture : *Texture) {
	assert(texture != null);
	//@TODO SDL port
	//set_shader_for_images(texture);
}

gfx_put_vertex :: inline (using vertex: *GfxVertex, p: Vector2, color: Vector4, u: float, v: float) {
    position.xy  = p;
    position.z   = 0;
    color_scale  = color;
    //normal       = .{z=1}; @CLEAN
    uv0.x        = u;
    uv0.y        = v;
    uv1          = .{};
}

gfx_flush :: () {
	gfxstate.vertex_count = 0;
}

gfx_draw_quad :: (p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, color := Vector4.{1,1,1,1},
    uv0 := Vector2.{0,0}, uv1 := Vector2.{1,0}, uv2 := Vector2.{1,1}, uv3 := Vector2.{0, 1}) 
{
	verts : s32 = 6;

	// flush if full
	if gfxstate.vertex_count >= gfxstate.vertices.count-(verts-1) {
		gfx_flush();
	}

    v := gfxstate.vertices.data + gfxstate.vertex_count;
    gfxstate.vertex_count += verts;

    gfx_put_vertex(*v[0], p0, color,  uv0.x, uv0.y);
    gfx_put_vertex(*v[1], p1, color,  uv1.x, uv1.y);
    gfx_put_vertex(*v[2], p2, color,  uv2.x, uv2.y);
    gfx_put_vertex(*v[3], p0, color,  uv0.x, uv0.y);
    gfx_put_vertex(*v[4], p2, color,  uv2.x, uv2.y);
    gfx_put_vertex(*v[5], p3, color,  uv3.x, uv3.y);
}

gfx_draw_tri :: () {
	//@TODO SDL port
}

gfx_draw_square :: (pos_window : Vector2, size : Vector2, color : Vector4) {
	gfx_set_shader();
    h := Vector2.{size.x * .5, 0};
    v := Vector2.{0, size.y * .5};
	p0 := pos_window - h - v;
    p1 := pos_window + h - v;
    p2 := pos_window + h + v;
    p3 := pos_window - h + v;
    gfx_draw_quad(p0, p1, p2, p3, color);
}

gfx_draw_box :: (box : Box, color : Vector4, thickness := 2.) {
	t := thickness;
	gfx_draw_square(.{box.x + box.w/2, box.y}, .{t, box.h}, color);
	gfx_draw_square(.{box.x - box.w/2, box.y}, .{t, box.h}, color);
	gfx_draw_square(.{box.x, box.y+box.h/2}, .{box.w, t}, color);
	gfx_draw_square(.{box.x, box.y-box.h/2}, .{box.w, t}, color);
}

//@TODO SDL port, remove
//draw_rect :: (r : Rect, color : Vector4) {
//	draw_square(.{r.x+r.w/2.,r.y+r.h/2.}, .{r.w, r.h}, color);
//}

gfx_draw_circle :: (center_window : Vector2, radius_outer : float, radius_inner : float = 0, color : Vector4, percent_begin := 0.) {
	gfx_set_shader();
	NUM_SEGMENTS :: 16;
	last_p0, last_p1: Vector2 = ---;

	for i: 0..NUM_SEGMENTS - 1 {
        t := i / cast(float)(NUM_SEGMENTS - 1);

        // start from 12 oclock
        radians := TAU * (t+.25);
        dir := Vector2.{cos(radians), sin(radians)};

        p0 := center_window + dir * radius_outer;
        p1 := center_window + dir * radius_inner;

        // omit percentage of the circle
        if (i != 0 && t > percent_begin) {
        	//@TODO SDL port
        	//immediate_triangle(to_vec3(last_p0), to_vec3(last_p1), to_vec3(p1), color, color, color);
        	//immediate_triangle(to_vec3(last_p0), to_vec3(p1), to_vec3(p0), color, color, color);
        	gfx_draw_tri();
        	gfx_draw_tri();
        }

        last_p0 = p0;
        last_p1 = p1;
    }
}

gfx_draw_collider :: (collider : *Collider, window_pos : Vector2, win_size : Vector2) {
	c := BLUE;
	if collider.type == {
		case .Dynamic; c = MAGENTA;
		case .Trigger; c = YELLOW;
		case .Inactive; c= WHITE;
	}
	if !collider.enabled c = RED;

	p := window_pos;
	if collider.shape== {
		case .Circle; {
			r := win_size.x;
			gfx_draw_circle(p, radius_outer=r, radius_inner=r-2, color=c);
		}
		case .Box; {
			box := Box.{p.x, p.y, win_size.x, win_size.y};
			gfx_draw_box(box, c);
		}
	}
}

gfx_draw_texture :: (texture : *Texture, window_pos : Vector2, scale := Vector2.{1,1}, outline := false, tint := WHITE) {
	width := texture.width * scale.x;
	height := texture.height * scale.y;

	if outline {
		gfx_draw_box(.{window_pos.x, window_pos.y, width, height}, RED);
	}

	h := Vector2.{width*.5, 0};
    v := Vector2.{0, height*.5};
	p0 := window_pos - h - v;
    p1 := window_pos + h - v;
    p2 := window_pos + h + v;
    p3 := window_pos - h + v;
	gfx_set_shader(texture);
	//@CLEAN gfx_set_shader(texture, shader);

    gfx_draw_quad(p0, p1, p2, p3, tint);
}

gfx_draw_sprite :: (sprite : *Sprite, window_pos : Vector2, scale := Vector2.{1,1}, use_window_scale := true) {
	if !sprite.initialized return;
	if !sprite.visible return;

	gfx_set_shader(sprite.texture);
	//@CLEAN gfx_set_shader(sprite.texture, sprite.shader_type);
    
    texW := sprite.texture.width;
    texH := sprite.texture.height;

    frame := sprite.frames[sprite.frame_current];
    subX : float = frame.coords.x;
    subY : float = frame.coords.y;
    subW : float = frame.coords.w;
    subH : float = frame.coords.h;

    uv0x := Vector2.{subX / texW, subY / texH};
    uv1x := Vector2.{(subX+subW) / texW, subY / texH };
    uv2x := Vector2.{(subX+subW) / texW, (subY+subH) / texH};
    uv3x := Vector2.{subX / texW, (subY+subH) / texH};

    ws := ifx use_window_scale then get_window_aspect_scale() else 1.;
    h := Vector2.{frame.coords.w * .5 * ws * scale.x * app.forced_window_scale_x, 0};
    v := Vector2.{0, frame.coords.h * .5 * ws * scale.y * app.forced_window_scale_y};

    if sprite.default_flip_x	h *= -1;
    if sprite.flip_x			h *= -1;
    if sprite.default_flip_y	v *= -1;
    if sprite.flip_y			v *= -1;

	p0 := window_pos - h - v + sprite.offset;
    p1 := window_pos + h - v + sprite.offset;
    p2 := window_pos + h + v + sprite.offset;
    p3 := window_pos - h + v + sprite.offset;

    color := sprite.tint * sprite.tint_mult;
    gfx_draw_quad(p0, p1, p2, p3, color, uv0=uv0x, uv1=uv1x, uv2=uv2x, uv3=uv3x);
}



// Colors
WHITE 		:: Vector4.{1,1,1,1};
GREY 		:: Vector4.{.5,.5,.5,1};
BLACK 		:: Vector4.{0,0,0,1};
RED 		:: Vector4.{1,0,0,1};
ORANGE 		:: Vector4.{1,.5,0,1};
GREEN 		:: Vector4.{0,1,0,1};
BLUE 		:: Vector4.{0,0,1,1};
MAGENTA 	:: Vector4.{1,0,1,1};
YELLOW 		:: Vector4.{1,1,0,1};
CYAN 		:: Vector4.{0,1,1,1};

