package {

	import flash.display.MovieClip;
	import flash.events.MouseEvent;

	/**
	 * Linkage class of the "UI Button" symbol (frames "up", "over", "down").
	 * The label is static text placed over each instance on its screen, so one symbol serves every button.
	 * Code listens for MouseEvent.CLICK on the instance.
	 */
	public class UIButton extends MovieClip {

		private var hovered: Boolean = false;

		public function UIButton() {
			super();
			stop();
			buttonMode = true;
			mouseChildren = false;
			addEventListener(MouseEvent.ROLL_OVER, onOver);
			addEventListener(MouseEvent.ROLL_OUT, onOut);
			addEventListener(MouseEvent.MOUSE_DOWN, onDown);
			addEventListener(MouseEvent.MOUSE_UP, onUp);
		}

		/** Unavailable buttons are dimmed and ignore the mouse (e.g. a level that is not built yet). */
		public function setAvailable(available: Boolean): void {
			mouseEnabled = available;
			alpha = available ? 1 : 0.35;
		}

		private function onOver(e: MouseEvent): void {
			hovered = true;
			gotoAndStop("over");
		}

		private function onOut(e: MouseEvent): void {
			hovered = false;
			gotoAndStop("up");
		}

		private function onDown(e: MouseEvent): void {
			gotoAndStop("down");
		}

		private function onUp(e: MouseEvent): void {
			gotoAndStop(hovered ? "over" : "up");
		}
	}
}
