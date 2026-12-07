package ui {

	import flash.display.DisplayObject;
	import flash.display.MovieClip;
	import flash.display.Sprite;
	import flash.events.MouseEvent;
	import flash.text.TextField;
	import flash.text.TextFieldType;
	import flash.utils.getDefinitionByName;

	/**
	 * Shows one screen at a time. Screens are library symbols with linkage (ScreenTitle, ScreenPause, ...),
	 * created by name, centred on the stage, and faded in with a smoothstep ease (alpha 0 -> 1, scale 0.96 -> 1).
	 * A screen is thrown away when another one is shown, together with its listeners.
	 */
	public class ScreenManager {

		private static const FADE_MS: Number = 250;
		private static const START_SCALE: Number = 0.96;

		private var layer: Sprite;
		private var centreX: Number;
		private var centreY: Number;
		private var screen: MovieClip;
		private var screenName: String;
		private var fade: Number = 0;

		public function ScreenManager(layer: Sprite, centreX: Number, centreY: Number) {
			this.layer = layer;
			this.centreX = centreX;
			this.centreY = centreY;
		}

		/** Linkage name of the screen on display, or null. */
		public function get current(): String {
			return screenName;
		}

		public function show(linkage: String): MovieClip {
			hide();
			var symbol: Class = getDefinitionByName(linkage) as Class;
			screen = new symbol() as MovieClip;
			screenName = linkage;
			passClicksThroughText(screen);
			screen.x = centreX;
			screen.y = centreY;
			fade = 0;
			applyFade(0);
			layer.addChild(screen);
			return screen;
		}

		public function hide(): void {
			if (screen) layer.removeChild(screen);
			screen = null;
			screenName = null;
		}

		public function update(dt: Number): void {
			if (!screen || fade >= FADE_MS) return;
			fade += dt;
			applyFade(fade >= FADE_MS ? 1 : fade / FADE_MS);
		}

		/** Named child of the current screen; a missing name is an FLA mistake, so it fails loudly. */
		public function part(name: String): DisplayObject {
			var child: DisplayObject = screen ? screen.getChildByName(name) : null;
			if (!child) throw new Error(screenName + " has no instance named '" + name + "'");
			return child;
		}

		public function onClick(name: String, handler: Function): void {
			part(name).addEventListener(MouseEvent.CLICK, handler);
		}

		/** Text that is not an input field must not catch the mouse, or it blocks the buttons under it. */
		private static function passClicksThroughText(screen: MovieClip): void {
			for (var i: int = 0; i < screen.numChildren; i++) {
				var field: TextField = screen.getChildAt(i) as TextField;
				if (field && field.type != TextFieldType.INPUT) {
					field.selectable = false;
					field.mouseEnabled = false;
				}
			}
		}

		private function applyFade(t: Number): void {
			var s: Number = t * t * (3 - 2 * t); // smoothstep: zero slope at both ends
			screen.alpha = s;
			screen.scaleX = screen.scaleY = START_SCALE + (1 - START_SCALE) * s;
		}
	}
}
