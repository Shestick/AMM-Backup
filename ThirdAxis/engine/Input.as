package engine {

	import flash.display.Stage;
	import flash.events.Event;
	import flash.events.KeyboardEvent;
	import flash.events.MouseEvent;

	/**
	 * Keyboard state, polled by the game loop instead of acting inside event handlers.
	 * - isDown(key): held right now (for continuous controls such as WASD).
	 * - consumePresses(key): how many fresh presses since the last call (for discrete actions). Several presses in one
	 *   frame are all counted. OS auto-repeat of a held key is NOT a new press.
	 * - consumeDragX/Y(): mouse movement (px) since the last call. With the cursor locked (stage.mouseLock, fullscreen
	 *   only) every movement counts; otherwise only movement while the left button is held (drag-to-look fallback).
	 */
	public class Input {

		private static const KEY_COUNT: int = 256;

		private var stage: Stage;
		private var down: Vector.<Boolean> = new Vector.<Boolean>(KEY_COUNT, true);
		private var presses: Vector.<int> = new Vector.<int>(KEY_COUNT, true);

		private var mouseHeld: Boolean = false;
		private var lastMouseX: Number = 0;
		private var lastMouseY: Number = 0;
		private var dragX: Number = 0;
		private var dragY: Number = 0;

		public function Input() {}

		public function attach(stage: Stage): void {
			detach();
			this.stage = stage;
			stage.addEventListener(KeyboardEvent.KEY_DOWN, onKeyDown);
			stage.addEventListener(KeyboardEvent.KEY_UP, onKeyUp);
			stage.addEventListener(Event.DEACTIVATE, onDeactivate);
			stage.addEventListener(MouseEvent.MOUSE_DOWN, onMouseDown);
			stage.addEventListener(MouseEvent.MOUSE_UP, onMouseUp);
			stage.addEventListener(MouseEvent.MOUSE_MOVE, onMouseMove);
			stage.addEventListener(Event.MOUSE_LEAVE, onMouseLeave);
			clear();
		}

		public function detach(): void {
			if (!stage) return;
			stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyDown);
			stage.removeEventListener(KeyboardEvent.KEY_UP, onKeyUp);
			stage.removeEventListener(Event.DEACTIVATE, onDeactivate);
			stage.removeEventListener(MouseEvent.MOUSE_DOWN, onMouseDown);
			stage.removeEventListener(MouseEvent.MOUSE_UP, onMouseUp);
			stage.removeEventListener(MouseEvent.MOUSE_MOVE, onMouseMove);
			stage.removeEventListener(Event.MOUSE_LEAVE, onMouseLeave);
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

		public function consumeDragX(): Number {
			var d: Number = dragX;
			dragX = 0;
			return d;
		}

		public function consumeDragY(): Number {
			var d: Number = dragY;
			dragY = 0;
			return d;
		}

		/** Forgets all held keys, pending presses and mouse drag. */
		public function clear(): void {
			for (var i: int = 0; i < KEY_COUNT; i++) {
				down[i] = false;
				presses[i] = 0;
			}
			mouseHeld = false;
			dragX = 0;
			dragY = 0;
		}

		private function onMouseDown(e: MouseEvent): void {
			mouseHeld = true;
			lastMouseX = e.stageX;
			lastMouseY = e.stageY;
		}

		private function onMouseUp(e: MouseEvent): void {
			mouseHeld = false;
		}

		private function onMouseMove(e: MouseEvent): void {
			if (stage.mouseLock) {
				// Locked cursor (fullscreen): the pointer stays put, the event carries the raw movement.
				dragX += e.movementX;
				dragY += e.movementY;
			} else if (mouseHeld) {
				dragX += e.stageX - lastMouseX;
				dragY += e.stageY - lastMouseY;
			}
			lastMouseX = e.stageX;
			lastMouseY = e.stageY;
		}

		/** Cursor left the window: a mouse-up there would be missed. */
		private function onMouseLeave(e: Event): void {
			mouseHeld = false;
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
