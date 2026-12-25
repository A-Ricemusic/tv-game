shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float noise_amount = 0.0;
uniform float hurt = 0.0;

float rand(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	c *= 1.0 + dot(c.yx, c.yx) * 0.012;
	vec2 uv = c * 0.5 + 0.5;
	uv.x += (rand(vec2(floor(uv.y * 90.0), floor(TIME * 40.0))) - 0.5) * 0.09 * noise_amount;
	float split = 0.0008 + 0.006 * (noise_amount + hurt);
	vec3 col = vec3(texture(screen, uv + vec2(split, 0.0)).r, texture(screen, uv).g, texture(screen, uv - vec2(split, 0.0)).b);
	float grain = rand(floor(uv * vec2(480.0, 270.0)) + fract(TIME) * 91.0);
	col = mix(col, vec3(grain), clamp(noise_amount * 0.85, 0.0, 1.0));
	col *= 1.08 + 0.05 * sin(uv.y * 1080.0 * 1.5708);
	col += vec3(0.35, 0.0, 0.03) * hurt * length(c);
	col *= 1.0 - 0.2 * dot(c, c) * 0.5;
	vec2 edge = smoothstep(vec2(0.0), vec2(0.004), uv) * smoothstep(vec2(0.0), vec2(0.004), 1.0 - uv);
	COLOR = vec4(col * edge.x * edge.y, 1.0);
}
