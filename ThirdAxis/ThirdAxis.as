package {

	import engine.Camera;
	import engine.Input;
	import engine.Vec3;

	import flash.display.MovieClip;
	import flash.display.Shape;
	import flash.events.Event;
	import flash.events.IOErrorEvent;
	import flash.events.SecurityErrorEvent;
	import flash.net.URLLoader;
	import flash.net.URLRequest;
	import flash.text.TextField;
	import flash.text.TextFieldAutoSize;
	import flash.text.TextFormat;
	import flash.ui.Keyboard;
	import flash.utils.getTimer;

	import game.Player;

	import world.GridMap;
	import world.GridRenderer;

	/**
	 * Document class of Third Axis.fla.
	 * Step 1 (grid world): loads a level file, draws its walls and lets the player walk through it in first person.
	 * Controls: WASD walk, drag with the left mouse button to look, F3 toggles the engine overlay.
	 */
	public class ThirdAxis extends MovieClip {

		private static const LEVEL_URL: String = "data/level2.json";
		private static const FOV: Number = 90;          // horizontal, degrees
		private static const NEAR: Number = 10;
		private static const MAX_DT: Number = 50;       // ms; longest simulated step (see Player: step < radius)
		private static const MOUSE_SENSITIVITY: Number = 0.003; // radians per pixel
		private static const OVERLAY_REFRESH: Number = 250;     // ms between overlay updates

		private var camera: Camera;
		private var input: Input = new Input();
		private var map: GridMap;
		private var renderer: GridRenderer;
		private var player: Player = new Player();

		private var background: Shape = new Shape();
		private var worldView: Shape = new Shape();
		private var overlay: TextField = new TextField();

		private var lastTime: int;
		private var overlayTimer: Number = 0;
		private var overlayFrames: int = 0;
		private var drawTime: int = 0;

		public function ThirdAxis() {
			super();
			if (stage) init();
			else addEventListener(Event.ADDED_TO_STAGE, init);
		}

		private function init(e: Event = null): void {
			removeEventListener(Event.ADDED_TO_STAGE, init);
			var w: Number = stage.stageWidth, h: Number = stage.stageHeight;
			camera = new Camera(new Vec3(), Camera.focalFromFov(FOV, w), NEAR, w, h);

			background.graphics.beginFill(GridRenderer.FOG_COLOR);
			background.graphics.drawRect(0, 0, w, h);
			background.graphics.endFill();
			addChild(background);
			addChild(worldView);

			overlay.defaultTextFormat = new TextFormat("_typewriter", 13, 0x000000);
			overlay.autoSize = TextFieldAutoSize.LEFT;
			overlay.background = true;
			overlay.backgroundColor = 0xFFFFFF;
			overlay.selectable = false;
			overlay.mouseEnabled = false;
			overlay.x = overlay.y = 8;
			addChild(overlay);

			loadLevel(LEVEL_URL);
		}

		private function loadLevel(url: String): void {
			overlay.text = "loading " + url + " ...";
			var loader: URLLoader = new URLLoader();
			loader.addEventListener(Event.COMPLETE, onLevelLoaded);
			loader.addEventListener(IOErrorEvent.IO_ERROR, onLevelFailed);
			loader.addEventListener(SecurityErrorEvent.SECURITY_ERROR, onLevelFailed);
			loader.load(new URLRequest(url));
		}

		private function onLevelFailed(e: Event): void {
			overlay.text = "Could not load the level: " + e.toString();
		}

		private function onLevelLoaded(e: Event): void {
			try {
				map = new GridMap(JSON.parse(URLLoader(e.target).data));
			} catch (err: Error) {
				overlay.text = "Bad level file: " + err.message;
				return;
			}
			renderer = new GridRenderer(map);
			player.spawn(map.start.x, map.start.z);
			camera.setRotation(0, 0); // facing north (up on the map)

			stage.focus = stage;
			input.attach(stage);
			lastTime = getTimer();
			addEventListener(Event.ENTER_FRAME, gameLoop);
		}

		private function gameLoop(e: Event): void {
			var now: int = getTimer();
			var dt: Number = Math.min(now - lastTime, MAX_DT);
			lastTime = now;

			if (input.consumePresses(Keyboard.F3) % 2 == 1) overlay.visible = !overlay.visible;

			// Mouse right = turn right, mouse down = look down.
			camera.rotate(input.consumeDragX() * MOUSE_SENSITIVITY, -input.consumeDragY() * MOUSE_SENSITIVITY);
			var ahead: Number = (input.isDown(Keyboard.W) ? 1 : 0) - (input.isDown(Keyboard.S) ? 1 : 0);
			var side: Number = (input.isDown(Keyboard.D) ? 1 : 0) - (input.isDown(Keyboard.A) ? 1 : 0);
			player.update(dt, ahead, side, camera, map);
			player.placeCamera(camera);

			var t0: int = getTimer();
			renderer.draw(worldView.graphics, camera);
			drawTime += getTimer() - t0;

			updateOverlay(dt);
		}

		/** Engine overlay (the proposal's "view that exposes the engine's workings"): frame rate, draw cost, position. */
		private function updateOverlay(dt: Number): void {
			overlayTimer += dt;
			overlayFrames++;
			if (overlayTimer < OVERLAY_REFRESH) return;
			if (overlay.visible) {
				var p: Vec3 = player.position;
				overlay.text = "fps " + Math.round(overlayFrames * 1000 / overlayTimer)
					+ "   draw " + (drawTime / overlayFrames).toFixed(1) + " ms"
					+ "   faces " + renderer.facesDrawn
					+ "\npos " + Math.round(p.x) + ", " + Math.round(p.z)
					+ "   cell " + map.colAt(p.x) + ", " + map.rowAt(p.z)
					+ "   yaw " + Math.round(camera.yaw * 180 / Math.PI) + "  pitch " + Math.round(camera.pitch * 180 / Math.PI)
					+ "\n" + map.name + "   WASD walk, drag LMB look, F3 overlay";
			}
			overlayTimer = 0;
			overlayFrames = 0;
			drawTime = 0;
		}
	}
}
