package {

	import flash.display.MovieClip;


	public class Vec3 {

		public var x: Number;
		public var y: Number;
		public var z: Number;

		public function Vec3(x: Number, y: Number, z: Number) {
			this.x = x;
			this.y = y;
			this.z = z;
		}

		public function set(x: Number, y: Number, z: Number): void { // to reuse and not create ton of new objects
			this.x = x;
			this.y = y;
			this.z = z;
		}

		public function clone(): Vec3 {
			return new Vec3(this.x, this.y, this.z);
		}
	}

}