package {

	/**
	 * Colours for consecutive projectile waves.
	 * - With GRAY_CHANCE the wave is dark gray/near-black (never twice in a row).
	 * - Otherwise the hue is uniformly random on the arc [WAVE_HUE_MIN, WAVE_HUE_MAX], but at least MIN_HUE_DISTANCE
	 *   (fraction of the arc) away from the previous coloured wave, so neighbours stay distinct without a visible rhythm.
	 * Saturation is fixed; value is randomized a little within [WAVE_VALUE_MIN, WAVE_VALUE_MAX].
	 */
	public class WavePalette {

		private static const MIN_HUE_DISTANCE: Number = 0.25;

		private var lastHue: Number;   // 0..1 along the hue arc, NaN if no coloured wave yet
		private var lastWasGray: Boolean;

		public function WavePalette() {
			reset();
		}

		public function reset(): void {
			lastHue = NaN;
			lastWasGray = false;
		}

		public function next(): uint {
			if (!lastWasGray && Math.random() < GameConfig.WAVE_GRAY_CHANCE) {
				lastWasGray = true;
				var gray: Number = randomBetween(GameConfig.WAVE_GRAY_VALUE_MIN, GameConfig.WAVE_GRAY_VALUE_MAX);
				return ProjectUtils.hsvToRgb(0, 0, gray);
			}

			lastWasGray = false;
			lastHue = isNaN(lastHue) ? Math.random() : randomAwayFrom(lastHue, MIN_HUE_DISTANCE);

			var hue: Number = GameConfig.WAVE_HUE_MIN + lastHue * (GameConfig.WAVE_HUE_MAX - GameConfig.WAVE_HUE_MIN);
			var value: Number = randomBetween(GameConfig.WAVE_VALUE_MIN, GameConfig.WAVE_VALUE_MAX);
			return ProjectUtils.hsvToRgb(hue, GameConfig.WAVE_SATURATION, value);
		}

		/**
		 * Random in [0, 1) at least d from prev, distance measured around a circle.
		 * The circular version keeps the long-run distribution uniform (a linear exclusion zone over-samples the arc ends),
		 * and the linear distance along the arc is never smaller than the circular one, so neighbours still differ by >= d.
		 */
		private static function randomAwayFrom(prev: Number, d: Number): Number {
			return (prev + d + Math.random() * (1 - 2 * d)) % 1;
		}

		private static function randomBetween(a: Number, b: Number): Number {
			return a + Math.random() * (b - a);
		}
	}
}
