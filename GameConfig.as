package {

	/**
	 * Static configuration: camera, scene geometry and palette.
	 * One world unit on all three axes (step 3). Old z values were multiplied by 120 (see REFACTOR_LOG.md),
	 * which keeps the picture identical: x * 240 / (120z + 480) == x * 2 / (z + 4).
	 */
	public class GameConfig {

		// Screen and camera
		public static const GAME_WIDTH: int = 550;
		public static const GAME_HEIGHT: int = 400;
		public static const CAMERA_Z: Number = -480;
		public static const CAMERA_FOCAL: Number = 240; // px; horizontal FOV ~98 deg, see Camera.focalFromFov
		public static const CAMERA_NEAR: Number = 10;

		// Scene geometry
		public static const LANE_COUNT: int = 4;
		public static const LANE_WIDTH: Number = 300;
		public static const FLOOR_HALF_WIDTH: Number = 600;
		public static const FLOOR_Y: Number = -400;
		public static const FLOOR_FAR_Z: Number = 12000;
		public static const FLOOR_NEAR_Z: Number = -360;

		public static const SPAWN_Y: Number = -LANE_WIDTH * 2 / 3; // = PLAYER_Y: projectiles fly at the player's height (was -150)
		public static const SPAWN_Z: Number = 4200;
		public static const FADE_IN_END_Z: Number = SPAWN_Z * 0.8; // projectiles fade in between SPAWN_Z and this
		public static const DESPAWN_Z: Number = 120;

		public static const PLAYER_Y: Number = -LANE_WIDTH * 2 / 3;
		public static const PLAYER_Z: Number = 480;
		public static const PLAYER_WIDTH: Number = 200;

		// Collision. Lateral (x, y) reach comes from sphere radii: centred on the hero sprite and on each projectile.
		// Along z the reach is set separately and shorter, so the hit zone is an ellipsoid: a pure sphere triggered
		// too early in front (a sphere's reach is the same number in every direction). Game-feel choice for this game;
		// the new game uses true shapes (capsule player, sphere projectiles, AABB walls).
		public static const PLAYER_RADIUS: Number = PLAYER_WIDTH / 2;
		public static const PROJECTILE_RADIUS: Number = 120; // 2 model units: distance to the truncated octahedron's square faces
		/** Required overlap of the spheres sideways (world units). 0 = touching. */
		public static const HIT_DEPTH: Number = 0;
		/** Hit if (dx/LATERAL)^2 + (dy/LATERAL)^2 + (dz/FRONTAL)^2 <= 1, d = projectile centre - player centre. */
		public static const HIT_REACH_LATERAL: Number = PLAYER_RADIUS + PROJECTILE_RADIUS - HIT_DEPTH;
		public static const HIT_REACH_FRONTAL: Number = 130; // the old hit window was +-120
		/**
		 * Half-depth of the green floor strip = how far in front of / behind the player a projectile in the same lane
		 * is hit. Centres are at the same height, so this is just the frontal reach (the wave changes it by < 1).
		 */
		public static const INTERACT_HALF_DEPTH: Number = HIT_REACH_FRONTAL;

		// Palette
		public static const PRIMARY_COLOR: uint = 0x333333;   // player shadow
		public static const SECONDARY_COLOR: uint = 0x009900; // breakable projectiles
		public static const TERTIARY_COLOR: uint = 0xBB0000;  // wrong hit
		public static const FLOOR_COLOR: uint = 0xDDDDDD;
		public static const INTERACT_ZONE_COLOR: uint = 0x00DD00;

		// Regular projectiles: one colour per wave, see WavePalette.
		// The hue arc skips green (breakable) and red (wrong hit); S and V are fixed for contrast on the light floor.
		public static const WAVE_HUE_MIN: Number = 185; // degrees, cyan (lower drifts towards teal, too close to green)
		public static const WAVE_HUE_MAX: Number = 330; // degrees, magenta
		public static const WAVE_SATURATION: Number = 0.85;
		public static const WAVE_VALUE_MIN: Number = 0.5;
		public static const WAVE_VALUE_MAX: Number = 0.68;
		public static const WAVE_GRAY_CHANCE: Number = 0.2;      // dark gray waves, never two in a row
		public static const WAVE_GRAY_VALUE_MIN: Number = 0;     // black
		public static const WAVE_GRAY_VALUE_MAX: Number = 0.1;   // near-black (lighter grays looked washed out)

		/** World x of a lane centre, lanes 0..LANE_COUNT-1 centred on x = 0. */
		public static function laneX(lane: int): Number {
			return (lane - (LANE_COUNT - 1) / 2) * LANE_WIDTH;
		}

		/** Nearest lane index for a world x (inverse of laneX, unclamped). */
		public static function laneAt(x: Number): int {
			return Math.round(x / LANE_WIDTH + (LANE_COUNT - 1) / 2);
		}
	}
}
