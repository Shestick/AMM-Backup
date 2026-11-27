package {

	import flash.display.MovieClip;

	public class Hero extends MovieClip {

		public var _currentLane: int = 0;
		public var targetLane: int = 0;

		public function Hero() {

		}

		public function get currentLane(): int {
			return _currentLane;
		}

		public function set currentLane(value: int): void {
			if (_currentLane != value) {
				_currentLane = value;

				onLaneChanged(_currentLane);
			}
		}

		public function moveLeft(): void {
			if ((_currentLane > 0) && (targetLane > 0)) {
				targetLane--;
				/*trace(targetLane);*/
			}
		}

		public function moveRight(): void {
			if ((_currentLane < 3) && (targetLane < 3)) {
				targetLane++;
				/*trace(targetLane);*/
			}
		}

		private function onLaneChanged(newLane: int): void {
			this.gotoAndStop(newLane+1);
		}
	}
}