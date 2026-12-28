// input.jai

SYSTEM_INPUT :: EngineSystem.{
	name = "input",
	proc_init 	= input_init,
	proc_deinit = input_deinit,
	proc_tick 	= input_tick,
	proc_render = input_render,
	flags = .RenderDisabled,
};

InputKeyCode :: enum u8 {
	NONE :: 0;

	Space;
	Excl;
	DoubleQuotes;
	NumberSign;
	Dollar;
	Percent;
	Ampersand;
	SingleQuote;
	OpenParen;
	CloseParen;
	Asterisk;
	Plus;
	Comma;
	Minus;
	Period;
	Slash;

	Up;
	Down;
	Left;
	Right;

	Zero;
	One;
	Two;
	Three;
	Four;
	Five;
	Six;
	Seven;
	Eight;
	Nine;

	F1;
	F2;
	F3;
	F4;
	F5;
	F6;
	F7;
	F8;
	F9;
	F10;
	F11;
	F12;

	A;
	B;
	C;
	D;
	E;
	F;
	G;
	H;
	I;
	J;
	K;
	L;
	M;
	N;
	O;
	P;
	Q;
	R;
	S;
	T;
	U;
	V;
	W;
	X;
	Y;
	Z;

	Colon;
	Semicolon;
	LessThan;
	Equals;
	GreaterThan;
	QuestionMark;
	AtSign;

	OpenBracket;
	Backslash;
	CloseBracket;
	Caret;
	Underscore;
	Accent;
	OpenBrace;
	VerticalBar;
	CloseBrace;
	Tilde;
	Delete;
}

InputKeyState :: struct {
	down 				: bool;
	pressed_this_frame 	: bool;
	released_this_frame : bool;

	padding : bool;
};

INPUT_KEY_COUNT :: #run enum_highest_value(InputKeyCode) + 1;
input_state : [INPUT_KEY_COUNT] InputKeyState;

input_sdl_to_keycode :: (sdlkey : SDL_Keycode) -> InputKeyCode {
	if sdlkey == {
		case SDLK_0; return .Zero;
    	case SDLK_1; return .One;
    	case SDLK_2; return .Two;
    	case SDLK_3; return .Three;
    	case SDLK_4; return .Four;
    	case SDLK_5; return .Five;
    	case SDLK_6; return .Six;
    	case SDLK_7; return .Seven;
    	case SDLK_8; return .Eight;
    	case SDLK_9; return .Nine;

    	case SDLK_a; return .A;
    	case SDLK_b; return .B;
    	case SDLK_c; return .C;
    	case SDLK_d; return .D;
    	case SDLK_e; return .E;
    	case SDLK_f; return .F;
    	case SDLK_g; return .G;
    	case SDLK_h; return .H;
    	case SDLK_i; return .I;
    	case SDLK_j; return .J;
    	case SDLK_k; return .K;
    	case SDLK_l; return .L;
    	case SDLK_m; return .M;
    	case SDLK_n; return .N;
    	case SDLK_o; return .O;
    	case SDLK_p; return .P;
    	case SDLK_q; return .Q;
    	case SDLK_r; return .R;
    	case SDLK_s; return .S;
    	case SDLK_t; return .T;
    	case SDLK_u; return .U;
    	case SDLK_v; return .V;
    	case SDLK_w; return .W;
    	case SDLK_x; return .X;
    	case SDLK_y; return .Y;
    	case SDLK_z; return .Z;

    	case SDLK_F1; return .F1;
    	case SDLK_F2; return .F2;
    	case SDLK_F3; return .F3;
    	case SDLK_F4; return .F4;
    	case SDLK_F5; return .F5;
    	case SDLK_F6; return .F6;
    	case SDLK_F7; return .F7;
    	case SDLK_F8; return .F8;
    	case SDLK_F9; return .F9;
    	case SDLK_F10; return .F10;
    	case SDLK_F11; return .F11;
    	case SDLK_F12; return .F12;

    	case SDLK_RIGHT; 	return .Right;
    	case SDLK_LEFT; 	return .Left;
    	case SDLK_DOWN; 	return .Down;
    	case SDLK_UP; 		return .Up;
	}

	return .NONE;
}

input_init :: () {}
input_deinit :: () {}
input_render :: (dt : float) { log("input rendeer"); }

input_tick :: (dt : float) {
	//@TODO SDL port
	x, y, success := 0, 0, false;
	//x, y, success := get_mouse_pointer_position();
	//if success {
	//	app.mouse_pos_window.x = cast(float)x;
	//	app.mouse_pos_window.y = cast(float)(app.height - y); // invery mouse y to start at bottom
	//}
}

input_frame_begin :: () {
	for * input_state {
		it.pressed_this_frame = false;
		it.released_this_frame = false;
	}
}

input_poll_sdl_event :: (event : *SDL_Event) {
	if event.type == {
		case SDL_KEYDOWN; {
			keycode := input_sdl_to_keycode(event.key.keysym.sym);
			input_state[keycode].down = true;
			input_state[keycode].pressed_this_frame = event.key.repeat == 0;
			input_state[keycode].released_this_frame = false;
		}
		case SDL_KEYUP; {
			keycode := input_sdl_to_keycode(event.key.keysym.sym);
			input_state[keycode].down = false;
			input_state[keycode].pressed_this_frame = false;
			input_state[keycode].released_this_frame = true;
		}
	}

	/* SDL event example {
		type = SDL_KEYUP; 
		timestamp = 3863; 
		windowID = 1; 
		state = 0; 
		repeat = 0; 
		padding2 = 0; 
		padding3 = 0; 
		keysym = {
			SDL_SCANCODE_UP, 
			SDLK_UP, 
			KMOD_NONE, 
			49480}; 
		}
	*/
}

input_is_down :: (keycode : InputKeyCode) -> bool { 
	return input_state[keycode].down; 
}

input_is_pressed :: (keycode : InputKeyCode, consume_input := false) -> bool { 
	result := input_state[keycode].pressed_this_frame;
	
	if consume_input {
		input_state[keycode].pressed_this_frame = false;
	}

	return result;
}

input_is_released :: (keycode : InputKeyCode, consume_input := false) -> bool { 
	result := input_state[keycode].released_this_frame;
	
	if consume_input {
		input_state[keycode].released_this_frame = false;
	}

	return result;
}

/* ASCII - https://www.ascii-code.com/
32 SP	 	Space
33 !	Exclamation mark
34 " Double quotes (or speech marks)
35 # Number sign
36 $ Dollar
37 % Per cent sign
38 & Ampersand
39 ' Single quote
40 ( Open parenthesis (or open bracket)
41 ) Close parenthesis (or close bracket)
42 * Asterisk
43 + Plus
44 , Comma
45 - Hyphen-minus
46 . Period, dot or full stop
47 / Slash or divide
48 0 Zero
49 1 One
50 2 Two
51 3 Three
52 4 Four
53 5 Five
54 6 Six
55 7 Seven
56 8 Eight
57 9 Nine
58 : Colon
59 ; Semicolon
60 < Less than (or open angled bracket)
61 = Equals
62 > Greater than (or close angled bracket)
63 ? Question mark
64 @ At sign
65 A Uppercase A
66 B Uppercase B
67 C Uppercase C
68 D Uppercase D
69 E Uppercase E
70 F Uppercase F
71 G Uppercase G
72 H Uppercase H
73 I Uppercase I
74 J Uppercase J
75 K Uppercase K
76 L Uppercase L
77 M Uppercase M
78 N Uppercase N
79 O Uppercase O
80 P Uppercase P
81 Q Uppercase Q
82 R Uppercase R
83 S Uppercase S
84 T Uppercase T
85 U Uppercase U
86 V Uppercase V
87 W Uppercase W
88 X Uppercase X
89 Y Uppercase Y
90 Z Uppercase Z
91 [ Opening bracket
92 \ Backslash
93 ] Closing bracket
94 ^ Caret - circumflex
95 _ Underscore
96 ` Grave accent
97 a Lowercase a
98 b Lowercase b
99 c Lowercase c
100 d Lowercase d
101 e Lowercase e
102 f Lowercase f
103 g Lowercase g
104 h Lowercase h
105 i Lowercase i
106 j Lowercase j
107 k Lowercase k
108 l Lowercase l
109 m Lowercase m
110 n Lowercase n
111 o Lowercase o
112 p Lowercase p
113 q Lowercase q
114 r Lowercase r
115 s Lowercase s
116 t Lowercase t
117 u Lowercase u
118 v Lowercase v
119 w Lowercase w
120 x Lowercase x
121 y Lowercase y
122 z Lowercase z
123 { Opening brace
124 | Vertical bar
125 } Closing brace
126 ~ Equivalency sign - tilde
127 DEL Delete
*/
