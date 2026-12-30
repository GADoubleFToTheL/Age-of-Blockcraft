// Das gewachsene Land von oben (LandPicture) samt dem, was jemand aufgegraben oder aufgeschüttet hat (SkyMap). Zuerst skylight.gdshaderinc einbinden.
global uniform sampler2D land_map; // je Blocksäule: rot = hier liegt ein See, grün = Höhe des obersten Blocks
global uniform vec2 land_map_corner; // Blocksäule des ersten Bildpunkts

// Liegt diese Säule mit allen Nachbarn im Bild? column zählt ab land_map_corner
bool on_land_map(ivec2 column) { return min(column.x, column.y) > 0 && max(column.x, column.y) < textureSize(land_map, 0).x - 1; }

// Oberseite des Bodens in dieser Säule
float ground_at(ivec2 column) {
	ivec2 at = column + ivec2(land_map_corner - sky_map_corner);
	if (min(at.x, at.y) >= 0 && max(at.x, at.y) < textureSize(sky_map, 0).x) {
		vec4 today = texelFetch(sky_map, at, 0);
		if (today.r > -999.0) { return max(today.r, today.a); }
	}
	float high = texelFetch(land_map, column, 0).g * 255.0;
	return high - (high > 200.0 ? 255.0 : -1.0);
}
