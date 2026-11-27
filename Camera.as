package {

	import flash.geom.Point;

	/**
	 * Pinhole camera looking along +z (no rotation yet).
	 * focal is in pixels: at view depth == focal, one world unit is one pixel.
	 */
	public class Camera {

		public var position: Vec3;
		public var focal: Number;
		/** Points at view depth <= near are not projected (no clipping yet, the caller skips them). */
		public var near: Number;

		private var screenCenterX: Number;
		private var screenCenterY: Number;
		private var scratch: Vec3 = new Vec3();

		public function Camera(position: Vec3, focal: Number, near: Number, screenWidth: Number, screenHeight: Number) {
			this.position = position;
			this.focal = focal;
			this.near = near;
			screenCenterX = screenWidth / 2;
			screenCenterY = screenHeight / 2;
		}

		/** Focal length (px) that gives the horizontal field of view fovDeg on a screen screenWidth px wide. */
		public static function focalFromFov(fovDeg: Number, screenWidth: Number): Number {
			return (screenWidth / 2) / Math.tan(fovDeg * Math.PI / 360);
		}

		/** Projects a world point into out (screen px, y down). Returns false, leaving out untouched, if it is behind the near plane. */
		public function project(world: Vec3, out: Point): Boolean {
			var depth: Number = world.z - position.z;
			if (depth <= near) return false;

			var k: Number = focal / depth;
			out.x = (world.x - position.x) * k + screenCenterX;
			out.y = -(world.y - position.y) * k + screenCenterY;
			return true;
		}

		/** project() for loose coordinates (through a reused vector, no allocation). */
		public function projectXYZ(x: Number, y: Number, z: Number, out: Point): Boolean {
			scratch.set(x, y, z);
			return project(scratch, out);
		}

		/** Pixels per world unit at world depth z. */
		public function scaleAt(z: Number): Number {
			return focal / (z - position.z);
		}
	}
}
