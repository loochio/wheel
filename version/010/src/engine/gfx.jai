// gfx.jai 
// 2 Dec 2026

#import "GL";
#import "stb_image";

SYSTEM_GFX :: EngineSystem.{
	name = "gfx",
	proc_init 	= gfx_init,
	proc_deinit = gfx_deinit,
	proc_tick 	= gfx_tick,
	proc_render = gfx_render,
};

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
	MAX_VERTICES :: 6 * 2048;
    vertices : [MAX_VERTICES] GfxVertex;
    vertex_count : s32 = 0;

    shader : Shader;
    white_texture : Texture;	// 1x1 white, used for solid colors so everything shares one shader
    bound_texture : GLuint;		// gl handle of the texture the pending batch uses
    vao : GLuint;
    vbo : GLuint;
    ready := false;				// gfx_init succeeded
    in_frame := false;			// between gfx_begin_frame and gfx_end_frame

    vsync := true;

    show_debug_info := false;
}
gfxstate : GfxState;

Shader :: struct {
	gl_handle : GLuint;
	loc_proj : GLint = -1;
	loc_texture : GLint = -1;
}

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

GFX_VERTEX_SRC :: #string END
#version 330 core
layout(location = 0) in vec3 a_pos;
layout(location = 1) in vec4 a_color;
layout(location = 2) in vec2 a_uv0;
uniform mat4 u_proj;
out vec4 v_color;
out vec2 v_uv;
void main() {
	v_color = a_color;
	v_uv = a_uv0;
	gl_Position = u_proj * vec4(a_pos, 1.0);
}
END

GFX_FRAGMENT_SRC :: #string END
#version 330 core
in vec4 v_color;
in vec2 v_uv;
uniform sampler2D diffuse_texture;
out vec4 frag_color;
void main() {
	frag_color = texture(diffuse_texture, v_uv) * v_color;
}
END

// Requires a current GL context with functions loaded (gl_load).
gfx_init :: () {
	log("++ gfx init");
	gfxstate = .{};

	if !gfx_shader_compile(*gfxstate.shader, GFX_VERTEX_SRC, GFX_FRAGMENT_SRC, "gfx_default") {
		log_error("gfx_init: default shader failed to build, 2D rendering is disabled.");
		return;
	}

	// vertex buffer, layout mirrors GfxVertex (uv1 is skipped over by the stride)
	glGenVertexArrays(1, *gfxstate.vao);
	glBindVertexArray(gfxstate.vao);
	glGenBuffers(1, *gfxstate.vbo);
	glBindBuffer(GL_ARRAY_BUFFER, gfxstate.vbo);
	glBufferData(GL_ARRAY_BUFFER, GfxState.MAX_VERTICES * size_of(GfxVertex), null, GL_DYNAMIC_DRAW);

	stride : GLsizei = size_of(GfxVertex);
	off_color : s64 = size_of(Vector3);
	off_uv0 : s64 = off_color + size_of(Vector4);
	glEnableVertexAttribArray(0);
	glVertexAttribPointer(0, 3, GL_FLOAT, GL_FALSE, stride, xx 0);
	glEnableVertexAttribArray(1);
	glVertexAttribPointer(1, 4, GL_FLOAT, GL_FALSE, stride, xx off_color);
	glEnableVertexAttribArray(2);
	glVertexAttribPointer(2, 2, GL_FLOAT, GL_FALSE, stride, xx off_uv0);

	white : [4] u8 = .[255, 255, 255, 255];
	gfx_texture_upload(*gfxstate.white_texture, white.data, 1, 1);

	gfx_set_vsync(gfxstate.vsync);

	gfxstate.ready = true;
}

gfx_deinit :: () {
	log("-- gfx deinit");
	if !gfxstate.ready return;
	gfx_texture_destroy(*gfxstate.white_texture);
	glDeleteBuffers(1, *gfxstate.vbo);
	glDeleteVertexArrays(1, *gfxstate.vao);
	glDeleteProgram(gfxstate.shader.gl_handle);
	gfxstate.ready = false;
}

gfx_tick :: (dt : float) {
	if input_is_pressed(.F2) gfxstate.show_debug_info = !gfxstate.show_debug_info;

	if gfxstate.show_debug_info {
		if ImGui.Begin("gfx") {
			ImGui.Text("fps: %", app.fps);
			ImGui.Text("vsync: %", gfxstate.vsync);

			if ImGui.Button("vsync toggle") {
				gfx_set_vsync(!gfxstate.vsync);
			}

			ImGui.End();
		}
	}
}

gfx_render :: (dt : float) {}

// Call once per frame before any gfx_draw_*. Coordinates are window pixels, origin top-left, y down.
gfx_begin_frame :: (width : s32, height : s32) {
	if !gfxstate.ready return;

	glViewport(0, 0, xx width, xx height);
	glDisable(GL_DEPTH_TEST);
	glDisable(GL_CULL_FACE);
	glEnable(GL_BLEND);
	glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);

	proj := orthographic_projection_matrix(0, cast(float)width, cast(float)height, 0, -1, 1);
	proj = transpose(proj);

	glUseProgram(gfxstate.shader.gl_handle);
	glUniformMatrix4fv(gfxstate.shader.loc_proj, 1, GL_FALSE, xx *proj);
	glUniform1i(gfxstate.shader.loc_texture, 0);
	glBindVertexArray(gfxstate.vao);
	glBindBuffer(GL_ARRAY_BUFFER, gfxstate.vbo);
	glActiveTexture(GL_TEXTURE0);

	gfxstate.vertex_count = 0;
	gfxstate.bound_texture = gfxstate.white_texture.gl_handle;
	glBindTexture(GL_TEXTURE_2D, gfxstate.bound_texture);
	gfxstate.in_frame = true;
}

// Call once per frame after all gfx_draw_*, submits whatever is still batched.
gfx_end_frame :: () {
	gfx_flush();
	gfxstate.in_frame = false;
}

gfx_shader_compile :: (shader : *Shader, vertex_src : string, fragment_src : string, name : string) -> bool {
	vs := glCreateShader(GL_VERTEX_SHADER);
	fs := glCreateShader(GL_FRAGMENT_SHADER);
	defer glDeleteShader(vs);
	defer glDeleteShader(fs);

	_glShaderSource(vs, vertex_src);
	_glShaderSource(fs, fragment_src);

	status : GLint;
	glCompileShader(vs);
	glGetShaderiv(vs, GL_COMPILE_STATUS, *status);
	if !status {
		log_error("Vertex shader '%' failed to compile.", name);
		DumpShaderInfoLog(vs, name);
		return false;
	}

	glCompileShader(fs);
	glGetShaderiv(fs, GL_COMPILE_STATUS, *status);
	if !status {
		log_error("Fragment shader '%' failed to compile.", name);
		DumpShaderInfoLog(fs, name);
		return false;
	}

	program := glCreateProgram();
	glAttachShader(program, vs);
	glAttachShader(program, fs);
	glLinkProgram(program);
	glGetProgramiv(program, GL_LINK_STATUS, *status);
	if !status {
		log_error("Shader program '%' failed to link.", name);
		DumpProgramInfoLog(program, name);
		glDeleteProgram(program);
		return false;
	}

	shader.gl_handle = program;
	shader.loc_proj = glGetUniformLocation(program, "u_proj");
	shader.loc_texture = glGetUniformLocation(program, "diffuse_texture");
	return true;
}

// Uploads tightly packed RGBA8 pixels. Replaces any texture previously held by 'tex'.
gfx_texture_upload :: (tex : *Texture, pixels : *u8, width : s32, height : s32, linear := false) {
	if tex.gl_handle != 0 gfx_texture_destroy(tex);

	previous : GLint;
	glGetIntegerv(GL_TEXTURE_BINDING_2D, *previous);

	glGenTextures(1, *tex.gl_handle);
	glBindTexture(GL_TEXTURE_2D, tex.gl_handle);
	filter : GLint = xx ifx linear then GL_LINEAR else GL_NEAREST;
	glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, filter);
	glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, filter);
	glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
	glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
	glPixelStorei(GL_UNPACK_ALIGNMENT, 1);
	glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA8, xx width, xx height, 0, GL_RGBA, GL_UNSIGNED_BYTE, pixels);

	glBindTexture(GL_TEXTURE_2D, cast(GLuint) previous);

	tex.width = width;
	tex.height = height;
}

gfx_texture_load_file :: (tex : *Texture, path : string, linear := false) -> bool {
	file_data, success := read_entire_file(path);
	if !success {
		log_error("Unable to read texture file: %", path);
		return false;
	}
	defer free(file_data);

	width, height, channels : s32;
	pixels := stbi_load_from_memory(file_data.data, xx file_data.count, *width, *height, *channels, 4);
	if !pixels {
		log_error("Unable to decode texture '%': %", path, to_string(stbi_failure_reason()));
		return false;
	}
	defer stbi_image_free(pixels);

	gfx_texture_upload(tex, pixels, width, height, linear);
	return true;
}

gfx_texture_destroy :: (tex : *Texture) {
	if tex.gl_handle == 0 return;

	// pending quads may still reference it
	if tex.gl_handle == gfxstate.bound_texture gfx_flush();

	glDeleteTextures(1, *tex.gl_handle);
	tex.gl_handle = 0;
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

// Solid colors: sample the 1x1 white texture.
gfx_set_shader :: () {
	gfx_bind_texture(*gfxstate.white_texture);
}

gfx_set_shader :: (texture : *Texture) {
	assert(texture != null);
	gfx_bind_texture(texture);
}

// A batch only holds one texture, so switching flushes what is pending.
// Textures that failed to load fall back to white.
gfx_bind_texture :: (texture : *Texture) {
	if !gfxstate.in_frame return;

	handle := texture.gl_handle;
	if handle == 0 handle = gfxstate.white_texture.gl_handle;
	if handle == gfxstate.bound_texture return;

	gfx_flush();
	glBindTexture(GL_TEXTURE_2D, handle);
	gfxstate.bound_texture = handle;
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
	if gfxstate.vertex_count == 0 return;

	if gfxstate.in_frame {
		glBufferSubData(GL_ARRAY_BUFFER, 0, gfxstate.vertex_count * size_of(GfxVertex), gfxstate.vertices.data);
		glDrawArrays(GL_TRIANGLES, 0, xx gfxstate.vertex_count);
	}
	gfxstate.vertex_count = 0;
}

gfx_set_vsync :: (enable : bool) {
	gfxstate.vsync = enable;
    value : s32 = ifx enable then cast(s32)1 else cast(s32)0;
    SDL_GL_SetSwapInterval(value);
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

