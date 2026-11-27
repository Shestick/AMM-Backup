package {

	import flash.display.Graphics;

	/**
	 * Floor: the track and the green strip that shows the real hit zone at the player's depth.
	 * Redrawn every frame (the camera can move); quads are clipped against the near plane.
	 */
	public class Floor {

		private static var quad: Vector.<Number> = new Vector.<Number>(12, true); // 4 corners, [x, y, z, ...]
		private static var screen: Vector.<Number> = new Vector.<Number>();      // clipped, projected corners

		public static function draw(g: Graphics, camera: Camera): void {
			var w: Number = GameConfig.FLOOR_HALF_WIDTH;
			var y: Number = GameConfig.FLOOR_Y;
			var zone: Number = GameConfig.INTERACT_HALF_DEPTH;

			g.clear();
			drawQuad(g, camera, -w, w, y, GameConfig.FLOOR_FAR_Z, GameConfig.FLOOR_NEAR_Z, GameConfig.FLOOR_COLOR);
			drawQuad(g, camera, -w, w, y, GameConfig.PLAYER_Z + zone, GameConfig.PLAYER_Z - zone, GameConfig.INTERACT_ZONE_COLOR);
		}

		/** Fills the floor rectangle [x1, x2] x [nearZ, farZ] at height y. */
		private static function drawQuad(g: Graphics, camera: Camera,
				x1: Number, x2: Number, y: Number, farZ: Number, nearZ: Number, color: uint): void {
			quad[0] = x1; quad[1] = y; quad[2] = farZ;
			quad[3] = x2; quad[4] = y; quad[5] = farZ;
			quad[6] = x2; quad[7] = y; quad[8] = nearZ;
			quad[9] = x1; quad[10] = y; quad[11] = nearZ;

			var n: int = camera.projectPolygon(quad, 4, screen);
			if (n < 3) return;

			g.beginFill(color, 1);
			g.moveTo(screen[0], screen[1]);
			for (var i: int = 1; i < n; i++) {
				g.lineTo(screen[i * 2], screen[i * 2 + 1]);
			}
			g.endFill();
		}
	}
}
