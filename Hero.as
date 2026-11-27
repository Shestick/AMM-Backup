package {

	import flash.display.MovieClip;

	/**
	 * View of the player: library symbol "hero", one frame per lane (frames are normalized to the same size in the FLA).
	 * Game logic (lanes, movement, jump) lives in Player.
	 */
	public class Hero extends MovieClip {

		private var shownLane: int = 0;

		public function Hero() {
			super();
		}

		public function reset(): void {
			shownLane = 0;
			gotoAndStop(1);
		}

		/** Switches to the frame of the given lane (0-based) if it is not already shown. */
		public function showLane(lane: int): void {
			if (lane == shownLane) return;
			shownLane = lane;
			gotoAndStop(lane + 1);
		}
	}
}
