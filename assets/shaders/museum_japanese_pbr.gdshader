shader_type spatial;
// Japanese PBR surface for the museum shell (Pro, 2026-11-28).
//
// World-anchored (wing-local) UVs, like museum_plaster.gdshader: the
// texture stays fixed to the wing when the world origin moves, so
// planks run continuously across wall pieces and floor slabs.
//   - horizontal face (floor / ceiling): UV = (x, z)
//   - vertical face (wall): UV = (along-wall, y), so plank textures
//     run VERTICALLY on the wainscot, like real cedar boards.
// Albedo + roughness maps only: no normal map, because the BoxMesh
// overlays (tatami mat, zen sand bed) have no reliable tangents and a
// missing-tangent normal map renders wrong in ways headless testing
// cannot see. The albedo carries the grain; the roughness map carries
// the sheen variation.
//
// Daylight pool (copied from museum_marble.gdshader): when
// `shadowless` is set (skylight rooms), the floor glows where the
// roof lantern's daylight lands. gallery_builder.gd sets the same
// `lantern` / `to_sun` uniforms the marble floor uses, so the pool
// lands in exactly the same place on the new wood floors.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec2 uv_scale = vec2(0.5);
uniform float roughness_amount = 0.85;
uniform float specular_amount = 0.25;
uniform bool shadowless = false;
// Center X/Z, half span, and height of the lantern above this room.
uniform vec4 lantern;
uniform vec3 to_sun;

varying vec3 surface_position;
varying vec3 face_normal;

void vertex() {
	surface_position = VERTEX;
	face_normal = NORMAL;
}

float lantern_light(vec2 floor_at) {
	vec2 ray = to_sun.xz / max(to_sun.y, 0.01);
	vec2 at_roof = floor_at + ray * lantern.w - lantern.xy;
	vec2 corner = abs(at_roof) - (lantern.z - 1.5);
	float rim = length(max(corner, vec2(0.0))) + min(max(corner.x, corner.y), 0.0) - 1.5;
	float arch = clamp(1.0 - pow(abs(at_roof.x) / (lantern.z + 0.14), 2.0), 0.0, 1.0);
	float at_ribs = at_roof.y + ray.y * (0.50 + 0.32 * lantern.z * arch);
	float rib_distance = abs(fract((at_ribs + lantern.z) / 0.75) - 0.5) * 0.75;
	return (1.0 - smoothstep(-0.06, 0.06, rim)) * smoothstep(0.025, 0.115, rib_distance);
}

void fragment() {
	vec2 uv = abs(face_normal.y) > 0.7
		? surface_position.xz
		: vec2(dot(surface_position.xz, abs(face_normal.zx)), surface_position.y);
	uv *= uv_scale;
	vec3 albedo = texture(albedo_tex, uv).rgb * tint;
	float rough = texture(roughness_tex, uv).g * roughness_amount;
	ALBEDO = albedo;
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	SPECULAR = specular_amount;
	if (shadowless && face_normal.y > 0.9) {
		EMISSION = ALBEDO * vec3(1.0, 0.82, 0.61) * lantern_light(surface_position.xz) * 0.55;
	}
}
