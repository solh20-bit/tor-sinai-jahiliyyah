shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

uniform vec3 leaf_base : source_color = vec3(0.22, 0.49, 0.18);
uniform vec3 leaf_tip : source_color = vec3(0.46, 0.65, 0.22);
uniform vec3 sss_color : source_color = vec3(0.88, 0.78, 0.26);
uniform float wind_strength : hint_range(0.0, 1.0) = 0.28;

varying float v_u;

void vertex() {
    v_u = UV.x;
    float sway = sin(TIME * 1.9 + VERTEX.x * 0.8 + NODE_POSITION_WORLD.x * 0.2) * wind_strength;
    VERTEX.y += sway * UV.x * UV.x;
    VERTEX.z += cos(TIME * 1.4 + NODE_POSITION_WORLD.z * 0.2) * wind_strength * 0.45 * UV.x;
}

void fragment() {
    // Procedural alpha-cut serrated palm leaflets!
    float spine = smoothstep(0.07, 0.02, abs(UV.y - 0.5));
    float leaflet_wave = abs(fract(UV.x * 16.0) - 0.5) * 2.0;
    float span = sin(clamp(UV.x, 0.0, 1.0) * 3.14159) * 0.48;
    float in_leaf = step(abs(UV.y - 0.5), span * (0.35 + 0.65 * smoothstep(0.15, 0.75, leaflet_wave)));
    float alpha = max(spine, in_leaf * step(0.04, UV.x) * step(UV.x, 0.98));

    ALBEDO = mix(leaf_base, leaf_tip, v_u);
    BACKLIGHT = sss_color * (0.35 + 0.5 * v_u);
    ROUGHNESS = 0.62;
    ALPHA = alpha;
    ALPHA_SCISSOR_THRESHOLD = 0.45;
}
