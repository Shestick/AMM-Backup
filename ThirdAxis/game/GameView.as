package game {

	import engine.Camera;
	import engine.Input;
	import engine.Vec3;

	import flash.display.DisplayObject;
	import flash.display.MovieClip;
	import flash.display.Shape;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.events.IOErrorEvent;
	import flash.events.SecurityErrorEvent;
	import flash.net.URLLoader;
	import flash.net.URLRequest;
	import flash.text.TextField;
	import flash.text.TextFieldAutoSize;
	import flash.text.TextFormat;
	import flash.ui.Keyboard;
	import flash.utils.getDefinitionByName;
	import flash.utils.getTimer;

	import world.GridMap;
	import world.GridRenderer;
	import world.MapMarker;

	/**
	 * One level being played: loads its file, owns the player, draws the world, the HUD and the level card.
	 * Knows nothing about menus; the document class decides when it updates.
	 * Layers, bottom to top: fog-coloured background, world, level card, HUD, engine overlay (F3).
	 */
	public class GameView extends Sprite {

		public static const START_LIVES: int = 3;

		private static const FOV: Number = 90;      // horizontal, degrees
		private static const NEAR: Number = 10;
		private static const OVERLAY_REFRESH: Number = 250; // ms between overlay updates

		private var viewWidth: Number;
		private var viewHeight: Number;
		private var camera: Camera;
		private var map: GridMap;
		private var renderer: GridRenderer;
		private var player: Player = new Player();

		private var background: Shape = new Shape();
		private var worldView: Shape = new Shape();
		private var cardLayer: Sprite = new Sprite();
		private var hud: MovieClip;
		private var card: MovieClip;
		private var cardWasPlaying: Boolean = false;
		private var overlay: TextField = new TextField();

		private var levelNumber: int;
		private var readyHandler: Function;
		private var failHandler: Function;

		public var lives: int = START_LIVES;
		public var levelTime: Number = 0; // ms of play since the (re)start

		private var sensitivity: Number = 0; // last value used, shown in the overlay
		private var overlayTimer: Number = 0;
		private var overlayFrames: int = 0;
		private var drawTime: int = 0;

		public function GameView(width: Number, height: Number) {
			super();
			viewWidth = width;
			viewHeight = height;
			camera = new Camera(new Vec3(), Camera.focalFromFov(FOV, width), NEAR, width, height);

			background.graphics.beginFill(GridRenderer.FOG_COLOR);
			background.graphics.drawRect(0, 0, width, height);
			background.graphics.endFill();
			addChild(background);
			addChild(worldView);
			addChild(cardLayer);

			hud = makeSymbol("Hud");
			if (hud) {
				hud.x = width / 2;
				hud.y = height / 2;
				hud.mouseEnabled = hud.mouseChildren = false;
				addChild(hud);
			}

			overlay.defaultTextFormat = new TextFormat("_typewriter", 13, 0x000000);
			overlay.autoSize = TextFieldAutoSize.LEFT;
			overlay.background = true;
			overlay.backgroundColor = 0xFFFFFF;
			overlay.selectable = false;
			overlay.mouseEnabled = false;
			overlay.x = overlay.y = 8;
			overlay.visible = false;
			addChild(overlay);
		}

		/** Creates a library symbol by its linkage name; null if the FLA does not have it (yet). */
		public static function makeSymbol(linkage: String): MovieClip {
			try {
				var symbol: Class = getDefinitionByName(linkage) as Class;
				return new symbol() as MovieClip;
			} catch (err: ReferenceError) {
				// symbol not in the library
			}
			return null;
		}

		public function get isLoaded(): Boolean {
			return renderer != null;
		}

		/** Loads and starts a level. Calls onReady() when playable or onFail(message) on any error. */
		public function load(levelNumber: int, url: String, onReady: Function, onFail: Function): void {
			unload();
			this.levelNumber = levelNumber;
			readyHandler = onReady;
			failHandler = onFail;
			var loader: URLLoader = new URLLoader();
			loader.addEventListener(Event.COMPLETE, onLoaded);
			loader.addEventListener(IOErrorEvent.IO_ERROR, onLoadFailed);
			loader.addEventListener(SecurityErrorEvent.SECURITY_ERROR, onLoadFailed);
			loader.load(new URLRequest(url));
		}

		public function unload(): void {
			map = null;
			renderer = null;
			worldView.graphics.clear();
			removeCard();
		}

		private function onLoadFailed(e: Event): void {
			failHandler("Could not load the level: " + e.toString());
		}

		private function onLoaded(e: Event): void {
			try {
				map = new GridMap(JSON.parse(URLLoader(e.target).data));
			} catch (err: Error) {
				failHandler("Bad level file: " + err.message);
				return;
			}
			renderer = new GridRenderer(map);
			restart();
			readyHandler();
		}

		/** Back to the level's start: position, lives, timer, HUD, level card. */
		public function restart(): void {
			player.spawn(map.start.x, map.start.z);
			camera.setRotation(0, 0); // facing north (up on the map)
			player.placeCamera(camera);
			renderer.draw(worldView.graphics, camera); // so a frozen frame is never empty
			lives = START_LIVES;
			levelTime = 0;
			updateHud();
			showCard();
		}

		/** Freezes the level card's animation while a menu is open (the world is frozen by not calling update). */
		public function setPaused(paused: Boolean): void {
			if (!card) return;
			if (paused) {
				cardWasPlaying = card.isPlaying;
				card.stop();
			} else if (cardWasPlaying) {
				card.play();
			}
		}

		/** One frame of play. sensitivity: radians of turn per pixel of mouse movement. */
		public function update(dt: Number, input: Input, sensitivity: Number): void {
			levelTime += dt;
			this.sensitivity = sensitivity;
			if (input.consumePresses(Keyboard.F3) % 2 == 1) overlay.visible = !overlay.visible;
			if (card && !card.isPlaying) removeCard(); // the card stops itself on its last frame

			// Mouse right = turn right, mouse down = look down.
			camera.rotate(input.consumeDragX() * sensitivity, -input.consumeDragY() * sensitivity);
			var ahead: Number = (input.isDown(Keyboard.W) ? 1 : 0) - (input.isDown(Keyboard.S) ? 1 : 0);
			var side: Number = (input.isDown(Keyboard.D) ? 1 : 0) - (input.isDown(Keyboard.A) ? 1 : 0);
			player.update(dt, ahead, side, camera, map);
			player.placeCamera(camera);

			var t0: int = getTimer();
			renderer.draw(worldView.graphics, camera);
			drawTime += getTimer() - t0;

			updateOverlay(dt);
		}

		/** Shows a message in the overlay (used for load errors). */
		public function showMessage(text: String): void {
			overlay.text = text;
			overlay.visible = true;
		}

		private function updateHud(): void {
			if (!hud) return;
			var livesText: TextField = hud.getChildByName("txt_lives") as TextField;
			if (livesText) livesText.text = String(lives);
			var keys: MovieClip = hud.getChildByName("keys") as MovieClip;
			if (keys) {
				keys.visible = countMarkers("key") > 0;
				keys.gotoAndStop("0");
			}
			var boss: DisplayObject = hud.getChildByName("boss");
			if (boss) boss.visible = false; // shown on the Seraph fight only
		}

		private function countMarkers(kind: String): int {
			var n: int = 0;
			for each (var m: MapMarker in map.markers) if (m.kind == kind) n++;
			return n;
		}

		/** Level title card: frame label "lvl<N>", plays its own fade and stops on its last frame. */
		private function showCard(): void {
			removeCard();
			card = makeSymbol("LevelCard");
			if (!card) return;
			card.x = viewWidth / 2;
			card.y = viewHeight / 2;
			card.mouseEnabled = card.mouseChildren = false;
			cardLayer.addChild(card);
			card.gotoAndPlay("lvl" + levelNumber);
			cardWasPlaying = true;
		}

		private function removeCard(): void {
			if (card) {
				card.stop();
				cardLayer.removeChild(card);
			}
			card = null;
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
					+ "   sens " + sensitivity.toFixed(5) + " rad/px"
					+ "\n" + map.name + "   F3 overlay   F7 test death   F8 test level end";
			}
			overlayTimer = 0;
			overlayFrames = 0;
			drawTime = 0;
		}
	}
}
