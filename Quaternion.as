package {

	/** Unit quaternion for rotations: w + xi + yj + zk. */
	public class Quaternion {

		public var w: Number;
		public var x: Number;
		public var y: Number;
		public var z: Number;

		public function Quaternion(w: Number = 1, x: Number = 0, y: Number = 0, z: Number = 0) {
			this.w = w;
			this.x = x;
			this.y = y;
			this.z = z;
		}

		/** Rotation by angle (radians) around axis; axis need not be normalized. */
		public static function fromAxisAngle(axis: Vec3, angle: Number): Quaternion {
			var len: Number = Math.sqrt(axis.x * axis.x + axis.y * axis.y + axis.z * axis.z);
			if (len == 0) return new Quaternion();

			var halfAngle: Number = angle * 0.5;
			var s: Number = Math.sin(halfAngle) / len;

			return new Quaternion(Math.cos(halfAngle), axis.x * s, axis.y * s, axis.z * s);
		}

		/** this = this * q (q applied in this rotation's local frame), then renormalized. */
		public function multiply(q: Quaternion): void {
			var tw: Number = w * q.w - x * q.x - y * q.y - z * q.z;
			var tx: Number = w * q.x + x * q.w + y * q.z - z * q.y;
			var ty: Number = w * q.y - x * q.z + y * q.w + z * q.x;
			var tz: Number = w * q.z + x * q.y - y * q.x + z * q.w;

			w = tw;
			x = tx;
			y = ty;
			z = tz;
			normalize();
		}

		public function normalize(): void {
			var len: Number = Math.sqrt(w * w + x * x + y * y + z * z);
			if (len > 0) {
				w /= len;
				x /= len;
				y /= len;
				z /= len;
			}
		}

		/** out = q * v * q^-1. out may not be the same object as v. */
		public function rotateVec3(v: Vec3, out: Vec3): void {
			var ix: Number = w * v.x + y * v.z - z * v.y;
			var iy: Number = w * v.y + z * v.x - x * v.z;
			var iz: Number = w * v.z + x * v.y - y * v.x;
			var iw: Number = -x * v.x - y * v.y - z * v.z;

			out.x = ix * w - iw * x - iy * z + iz * y;
			out.y = iy * w - iw * y - iz * x + ix * z;
			out.z = iz * w - iw * z - ix * y + iy * x;
		}
	}
}
