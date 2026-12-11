package game {

	import engine.Camera;
	import engine.Vec3;

	import world.GridMap;

	/**
	 * The player's body on the ground: walks relative to where the camera looks (horizontally) and collides with the
	 * map as a vertical cylinder. The camera sits on top of it at EYE_HEIGHT.
	 */
	public class Player {

		public static const RADIUS: Number = 60;
		public static const EYE_HEIGHT: Number = 170;
		// World units / s. Must stay below RADIUS / longest step: 1170 * 0.05 s = 58.5 < 60, so a wall cannot be skipped.
		private static const WALK_SPEED: Number = 1170;

		/** Feet position (y = floor). */
		public var position: Vec3 = new Vec3();

		public function spawn(x: Number, z: Number): void {
			position.set(x, 0, z);
		}

		/**
		 * ahead / side: -1, 0 or 1 (back/forward, left/right). Moves along the camera's heading projected on the floor,
		 * at WALK_SPEED also diagonally, then slides out of the walls.
		 */
		public function update(dt: Number, ahead: Number, side: Number, camera: Camera, map: GridMap): void {
			var fx: Number = camera.forward.x, fz: Number = camera.forward.z;
			var flat: Number = Math.sqrt(fx * fx + fz * fz);
			if (flat > 1e-6) { fx /= flat; fz /= flat; }
			// camera.right has no vertical part (the camera never rolls).
			var mx: Number = fx * ahead + camera.right.x * side;
			var mz: Number = fz * ahead + camera.right.z * side;
			var len: Number = Math.sqrt(mx * mx + mz * mz);
			if (len > 1e-6) {
				var step: Number = WALK_SPEED * dt / 1000 / len;
				position.x += mx * step;
				position.z += mz * step;
			}
			map.collideCircle(position, RADIUS);
		}

		public function placeCamera(camera: Camera): void {
			camera.position.set(position.x, position.y + EYE_HEIGHT, position.z);
		}
	}
}
