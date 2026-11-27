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

		/** Randomizes each RGB channel independently by +-amount (relative), clamped to 0..255. */
		public static function randomizeColor(color: uint, amount: Number = 1): uint {
			var result: uint = 0;

			for (var shift: int = 0; shift < 24; shift += 8) {
				var channel: Number = (color >> shift) & 0xFF;
				var value: int = Math.round(randomize(channel, amount));
				if (value < 0) value = 0;
				else if (value > 255) value = 255;
				result |= uint(value) << shift;
			}

			return result;
		}
	}
}
