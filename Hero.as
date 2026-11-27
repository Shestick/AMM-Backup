package {

	import flash.display.MovieClip;

	/**
	 * Player sprite (library symbol "hero", one frame per lane).
	 * targetLane is where the player is heading; currentLane is the lane it is visually in.
	 */
	public class Hero extends MovieClip {

		private var _currentLane: int = 0;
		private var _targetLane: int = 0;

		public function Hero() {
			super();
		}

		public function reset(): void {
			_currentLane = 0;
			_targetLane = 0;
			gotoAndStop(1);
		}

		public function get targetLane(): int {
			return _targetLane;
		}

		public function get currentLane(): int {
			return _currentLane;
		}

		public function set currentLane(value: int): void {
			if (_currentLane == value) return;
			_currentLane = value;
			gotoAndStop(_currentLane + 1);
		}

		public function moveLeft(): void {
			if (_currentLane > 0 && _targetLane > 0) _targetLane--;
		}

		public function moveRight(): void {
			var last: int = GameConfig.LANE_COUNT - 1;
			if (_currentLane < last && _targetLane < last) _targetLane++;
		}
	}
}
