// Große, weiche Farbflecken quer über alle Blöcke, auch für das, was an ihnen wächst: So wiederholt sich nichts sichtbar, und nichts hebt sich als Kästchen ab
uniform sampler2D patches : filter_linear_mipmap, repeat_enable;

// 0 = kühl und dunkel, 1 = warm und hell. at: Platz in der Welt
float patch_at(vec3 at) {
	return smoothstep(0.25, 0.75, texture(patches, at.xz * 0.009 + at.y * 0.013).r * 0.6 + texture(patches, at.zx * 0.041 - at.y * 0.03).r * 0.4);
}

// picture: Farbe des Bildes dort. Von den Flecken lebt die Wiese, Stein, Erde und Schnee vertragen nur die Hälfte
vec3 patch_tint(float patch, vec3 picture) {
	float green = smoothstep(0.0, 0.08, picture.g - max(picture.r, picture.b));
	return mix(mix(vec3(0.86, 0.93, 0.98), vec3(1.10, 1.05, 0.94), patch), mix(vec3(0.74, 0.88, 0.86), vec3(1.20, 1.08, 0.82), patch), green);
}
