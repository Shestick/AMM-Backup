package {

	public class Vec3 {

		public var x: Number;
		public var y: Number;
		public var z: Number;

		public function Vec3(x: Number = 0, y: Number = 0, z: Number = 0) {
			this.x = x;
			this.y = y;
			this.z = z;
		}

		/** Overwrites the components in place (reuse instead of allocating). */
		public function set(x: Number, y: Number, z: Number): void {
			this.x = x;
			this.y = y;
			this.z = z;
		}

		public function clone(): Vec3 {
			return new Vec3(x, y, z);
		}
	}
}
