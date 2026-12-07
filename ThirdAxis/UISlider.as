package {

	import flash.display.DisplayObject;
	import flash.display.MovieClip;
	import flash.events.Event;
	import flash.events.MouseEvent;

	/**
	 * Linkage class of the "UI Slider" symbol: children "track", "knob_front", "knob_back".
	 * value is 0..1 along the track. Press anywhere on the slider and drag; Event.CHANGE is dispatched while dragging.
	 * The two knob parts keep their offset from each other (drawn as front + shadow), so both move by the same amount.
	 * Children are found by name rather than declared, so the class works whether or not the FLA auto-declares
	 * stage instances.
	 */
	public class UISlider extends MovieClip {

		private var trackPart: DisplayObject;
		private var knobFront: DisplayObject;
		private var knobBack: DisplayObject;
		private var backOffset: Number;   // knob_back.x - knob_front.x as drawn
		private var left: Number;         // track ends, local x
		private var right: Number;
		private var current: Number = 0;

		public function UISlider() {
			super();
			stop();
			trackPart = getChildByName("track");
			knobFront = getChildByName("knob_front");
			knobBack = getChildByName("knob_back");
			// Fields are not named track/knob_front/knob_back: with auto-declare on, Animate adds those itself.
			if (!trackPart || !knobFront || !knobBack) throw new Error("UI Slider needs children track, knob_front and knob_back");
			backOffset = knobBack.x - knobFront.x;
			left = trackPart.x - trackPart.width / 2;   // track registration is centred
			right = trackPart.x + trackPart.width / 2;
			buttonMode = true;
			mouseChildren = false;
			addEventListener(MouseEvent.MOUSE_DOWN, onDown);
			value = 0;
		}

		public function get value(): Number {
			return current;
		}

		public function set value(v: Number): void {
			current = v < 0 ? 0 : (v > 1 ? 1 : v);
			knobFront.x = left + current * (right - left);
			knobBack.x = knobFront.x + backOffset;
		}

		private function onDown(e: MouseEvent): void {
			stage.addEventListener(MouseEvent.MOUSE_MOVE, onMove);
			stage.addEventListener(MouseEvent.MOUSE_UP, onUp);
			onMove(e);
		}

		private function onMove(e: MouseEvent): void {
			value = (mouseX - left) / (right - left);
			dispatchEvent(new Event(Event.CHANGE));
		}

		private function onUp(e: MouseEvent): void {
			stage.removeEventListener(MouseEvent.MOUSE_MOVE, onMove);
			stage.removeEventListener(MouseEvent.MOUSE_UP, onUp);
		}
	}
}
