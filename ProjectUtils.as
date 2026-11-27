package {

	import flash.geom.Point;

	public class ProjectUtils {

		/**
		 * Projects a model-space vertex to screen space.
		 * Model x/y are scaled by scaleMod, model z is divided by widthMod (mixed units; unified in step 3),
		 * then the vertex is offset to its world position and perspective-divided.
		 */
		public static function toScreen(v: Vec3, offset: Vec3, scaleMod: Number, widthMod: Number): Point {
			var worldX: Number = v.x * scaleMod + offset.x;
			var worldY: Number = v.y * scaleMod + offset.y;
			var worldZ: Number = v.z / widthMod + offset.z;

			var perspective: Number = GameConfig.FOCAL / (worldZ + GameConfig.SCREEN_DISTANCE);

			return new Point(
				worldX * perspective + GameConfig.GAME_WIDTH / 2,
				-worldY * perspective + GameConfig.GAME_HEIGHT / 2
			);
		}

		/** number * (1 +- amount), uniformly distributed. */
		public static function randomize(number: Number, amount: Number): Number {
			return number * (1 + amount * (Math.random() - 0.5) * 2);
		}

		/** HSV -> 0xRRGGBB. hue in degrees (any value, wrapped), saturation and value in 0..1. */
		public static function hsvToRgb(hue: Number, saturation: Number, value: Number): uint {
			var h: Number = ((hue % 360) + 360) % 360 / 60; // sector 0..6
			var c: Number = value * saturation;              // chroma
			var x: Number = c * (1 - Math.abs(h % 2 - 1));
			var m: Number = value - c;

			var r: Number, g: Number, b: Number;
			if (h < 1)      { r = c; g = x; b = 0; }
			else if (h < 2) { r = x; g = c; b = 0; }
			else if (h < 3) { r = 0; g = c; b = x; }
			else if (h < 4) { r = 0; g = x; b = c; }
			else if (h < 5) { r = x; g = 0; b = c; }
			else            { r = c; g = 0; b = x; }

			return (uint(Math.round((r + m) * 255)) << 16)
				| (uint(Math.round((g + m) * 255)) << 8)
				| uint(Math.round((b + m) * 255));
		}
	}
}
