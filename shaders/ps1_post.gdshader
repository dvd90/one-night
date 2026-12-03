shader_type canvas_item;

// PS1 output stage (ARCHITECTURE.md §7): night colour grade, 15-bit colour
// with ordered dither, vignette, optional scanlines. Runs at the low base
// resolution, so one dither cell is one chunky pixel.

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform bool scanlines = false;
// 15-bit colour with ordered dither; off gives a clean image.
uniform bool retro = false;
// Levels per channel; 32 is the PS1's 5 bits.
uniform float color_levels : hint_range(4.0, 64.0) = 32.0;
uniform float dither_strength : hint_range(0.0, 2.0) = 1.0;
// Shadows lean cold, highlights lean sodium-warm.
uniform vec3 shadow_tint : source_color = vec3(0.94, 0.97, 1.08);
uniform vec3 highlight_tint : source_color = vec3(1.1, 1.0, 0.86);
uniform float contrast : hint_range(0.5, 2.0) = 1.15;
uniform float saturation : hint_range(0.0, 2.0) = 1.1;
uniform float vignette : hint_range(0.0, 1.0) = 0.35;

const float BAYER[16] = float[](
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0
);

void fragment() {
	vec3 color = texture(screen_texture, SCREEN_UV).rgb;
	float luma = dot(color, vec3(0.299, 0.587, 0.114));
	color *= mix(shadow_tint, highlight_tint, smoothstep(0.0, 0.7, luma));
	color = (color - 0.5) * contrast + 0.5;
	luma = dot(color, vec3(0.299, 0.587, 0.114));
	color = mix(vec3(luma), color, saturation);

	vec2 away = SCREEN_UV - 0.5;
	color *= 1.0 - vignette * dot(away, away) * 2.0;

	if (retro) {
		ivec2 cell = ivec2(FRAGCOORD.xy) % 4;
		float threshold = (BAYER[cell.y * 4 + cell.x] + 0.5) / 16.0 - 0.5;
		color = floor(color * color_levels + 0.5 + threshold * dither_strength) / color_levels;
	}

	if (scanlines && (int(FRAGCOORD.y) % 2 == 1)) {
		color *= 0.82;
	}
	COLOR = vec4(clamp(color, 0.0, 1.0), 1.0);
}
