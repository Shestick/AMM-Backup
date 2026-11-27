package {

	/**
	 * Static configuration: projection, scene geometry and palette.
	 * All values are in the current (mixed) world units; see REFACTOR_LOG.md, step 3.
	 */
	public class GameConfig {

		// Projection
		public static const GAME_WIDTH: int = 550;
		public static const GAME_HEIGHT: int = 400;
		public static const SCREEN_DISTANCE: Number = 4;
		public static const FOCAL: Number = 2;

		// Scene geometry
		public static const LANE_COUNT: int = 4;
		public static const LANE_WIDTH: Number = 300;
		public static const FLOOR_HALF_WIDTH: Number = 600;
		public static const FLOOR_Y: Number = -400;
		public static const FLOOR_FAR_Z: Number = 100;
		public static const FLOOR_NEAR_Z: Number = -(SCREEN_DISTANCE - 1);

		public static const SPAWN_Y: Number = -LANE_WIDTH / 2;
		public static const SPAWN_Z: Number = 35;
		public static const FADE_IN_END_Z: Number = SPAWN_Z * 0.8; // projectiles fade in between SPAWN_Z and this
		public static const DESPAWN_Z: Number = 1;

		public static const PLAYER_Y: Number = -LANE_WIDTH * 2 / 3;
		public static const PLAYER_Z: Number = SCREEN_DISTANCE;
		public static const INTERACT_HALF_DEPTH: Number = 1; // collision window: PLAYER_Z +- this

		// Palette
		public static const PRIMARY_COLOR: uint = 0x333333;   // regular projectiles, player shadow
		public static const SECONDARY_COLOR: uint = 0x009900; // breakable projectiles
		public static const TERTIARY_COLOR: uint = 0xBB0000;  // wrong hit
		public static const FLOOR_COLOR: uint = 0xDDDDDD;
		public static const INTERACT_ZONE_COLOR: uint = 0x00DD00;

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
