shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

uniform vec3 sand_col : source_color = vec3(0.86, 0.69, 0.42);
uniform vec3 wet_sand_col : source_color = vec3(0.68, 0.56, 0.38);
uniform vec3 oasis_col : source_color = vec3(0.24, 0.48, 0.20);
uniform vec3 rock_col : source_color = vec3(0.56, 0.26, 0.17);
uniform vec3 road_col : source_color = vec3(0.92, 0.82, 0.61);

varying vec3 world_pos;
varying vec3 world_norm;

float shore_x(float z) {
    return -66.0 + sin(z * 0.031) * 14.0 + cos(z * 0.072 + 1.1) * 6.0;
}

void vertex() {
    world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
    float sx = shore_x(world_pos.z);
    float dist_well = length(world_pos.xz - vec2(14.0, 0.0));
    float slope = 1.0 - clamp(world_norm.y, 0.0, 1.0);

    // Wind-carved sand ripple bands
    float ripple = sin(world_pos.x * 1.15 + sin(world_pos.z * 0.45) * 1.8) * 0.5 + 0.5;
    vec3 col = sand_col * (0.91 + ripple * 0.12);

    // Wet shoreline sand
    float wet = smoothstep(sx + 5.0, sx - 1.5, world_pos.x);
    col = mix(col, wet_sand_col, wet);

    // Lush oasis meadow around the central well
    float oasis = smoothstep(25.0, 8.0, dist_well);
    col = mix(col, oasis_col, oasis * 0.85);

    // Dusty caravan road running East-West
    float on_road = smoothstep(6.0, 2.2, abs(world_pos.z)) * smoothstep(-58.0, -48.0, world_pos.x) * smoothstep(126.0, 110.0, world_pos.x);
    col = mix(col, road_col, on_road * 0.62);

    // Sinai red-ochre stratified granite on slopes & high elevation
    float strata = 0.86 + 0.24 * sin(world_pos.y * 1.45 + sin(world_pos.z * 0.15) * 2.0);
    float rock_mask = max(smoothstep(5.5, 13.0, world_pos.y), smoothstep(0.18, 0.42, slope));
    col = mix(col, rock_col * strata, rock_mask);

    ALBEDO = col;
    ROUGHNESS = mix(0.88, 0.48, wet);
    SPECULAR = mix(0.25, 0.65, wet);
}
