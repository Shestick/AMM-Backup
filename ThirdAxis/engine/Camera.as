package engine {

	import flash.geom.Point;

	/**
	 * Free pinhole camera: position + orientation (yaw, pitch).
	 * Axes: x right, y up, z forward (the default view direction). focal is in pixels: at view depth == focal,
	 * one world unit is one pixel.
	 *
	 * The orientation quaternion is q = qYaw(world Y) * qPitch(local X): yaw turns around the world vertical,
	 * pitch around the camera's own horizontal axis, no roll. Each time it changes, the camera's basis vectors
	 * (right, up, forward) are rebuilt; a world point goes to view space with three dot products:
	 *   view = (dot(p - pos, right), dot(p - pos, up), dot(p - pos, forward))
	 * which is the rotation by the conjugate quaternion (the inverse of the camera's rotation).
	 */
	public class Camera {

		private static const MAX_PITCH: Number = 89 * Math.PI / 180; // keeps the camera from flipping over the top
		private static const AXIS_X: Vec3 = new Vec3(1, 0, 0);
		private static const AXIS_Y: Vec3 = new Vec3(0, 1, 0);
		private static const AXIS_Z: Vec3 = new Vec3(0, 0, 1);

		public var position: Vec3;
		public var focal: Number;
		/** Near plane (view depth). Points closer are not projected; polygons and edges are clipped against it. */
		public var near: Number;

		/** Camera basis in world space (unit vectors), rebuilt from the orientation. */
		public var right: Vec3 = new Vec3(1, 0, 0);
		public var up: Vec3 = new Vec3(0, 1, 0);
		public var forward: Vec3 = new Vec3(0, 0, 1);

		private var _yaw: Number = 0;   // radians, positive = turn right (towards +x)
		private var _pitch: Number = 0; // radians, positive = look up
		private var orientation: Quaternion = new Quaternion();
		private var qYaw: Quaternion = new Quaternion();
		private var qPitch: Quaternion = new Quaternion();

		private var screenCenterX: Number;
		private var screenCenterY: Number;
		private var scratch: Vec3 = new Vec3();
		private var view: Vec3 = new Vec3();
		private var polyView: Vector.<Number> = new Vector.<Number>(); // polygon in view space, [x, y, z, ...]
		private var clipped: Vector.<Number> = new Vector.<Number>();  // polygon after near-plane clipping, view space
		private var tmpPoint: Point = new Point();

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

		public function get yaw(): Number { return _yaw; }
		public function get pitch(): Number { return _pitch; }

		/** Sets the orientation; pitch is clamped to +-89 degrees. */
		public function setRotation(yaw: Number, pitch: Number): void {
			_yaw = yaw % (2 * Math.PI);
			_pitch = Math.max(-MAX_PITCH, Math.min(MAX_PITCH, pitch));

			qYaw.setAxisAngle(AXIS_Y, _yaw);
			// Rotating +z around +x by a positive angle tilts it down, so looking up is a negative angle.
			qPitch.setAxisAngle(AXIS_X, -_pitch);
			orientation.w = qYaw.w; orientation.x = qYaw.x; orientation.y = qYaw.y; orientation.z = qYaw.z;
			orientation.multiply(qPitch); // yaw * pitch: pitch in the camera's local frame, yaw in the world frame

			orientation.rotateVec3(AXIS_X, right);
			orientation.rotateVec3(AXIS_Y, up);
			orientation.rotateVec3(AXIS_Z, forward);
		}

		public function rotate(dYaw: Number, dPitch: Number): void {
			setRotation(_yaw + dYaw, _pitch + dPitch);
		}

		public function move(dx: Number, dy: Number, dz: Number): void {
			position.x += dx;
			position.y += dy;
			position.z += dz;
		}

		/** View depth of a world point (distance along the view axis). */
		public function depthOfXYZ(x: Number, y: Number, z: Number): Number {
			return (x - position.x) * forward.x + (y - position.y) * forward.y + (z - position.z) * forward.z;
		}

		/** World point -> view space (x right, y up, z = depth). out may not be world. */
		public function toView(world: Vec3, out: Vec3): void {
			var dx: Number = world.x - position.x;
			var dy: Number = world.y - position.y;
			var dz: Number = world.z - position.z;
			out.x = dx * right.x + dy * right.y + dz * right.z;
			out.y = dx * up.x + dy * up.y + dz * up.z;
			out.z = dx * forward.x + dy * forward.y + dz * forward.z;
		}

		/** View-space point -> screen px (y down). The caller guarantees depth > 0. */
		public function viewToScreen(vx: Number, vy: Number, vz: Number, out: Point): void {
			var k: Number = focal / vz;
			out.x = vx * k + screenCenterX;
			out.y = -vy * k + screenCenterY;
		}

		/** Projects a world point into out (screen px). Returns false, leaving out untouched, if it is behind the near plane. */
		public function project(world: Vec3, out: Point): Boolean {
			toView(world, view);
			if (view.z <= near) return false;
			viewToScreen(view.x, view.y, view.z, out);
			return true;
		}

		/** project() for loose coordinates (through a reused vector, no allocation). */
		public function projectXYZ(x: Number, y: Number, z: Number, out: Point): Boolean {
			scratch.set(x, y, z);
			return project(scratch, out);
		}

		/**
		 * Projects the segment a-b, clipped against the near plane, into outA/outB (screen px).
		 * Returns false, leaving both untouched, if the whole segment is behind the near plane.
		 */
		public function projectSegment(ax: Number, ay: Number, az: Number, bx: Number, by: Number, bz: Number,
				outA: Point, outB: Point): Boolean {
			scratch.set(ax, ay, az);
			toView(scratch, view);
			var avx: Number = view.x, avy: Number = view.y, avz: Number = view.z;
			scratch.set(bx, by, bz);
			toView(scratch, view);
			var bvx: Number = view.x, bvy: Number = view.y, bvz: Number = view.z;
			if (avz <= near && bvz <= near) return false;

			var t: Number;
			if (avz < near) { // move the end behind the plane onto it
				t = (near - avz) / (bvz - avz);
				avx += t * (bvx - avx); avy += t * (bvy - avy); avz = near;
			} else if (bvz < near) {
				t = (near - bvz) / (avz - bvz);
				bvx += t * (avx - bvx); bvy += t * (avy - bvy); bvz = near;
			}
			viewToScreen(avx, avy, avz, outA);
			viewToScreen(bvx, bvy, bvz, outB);
			return true;
		}

		/**
		 * Clips a convex polygon against the near plane (Sutherland-Hodgman, one plane) and projects it.
		 * world: [x, y, z, ...] for `count` vertices, in order. out receives [sx, sy, ...]. Returns the number of
		 * projected vertices: 0 if the polygon is entirely behind the near plane, up to count + 1 otherwise.
		 */
		public function projectPolygon(world: Vector.<Number>, count: int, out: Vector.<Number>): int {
			// To view space first: clipping is against view depth.
			for (var v: int = 0; v < count; v++) {
				scratch.set(world[v * 3], world[v * 3 + 1], world[v * 3 + 2]);
				toView(scratch, view);
				polyView[v * 3] = view.x;
				polyView[v * 3 + 1] = view.y;
				polyView[v * 3 + 2] = view.z;
			}

			var n: int = 0;
			for (var i: int = 0; i < count; i++) {
				var a: int = i * 3;
				var b: int = ((i + 1) % count) * 3;
				var da: Number = polyView[a + 2] - near;
				var db: Number = polyView[b + 2] - near;

				if (da >= 0) {
					clipped[n * 3] = polyView[a];
					clipped[n * 3 + 1] = polyView[a + 1];
					clipped[n * 3 + 2] = polyView[a + 2];
					n++;
				}
				if ((da >= 0) != (db >= 0)) { // the edge crosses the plane: add the crossing point
					var t: Number = da / (da - db);
					clipped[n * 3] = polyView[a] + t * (polyView[b] - polyView[a]);
					clipped[n * 3 + 1] = polyView[a + 1] + t * (polyView[b + 1] - polyView[a + 1]);
					clipped[n * 3 + 2] = near;
					n++;
				}
			}

			for (var j: int = 0; j < n; j++) {
				viewToScreen(clipped[j * 3], clipped[j * 3 + 1], clipped[j * 3 + 2], tmpPoint);
				out[j * 2] = tmpPoint.x;
				out[j * 2 + 1] = tmpPoint.y;
			}
			return n;
		}
	}
}
