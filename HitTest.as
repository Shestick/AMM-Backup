package {

	/** Overlap tests between simple shapes. More (sphere, capsule, AABB) come with the new game. */
	public class HitTest {

		/**
		 * True if point (bx, by, bz) is inside the axis-aligned ellipsoid centred on (ax, ay, az)
		 * with semi-axis `lateral` along x and y and `frontal` along z.
		 */
		public static function inEllipsoid(ax: Number, ay: Number, az: Number,
				bx: Number, by: Number, bz: Number, lateral: Number, frontal: Number): Boolean {
			var dz: Number = (bz - az) / frontal;
			if (dz > 1 || dz < -1) return false; // cheap reject: most projectiles are far along z
			var dx: Number = (bx - ax) / lateral;
			var dy: Number = (by - ay) / lateral;
			return dx * dx + dy * dy + dz * dz <= 1;
		}
	}
}
