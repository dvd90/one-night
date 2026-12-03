shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

// Dresses the shared mannequin mesh without textures: each vertex takes its
// colour from the bone that moves it most (legs = trousers, spine = vest...).
// Bone numbers are the order in assets/characters/mannequin.glb.

uniform vec3 vest_color : source_color = vec3(0.45, 0.12, 0.1);
uniform vec3 sleeve_color : source_color = vec3(0.78, 0.56, 0.42);
uniform vec3 skin_color : source_color = vec3(0.78, 0.56, 0.42);
uniform vec3 pants_color : source_color = vec3(0.2, 0.27, 0.45);
uniform vec3 shoe_color : source_color = vec3(0.08, 0.08, 0.1);
// Hit and telegraph flash, mixed over everything.
uniform vec3 flash_color : source_color = vec3(1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;

varying flat vec3 tint;

void vertex() {
	uint bone = BONE_INDICES.x;
	float weight = BONE_WEIGHTS.x;
	if (BONE_WEIGHTS.y > weight) { bone = BONE_INDICES.y; weight = BONE_WEIGHTS.y; }
	if (BONE_WEIGHTS.z > weight) { bone = BONE_INDICES.z; weight = BONE_WEIGHTS.z; }
	if (BONE_WEIGHTS.w > weight) { bone = BONE_INDICES.w; }

	tint = skin_color; // head, neck, hands
	if (bone <= 1u || bone == 45u || bone == 46u || bone == 49u || bone == 50u) {
		tint = pants_color;
	} else if (bone >= 47u) {
		tint = shoe_color;
	} else if (bone <= 4u || bone == 7u || bone == 26u) {
		tint = vest_color;
	} else if (bone == 8u || bone == 9u || bone == 27u || bone == 28u) {
		tint = sleeve_color;
	}
}

void fragment() {
	ALBEDO = mix(tint, flash_color, flash_amount);
	ROUGHNESS = 1.0;
}
