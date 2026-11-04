shader_type canvas_item;
render_mode unshaded;
// 쌍안경 시야 테두리: 두 원(c1, c2, radius) 밖을 어둡게 칠한다. 원 가장자리는 edge 화소만큼 부드럽고,
// 안쪽 가장자리는 rim(반지름 비)만큼 살짝 어두워진다. amount = 0이면 보이지 않는다(쌍안경을 내리거나 가방을 열 때).
// 화면 전체를 덮는 사각형에 쓰고, 화면 화소 = UV × view_size.

uniform vec2 view_size = vec2(1080.0, 2400.0);
uniform vec2 c1 = vec2(0.0);
uniform vec2 c2 = vec2(0.0);
uniform float radius = 500.0;
uniform float edge = 6.0;
uniform float rim = 0.06;
uniform float amount = 1.0;
uniform vec4 dark : source_color = vec4(0.11, 0.10, 0.08, 1.0);

void fragment() {
	vec2 p = UV * view_size;
	float d = min(length(p - c1), length(p - c2));   // 가까운 원 가운데까지 (두 원을 합친 모양)
	float outside = smoothstep(radius - edge, radius + edge, d);
	float inner = smoothstep(radius * (1.0 - rim), radius, d) * 0.28;
	COLOR = vec4(dark.rgb, max(outside, inner) * amount);
}
