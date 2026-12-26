shader_type canvas_item;
// 쌍안경 시야 테두리 (디자인 원본 1104 쌍안경·도장, 배치값 '쌍안경.테두리').
// 두 원의 합이 시야다: 반지름 r = 0.44H, 가운데 (W/2 ∓ 0.56r, H/2). 들고 내릴 때는 화면 가운데를 기준으로 scale배.
// UI 칸(cell 화소)마다 칸 가운데가 시야 안인지 본다. 시야 밖은 dark, 테두리에서 안쪽으로
// 0~2칸 알파 205, 2~5칸 120, 5~9칸 45 (폰 4px 칸에서 0~8·8~20·20~36px), 디더링 없는 납작한 네 단.

uniform vec2 view_size = vec2(1080.0, 2400.0);
uniform float radius = 1056.0;
uniform float gap = 591.36;
uniform float scale = 1.0;
uniform float cell = 4.0;
uniform float amount = 1.0;
// 그림이 있는 데 (화면 화소: 왼쪽, 위, 오른쪽, 아래). 그 밖은 늘 dark 이고, 경계에서 안쪽으로 원과 같은 네 단이다.
uniform vec4 world = vec4(-1e6, -1e6, 1e6, 1e6);
uniform vec4 dark = vec4(0.11372549, 0.10196078, 0.08627451, 1.0);

float shade(highp float e, highp float k) {   // e: 경계에서 안쪽으로 몇 화소 (밖이면 음수)
	return e < 0.0 ? 1.0 : e < 8.0 * k ? 205.0 / 255.0 : e < 20.0 * k ? 120.0 / 255.0 : e < 36.0 * k ? 45.0 / 255.0 : 0.0;
}

void fragment() {
	highp vec2 p = UV * view_size;
	highp vec2 c = (floor(p / cell) + 0.5) * cell;
	highp vec2 mid = view_size * 0.5;
	highp float r = radius * scale;
	highp float g = gap * scale;
	highp float d = min(length(c - (mid - vec2(g, 0.0))), length(c - (mid + vec2(g, 0.0)))) - r;
	highp float e = -d;
	highp float k = cell / 4.0;
	float a = 0.0;
	if (d > 0.0) {
		a = 1.0;
	} else if (e < 8.0 * k) {
		a = 205.0 / 255.0;
	} else if (e < 20.0 * k) {
		a = 120.0 / 255.0;
	} else if (e < 36.0 * k) {
		a = 45.0 / 255.0;
	}
	highp float w = min(min(p.x - world.x, world.z - p.x), min(p.y - world.y, world.w - p.y));   // UI 칸이 아니라 화소로 잰다: 장면과 함께 움직인다
	COLOR = vec4(dark.rgb, w < 0.0 ? 1.0 : max(a, shade(w, k)) * amount);
}
