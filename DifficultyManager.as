package {

	/** Difficulty level (0..9) derived from score; each table is indexed by level. */
	public class DifficultyManager {

		private static const SCORE_PER_LEVEL: int = 10;

		private static const SPAWN_INTERVALS: Array = [2000, 1600, 1600, 1300, 1300, 1000, 800, 700, 600, 500]; // ms
		private static const PROJECTILE_SPEEDS: Array = [1200, 1440, 1800, 1800, 2160, 2400, 2640, 2760, 2880, 3000]; // units / s
		private static const WAVE_FLAGS: Array = [false, true, true, true, true, true, true, true, true, true];
		private static const ROTATION_FLAGS: Array = [false, false, false, true, true, true, true, false, false, false];
		private static const FREE_ROTATION_FLAGS: Array = [false, false, false, false, false, false, false, true, true, true];
		// Player lane snap rate lambda (1/s): x approaches the target lane as exp(-lambda * t).
		// Equal to the old per-frame lerp factors 0.3 / 0.35 / 0.4 / 0.45 at 24 fps: lambda = -ln(1 - k) * 24.
		private static const PLAYER_SNAP_RATES: Array = [8.560, 8.560, 8.560, 8.560, 10.339, 10.339, 12.260, 12.260, 14.348, 14.348];

		private static const MAX_LEVEL: int = SPAWN_INTERVALS.length - 1;

		private var level: int = 0;

		public function DifficultyManager() {}

		public function reset(): void {
			level = 0;
		}

		public function updateScore(score: int): void {
			level = Math.min(int(score / SCORE_PER_LEVEL), MAX_LEVEL);
		}

		public function get spawnInterval(): int {
			return SPAWN_INTERVALS[level];
		}

		/** Projectile velocity along z (negative: towards the player). */
		public function get projectileVelocityZ(): Number {
			return -PROJECTILE_SPEEDS[level];
		}

		public function get isWaveEnabled(): Boolean {
			return WAVE_FLAGS[level];
		}

		public function get isRotating(): Boolean {
			return ROTATION_FLAGS[level];
		}

		public function get isFreeRotating(): Boolean {
			return FREE_ROTATION_FLAGS[level];
		}

		/** See PLAYER_SNAP_RATES. */
		public function get playerSnapRate(): Number {
			return PLAYER_SNAP_RATES[level];
		}
	}
}
