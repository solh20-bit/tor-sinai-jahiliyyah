shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec3 deep_color : source_color = vec3(0.03, 0.24, 0.36);
uniform vec3 shallow_color : source_color = vec3(0.11, 0.62, 0.66);
uniform vec3 foam_color : source_color = vec3(0.95, 0.98, 1.0);
uniform vec3 sky_reflect_color : source_color = vec3(0.92, 0.62, 0.36);
uniform float wave_height : hint_range(0.0, 1.0) = 0.28;
uniform float wave_speed : hint_range(0.1, 3.0) = 1.35;

varying vec3 world_pos;

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(
        mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
        mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
        u.y
    );
}

float shore_x(float z) {
    return -66.0 + sin(z * 0.031) * 14.0 + cos(z * 0.072 + 1.1) * 6.0;
}

float wave_fn(vec2 xz, float t) {
    float n1 = noise(xz * 0.09 + vec2(t * 0.45, t * 0.25));
    float n2 = noise(xz * 0.17 - vec2(t * 0.32, t * 0.51));
    float s = sin(xz.x * 0.21 + t * 1.4) * 0.25 + cos(xz.y * 0.16 + t * 1.1) * 0.25;
    return (n1 + n2 - 1.0) * 0.5 + s * 0.5;
}

void vertex() {
    vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    float w = wave_fn(wp.xz, TIME * wave_speed) * wave_height;
    VERTEX.y += w;
    world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    float t = TIME * wave_speed;
    float e = 0.6;
    float h0 = wave_fn(world_pos.xz, t);
    float hx = wave_fn(world_pos.xz + vec2(e, 0.0), t);
    float hz = wave_fn(world_pos.xz + vec2(0.0, e), t);
    vec3 n_local = normalize(vec3((h0 - hx) * 1.8, 1.0, (h0 - hz) * 1.8));
    NORMAL = normalize((VIEW_MATRIX * vec4(n_local, 0.0)).xyz);

    float dist_shore = abs(world_pos.x - shore_x(world_pos.z));
    float shallow = clamp(1.0 - dist_shore / 44.0, 0.0, 1.0);
    vec3 water_col = mix(deep_color, shallow_color, shallow);

    float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.2);
    vec3 col = mix(water_col, sky_reflect_color, clamp(0.14 + fresnel * 0.72, 0.0, 0.86));

    float foam = smoothstep(5.5, 0.2, dist_shore) * (0.55 + 0.45 * sin(TIME * 2.6 + world_pos.z * 0.22));
    col = mix(col, foam_color, foam * 0.78);

    ALBEDO = col;
    ROUGHNESS = mix(0.08, 0.35, foam);
    METALLIC = 0.15;
    SPECULAR = 0.9;
    ALPHA = mix(0.90, 0.98, foam);
}
