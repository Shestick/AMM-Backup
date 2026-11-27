package {

	import flash.display.Stage;
	import flash.events.Event;
	import flash.events.KeyboardEvent;

	/**
	 * Keyboard state, polled by the game loop instead of acting inside event handlers.
	 * - isDown(key): held right now (for continuous controls such as WASD).
	 * - consumePresses(key): how many fresh presses since the last call (for discrete actions). Several presses in one
	 *   frame are all counted. OS auto-repeat of a held key is NOT a new press.
	 */
	public class Input {

		private static const KEY_COUNT: int = 256;

		private var stage: Stage;
		private var down: Vector.<Boolean> = new Vector.<Boolean>(KEY_COUNT, true);
		private var presses: Vector.<int> = new Vector.<int>(KEY_COUNT, true);

		public function Input() {}

		public function attach(stage: Stage): void {
			detach();
			this.stage = stage;
			stage.addEventListener(KeyboardEvent.KEY_DOWN, onKeyDown);
			stage.addEventListener(KeyboardEvent.KEY_UP, onKeyUp);
			stage.addEventListener(Event.DEACTIVATE, onDeactivate);
			clear();
		}

		public function detach(): void {
			if (!stage) return;
			stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyDown);
			stage.removeEventListener(KeyboardEvent.KEY_UP, onKeyUp);
			stage.removeEventListener(Event.DEACTIVATE, onDeactivate);
			stage = null;
			clear();
		}

		public function isDown(keyCode: uint): Boolean {
			return keyCode < KEY_COUNT && down[keyCode];
		}

		public function consumePresses(keyCode: uint): int {
			if (keyCode >= KEY_COUNT) return 0;
			var n: int = presses[keyCode];
			presses[keyCode] = 0;
			return n;
		}

		/** Forgets all held keys and pending presses. */
		public function clear(): void {
			for (var i: int = 0; i < KEY_COUNT; i++) {
				down[i] = false;
				presses[i] = 0;
			}
		}

		private function onKeyDown(e: KeyboardEvent): void {
			var k: uint = e.keyCode;
			if (k >= KEY_COUNT || down[k]) return; // auto-repeat
			down[k] = true;
			presses[k]++;
		}

		private function onKeyUp(e: KeyboardEvent): void {
			if (e.keyCode < KEY_COUNT) down[e.keyCode] = false;
		}

		/** Window lost focus: key-up events will not arrive, so nothing may stay "held". */
		private function onDeactivate(e: Event): void {
			clear();
		}
	}
}
