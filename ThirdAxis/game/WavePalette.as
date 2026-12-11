package game {

	/**
	 * Colours for consecutive projectile waves (from OctaHero).
	 * - With GRAY_CHANCE the wave is near-black (never twice in a row).
	 * - Otherwise the hue is uniformly random on the arc [HUE_MIN, HUE_MAX] (cyan..magenta: skips green, which is
	 *   harmless, and red, which marks a hurting hit), at least MIN_HUE_DISTANCE of the arc away from the previous one.
	 */
	public class WavePalette {

		private static const HUE_MIN: Number = 185;   // degrees
		private static const HUE_MAX: Number = 330;
		private static const SATURATION: Number = 0.85;
		private static const VALUE_MIN: Number = 0.5;
		private static const VALUE_MAX: Number = 0.68;
		private static const GRAY_CHANCE: Number = 0.2;
		private static const GRAY_VALUE_MAX: Number = 0.1;
		private static const MIN_HUE_DISTANCE: Number = 0.25;

		private var lastHue: Number = NaN;  // 0..1 along the arc
		private var lastWasGray: Boolean = false;

		public function reset(): void {
			lastHue = NaN;
			lastWasGray = false;
		}

		public function next(): uint {
			if (!lastWasGray && Math.random() < GRAY_CHANCE) {
				lastWasGray = true;
				return hsvToRgb(0, 0, Math.random() * GRAY_VALUE_MAX);
			}
			lastWasGray = false;
			// Circular exclusion keeps the long-run distribution uniform; neighbours still differ by >= the distance.
			lastHue = isNaN(lastHue) ? Math.random()
				: (lastHue + MIN_HUE_DISTANCE + Math.random() * (1 - 2 * MIN_HUE_DISTANCE)) % 1;
			var hue: Number = HUE_MIN + lastHue * (HUE_MAX - HUE_MIN);
			return hsvToRgb(hue, SATURATION, VALUE_MIN + Math.random() * (VALUE_MAX - VALUE_MIN));
		}

		/** HSV -> 0xRRGGBB. hue in degrees, saturation and value in 0..1. */
		public static function hsvToRgb(hue: Number, saturation: Number, value: Number): uint {
			var h: Number = ((hue % 360) + 360) % 360 / 60;
			var c: Number = value * saturation;
			var x: Number = c * (1 - Math.abs(h % 2 - 1));
			var m: Number = value - c;
			var r: Number, g: Number, b: Number;
			if (h < 1)      { r = c; g = x; b = 0; }
			else if (h < 2) { r = x; g = c; b = 0; }
			else if (h < 3) { r = 0; g = c; b = x; }
			else if (h < 4) { r = 0; g = x; b = c; }
			else if (h < 5) { r = x; g = 0; b = c; }
			else            { r = c; g = 0; b = x; }
			return (uint(Math.round((r + m) * 255)) << 16) | (uint(Math.round((g + m) * 255)) << 8)
				| uint(Math.round((b + m) * 255));
		}
	}
}
