package {

	import flash.display.Graphics;
	import flash.geom.Point;

	/** Static floor: the track and the green strip that shows the real hit zone at the player's depth. */
	public class Floor {

		private static var tmpPoint: Point = new Point();

		public static function draw(g: Graphics, camera: Camera): void {
			var w: Number = GameConfig.FLOOR_HALF_WIDTH;
			var y: Number = GameConfig.FLOOR_Y;
			var zone: Number = GameConfig.INTERACT_HALF_DEPTH;

			drawQuad(g, camera, -w, w, y, GameConfig.FLOOR_FAR_Z, GameConfig.FLOOR_NEAR_Z, GameConfig.FLOOR_COLOR);
			drawQuad(g, camera, -w, w, y, GameConfig.PLAYER_Z + zone, GameConfig.PLAYER_Z - zone, GameConfig.INTERACT_ZONE_COLOR);
		}

		/** Fills the floor rectangle [x1, x2] x [nearZ, farZ] at height y. All corners must be in front of the camera. */
		private static function drawQuad(g: Graphics, camera: Camera,
				x1: Number, x2: Number, y: Number, farZ: Number, nearZ: Number, color: uint): void {
			g.beginFill(color, 1);
			camera.projectXYZ(x1, y, farZ, tmpPoint);  g.moveTo(tmpPoint.x, tmpPoint.y);
			camera.projectXYZ(x2, y, farZ, tmpPoint);  g.lineTo(tmpPoint.x, tmpPoint.y);
			camera.projectXYZ(x2, y, nearZ, tmpPoint); g.lineTo(tmpPoint.x, tmpPoint.y);
			camera.projectXYZ(x1, y, nearZ, tmpPoint); g.lineTo(tmpPoint.x, tmpPoint.y);
			g.endFill();
		}
	}
}
