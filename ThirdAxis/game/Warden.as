package game {

	import engine.Camera;
	import engine.Vec3;

	import flash.display.Bitmap;
	import flash.geom.ColorTransform;
	import flash.geom.Point;

	import world.GridRenderer;

	/**
	 * The Warden: a camera-facing sprite (billboard) standing on the floor. States: idle, charge (just before a volley),
	 * hit. Drawn as a Bitmap scaled by focal / depth, and faded into the fog with a ColorTransform that does exactly
	 * what GridRenderer.fog does to colours: c' = c(1 - t) + fog * t.
	 */
	public class Warden {

		public static const IDLE: String = "warden_idle";
		public static const CHARGE: String = "warden_charge";
		public static const HIT: String = "warden_hit";

		private static const SIZE: Number = 1000; // world units, side of the square image

		public var position: Vec3 = new Vec3(); // feet
		public var bitmap: Bitmap = new Bitmap();

		private var state: String;
		private var centre: Point = new Point();
		private var fogTransform: ColorTransform = new ColorTransform();

		public function Warden() {
			setState(IDLE);
		}

		public function setState(name: String): void {
			if (state == name && bitmap.bitmapData) return; // also retries once the images have loaded
			state = name;
			bitmap.bitmapData = SpriteBank.get(name);
			bitmap.smoothing = true;
		}

		public function draw(camera: Camera): void {
			var half: Number = SIZE / 2;
			var depth: Number = camera.depthOfXYZ(position.x, position.y + half, position.z);
			if (depth < camera.near + half || !bitmap.bitmapData ||
					!camera.projectXYZ(position.x, position.y + half, position.z, centre)) {
				bitmap.visible = false;
				return;
			}
			bitmap.visible = true;
			var side: Number = SIZE * camera.focal / depth; // px
			bitmap.width = bitmap.height = side;
			bitmap.x = centre.x - side / 2;
			bitmap.y = centre.y - side / 2;

			var t: Number = Math.max(0, Math.min(1, depth / GridRenderer.FOG_DISTANCE));
			var fog: uint = GridRenderer.FOG_COLOR;
			fogTransform.redMultiplier = fogTransform.greenMultiplier = fogTransform.blueMultiplier = 1 - t;
			fogTransform.redOffset = ((fog >> 16) & 0xFF) * t;
			fogTransform.greenOffset = ((fog >> 8) & 0xFF) * t;
			fogTransform.blueOffset = (fog & 0xFF) * t;
			bitmap.transform.colorTransform = fogTransform;
		}
	}
}
