package {

	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.MovieClip;

	/**
	 * Pre-rendered frames of a full-screen effect clip.
	 * The FLA's Effects symbol uses a 255px inner GlowFilter over the whole stage; rendering it on the frame it appears
	 * caused a visible hitch. bake() renders each frame (with its filters) into a BitmapData once; show() then just
	 * swaps the bitmap. Same look, no filter work during play. Bakes are cached for the whole session.
	 */
	public class BakedEffects {

		private var frames: Vector.<BitmapData> = new Vector.<BitmapData>();
		private var _display: Bitmap = new Bitmap();
		private var timeLeft: Number = 0; // ms until the shown frame is hidden

		public function BakedEffects() {}

		/** The bitmap to put on the display list where the effect clip used to be visible. */
		public function get display(): Bitmap {
			return _display;
		}

		public function get isBaked(): Boolean {
			return frames.length > 0;
		}

		/**
		 * Renders the given frames of source (as it sits in its parent: position, scale, colour) into bitmaps
		 * of width x height, then leaves source on frame 1. Expensive: call once.
		 */
		public function bake(source: MovieClip, frameNumbers: Array, width: int, height: int): void {
			for each (var frame: int in frameNumbers) {
				source.gotoAndStop(frame);
				var bmd: BitmapData = new BitmapData(width, height, true, 0x00000000);
				bmd.draw(source, source.transform.matrix, source.transform.colorTransform, null, null, true);
				if (frames.length <= frame) frames.length = frame + 1;
				frames[frame] = bmd;
			}
			source.gotoAndStop(1);
		}

		/**
		 * Shows a baked frame for duration ms of game time (see update); a new show restarts the countdown.
		 * Replaces the symbol's own `setTimeout(gotoAndStop, 500, 1)` frame scripts, which ran on wall-clock time.
		 */
		public function show(frame: int, duration: Number): void {
			_display.bitmapData = (frame < frames.length) ? frames[frame] : null;
			timeLeft = duration;
		}

		/** Advances the countdown by dt ms of game time (not called while paused, so the effect waits too). */
		public function update(dt: Number): void {
			if (timeLeft <= 0) return;
			timeLeft -= dt;
			if (timeLeft <= 0) hide();
		}

		public function hide(): void {
			_display.bitmapData = null;
			timeLeft = 0;
		}
	}
}
