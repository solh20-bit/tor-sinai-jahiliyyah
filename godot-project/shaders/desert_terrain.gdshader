shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

uniform sampler2D sand_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap, repeat_enable;

uniform vec3 wet_sand_tint : source_color = vec3(0.60, 0.48, 0.34);
uniform vec3 oasis_col : source_color = vec3(0.22, 0.46, 0.17);
uniform vec3 road_tint : source_color = vec3(0.95, 0.86, 0.68);
uniform float uv_scale = 0.085;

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
    vec2 tuv = world_pos.xz * uv_scale;
    vec2 ruv = vec2(world_pos.z * 0.075, world_pos.y * 0.095);
    float sx = shore_x(world_pos.z);
    float dist_well = length(world_pos.xz - vec2(14.0, 0.0));
    float slope = 1.0 - clamp(world_norm.y, 0.0, 1.0);

    // Real 1K PBR Sand texture & normal map!
    vec3 sand_tex = texture(sand_albedo, tuv).rgb * vec3(1.12, 1.00, 0.82);
    vec3 sand_n = texture(sand_normal, tuv).rgb;

    // Real 1K PBR Sandstone cliff texture & normal map!
    vec3 rock_tex = texture(rock_albedo, ruv).rgb * vec3(0.98, 0.56, 0.38);
    vec3 rock_n = texture(rock_normal, ruv).rgb;

    vec3 col = sand_tex;
    vec3 nmap = sand_n;

    // Wet shoreline sand
    float wet = smoothstep(sx + 5.5, sx - 1.5, world_pos.x);
    col = mix(col, sand_tex * wet_sand_tint * 1.15, wet);

    // Lush oasis meadow around central well
    float oasis = smoothstep(25.0, 7.0, dist_well);
    col = mix(col, oasis_col * (0.85 + sand_tex.r * 0.35), oasis * 0.82);

    // Caravan dusty highway
    float on_road = smoothstep(6.2, 2.2, abs(world_pos.z)) * smoothstep(-58.0, -48.0, world_pos.x) * smoothstep(126.0, 110.0, world_pos.x);
    col = mix(col, sand_tex * road_tint * 1.1, on_road * 0.55);

    // Blend Sinai red-ochre rock on slopes & peaks!
    float rock_mask = max(smoothstep(5.2, 12.5, world_pos.y), smoothstep(0.16, 0.38, slope));
    col = mix(col, rock_tex, rock_mask);
    nmap = mix(nmap, rock_n, rock_mask);

    ALBEDO = col;
    NORMAL_MAP = nmap;
    NORMAL_MAP_DEPTH = mix(1.05, 1.35, rock_mask);
    ROUGHNESS = mix(0.88, 0.42, wet);
    SPECULAR = mix(0.32, 0.68, wet);
}
