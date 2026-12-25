shader_type canvas_item;
// Darkness for the horror channel: one flashlight cone and a small glow per player.

uniform vec4 lights[4]; // xy = position in pixels, zw = facing
uniform int count = 0;

void fragment() {
	vec2 p = UV * vec2(1920.0, 1080.0);
	float lit = 0.0;
	for (int i = 0; i < count; i++) {
		vec2 d = p - lights[i].xy;
		float dist = length(d);
		float glow = 1.0 - smoothstep(60.0, 190.0, dist);
		float cone = smoothstep(0.80, 0.90, dot(d / max(dist, 1.0), lights[i].zw)) * (1.0 - smoothstep(350.0, 760.0, dist));
		lit = max(lit, max(glow, cone));
	}
	COLOR = vec4(0.01, 0.0, 0.03, 0.95 * (1.0 - lit));
}
