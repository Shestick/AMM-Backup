package {

	public class DifficultyManager {

		public var currentLevel: int = 0;

		private var spawnIntervals: Array = [2000, 1600, 1600, 1300, 1300, 1000, 800, 700, 600, 500];
		private var projectileSpeeds: Array = [10, 12, 15, 15, 18, 20, 22, 23, 24, 25];
		private var waveFlags: Array = [false, true, true, true, true, true, true, true, true, true];
		private var rotationFlags: Array = [false, false, false, true, true, true, true, false, false, false];
		public var freeRotationFlags: Array = [false, false, false, false, false, false, false, true, true, true];
		private var characterSpeedArray: Array = [0.3, 0.3, 0.3, 0.3, 0.35, 0.35, 0.4, 0.4, 0.45, 0.45]

		public function DifficultyManager() {}

		public function updateScore(score: int): void {
			currentLevel = score / 10;
			if (currentLevel > 9) currentLevel = 9;
		}

		public function get currentSpawnInterval(): int {
			return spawnIntervals[currentLevel];
		}

		public function get currentSpeed(): Number {
			return -projectileSpeeds[currentLevel];
		}

		public function get isWaveEnabled(): Boolean {
			return waveFlags[currentLevel];
		}

		public function get isRotating(): Boolean {
			return rotationFlags[currentLevel];
		}

		public function get isFreeRotating(): Boolean {
			return freeRotationFlags[currentLevel];
		}

		public function get currentPlayerSpeed(): Number {
			return characterSpeedArray[currentLevel];
		}
	}
}