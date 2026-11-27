package {

	import flash.geom.Point;


	public class ProjectUtils {
		public static function toScreen(v: Vec3, offset: Vec3, scaleMod: Number, widthMod: Number, cfg: GameSettings): Point {
			// applying local scale
			var localX: Number = v.x * scaleMod;
			var localY: Number = v.y * scaleMod;
			var localZ: Number = v.z / widthMod;
			/*trace("!!!", localX, localY, localZ);*/

			// adding the global offset
			var worldX: Number = localX + offset.x;
			var worldY: Number = localY + offset.y;
			var worldZ: Number = localZ + offset.z;
			/*trace("!", worldX, worldY, worldZ);*/

			// creating a projection using focal modifier and screen distance as a base
			var perspective: Number = cfg.focalModifier / (worldZ + cfg.screenDistance);
			/*trace(perspective);*/

			return new Point(
				(worldX * perspective) + cfg.gameWidth / 2, -(worldY * perspective) + cfg.gameHeight / 2
			);
		}

		public static function frameLerp(value1: Number, value2: Number, speedModifier: Number) {

		}

		public static function randomize(number: Number, amount: Number): Number { //amount is 0..1, variance is +-(amount*100)%
			return number * (1 + amount * (Math.random() - 0.5) * 2);
		}

		public static function UINTrandomize(number: uint, amount: Number = 1): uint {
			var result: uint = 0;

			for (var i: int = 0; i < 3; i++) {
				var shift: int = i * 8;
				var byteValue: Number = (number >> shift) & 0xFF;

				var randomized: Number = byteValue * (1 + amount * (Math.random() - 0.5) * 2);

				var clampedByte: int = Math.round(randomized);
				if (clampedByte < 0) clampedByte = 0;
				else if (clampedByte > 255) clampedByte = 255;

				result |= uint(clampedByte) << shift;
			}

			return result;
		}
	}
}