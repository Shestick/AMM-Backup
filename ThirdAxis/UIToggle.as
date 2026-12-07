package {

	import flash.display.MovieClip;
	import flash.events.Event;
	import flash.events.MouseEvent;

	/**
	 * Linkage class of the "UI Toggle" symbol (frames "off", "on").
	 * A click flips the state and dispatches Event.CHANGE.
	 */
	public class UIToggle extends MovieClip {

		private var on: Boolean = false;

		public function UIToggle() {
			super();
			gotoAndStop("off");
			buttonMode = true;
			mouseChildren = false;
			addEventListener(MouseEvent.CLICK, onClick);
		}

		public function get selected(): Boolean {
			return on;
		}

		public function set selected(value: Boolean): void {
			on = value;
			gotoAndStop(on ? "on" : "off");
		}

		private function onClick(e: MouseEvent): void {
			selected = !on;
			dispatchEvent(new Event(Event.CHANGE));
		}
	}
}
