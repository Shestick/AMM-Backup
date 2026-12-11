package {

	import engine.Input;

	import flash.desktop.NativeApplication;
	import flash.display.MovieClip;
	import flash.display.Sprite;
	import flash.display.StageDisplayState;
	import flash.display.StageScaleMode;
	import flash.events.Event;
	import flash.events.FullScreenEvent;
	import flash.events.KeyboardEvent;
	import flash.events.MouseEvent;
	import flash.text.TextField;
	import flash.ui.Keyboard;
	import flash.ui.Mouse;
	import flash.utils.getTimer;

	import game.GameView;

	import ui.ScreenManager;
	import ui.Settings;

	/**
	 * Document class of Third Axis.fla: the shell. Owns the game view, the screens and the settings, and switches
	 * between states. One ENTER_FRAME loop drives everything with the real frame time dt.
	 *
	 * States:  MENU     a screen with no level behind it (warning, title, levels, ...)
	 *          LOADING  level file on its way
	 *          PLAYING  the level updates, cursor locked
	 *          PAUSED   pause or its settings over the frozen level
	 *          OVER     death or results over the frozen level
	 *
	 * Navigation is by buttons only; Esc is not read. The runtime always lets Esc drop fullscreen (preventDefault did
	 * not stop it, and the window lost focus), so leaving fullscreen during play simply pauses the game and Resume
	 * brings fullscreen and the window focus back. Play is always fullscreen; F11 gives a window for the menus only
	 * (during play it pauses, like Esc). P also pauses.
	 * The cursor is locked only in fullscreen; in a window, looking falls back to dragging with the left button.
	 */
	public class ThirdAxis extends MovieClip {

		/** Level files by level number (index 0 unused). null = not built yet: its button is disabled. */
		private static const LEVEL_FILES: Array = [null, "data/level1.json", "data/level2.json", null];
		private static const MAX_DT: Number = 50; // ms; longest simulated step (see Player: step < radius)
		private static const MOUSE_SETTLE: Number = 100; // ms of mouse movement ignored after locking the cursor

		private static const MENU: int = 0;
		private static const LOADING: int = 1;
		private static const PLAYING: int = 2;
		private static const PAUSED: int = 3;
		private static const OVER: int = 4;

		private var state: int = MENU;
		private var input: Input = new Input();
		private var settings: Settings = new Settings();
		private var gameView: GameView;
		private var screenLayer: Sprite = new Sprite();
		private var screens: ScreenManager;

		private var currentLevel: int = 0;
		private var settingsFromPause: Boolean = false;
		private var results: Object;  // figures of the last finished level, shared by the results screen and the sheet
		private var lastTime: int;
		private var mouseSettle: Number = 0;         // ms left during which mouse movement is thrown away

		public function ThirdAxis() {
			super();
			if (stage) init();
			else addEventListener(Event.ADDED_TO_STAGE, init);
		}

		private function init(e: Event = null): void {
			removeEventListener(Event.ADDED_TO_STAGE, init);
			var w: Number = stage.stageWidth, h: Number = stage.stageHeight;
			stage.scaleMode = StageScaleMode.SHOW_ALL; // 1280x720 scaled to the screen, letterboxed

			gameView = new GameView(w, h);
			gameView.visible = false;
			addChild(gameView);
			addChild(screenLayer);
			screens = new ScreenManager(screenLayer, w / 2, h / 2);

			settings.load();
			input.attach(stage);
			stage.addEventListener(KeyboardEvent.KEY_DOWN, onShellKey);
			stage.addEventListener(FullScreenEvent.FULL_SCREEN, onFullScreenChange);
			stage.addEventListener(Event.DEACTIVATE, onDeactivate);
			setFullScreen(true);

			showWarning();
			lastTime = getTimer();
			addEventListener(Event.ENTER_FRAME, loop);
		}

		private function loop(e: Event): void {
			var now: int = getTimer();
			var dt: Number = Math.min(now - lastTime, MAX_DT);
			lastTime = now;

			screens.update(dt);
			if (state != PLAYING) return;
			if (mouseSettle > 0) {
				mouseSettle -= dt;
				input.consumeDragX();
				input.consumeDragY();
			}
			if (input.consumePresses(Keyboard.P) > 0) pauseGame();
			else if (input.consumePresses(Keyboard.F7) > 0) die();
			else if (input.consumePresses(Keyboard.F8) > 0) finishLevel();
			else {
				gameView.reduceFlashes = settings.reduceFlashes;
				gameView.update(dt, input, settings.radiansPerPixel);
				if (gameView.isDead) die();
				else if (gameView.isComplete) finishLevel();
			}
		}

		// ---------------------------------------------------------------- keys, fullscreen, cursor

		private function onShellKey(e: KeyboardEvent): void {
			if (e.keyCode == Keyboard.F11) setFullScreen(stage.displayState == StageDisplayState.NORMAL);
		}

		private function setFullScreen(on: Boolean): void {
			try {
				stage.displayState = on ? StageDisplayState.FULL_SCREEN_INTERACTIVE : StageDisplayState.NORMAL;
			} catch (err: Error) {
				// not allowed here (e.g. some test players): stay windowed
			}
		}

		/** Fullscreen lost during play (Esc) pauses: the cursor lock is gone anyway, and Resume restores both. */
		private function onFullScreenChange(e: FullScreenEvent): void {
			if (state != PLAYING) return;
			if (e.fullScreen) captureMouse(true); // F11 back to fullscreen: lock again
			else pauseGame();
		}

		/** Alt-Tab or a click outside the window pauses the game. */
		private function onDeactivate(e: Event): void {
			if (state == PLAYING) pauseGame();
		}

		/**
		 * Locking moves the cursor to the window centre, and the runtime reports that jump as ordinary movement
		 * (the view leapt by the distance from the Resume button to the centre). So movement right after a lock
		 * is thrown away for MOUSE_SETTLE ms.
		 */
		private function captureMouse(on: Boolean): void {
			if (on) mouseSettle = MOUSE_SETTLE;
			var canLock: Boolean = stage.displayState == StageDisplayState.FULL_SCREEN_INTERACTIVE;
			try {
				stage.mouseLock = on && canLock;
			} catch (err: Error) {
				// lock refused: drag-to-look still works
			}
			if (on && canLock) Mouse.hide();
			else Mouse.show();
		}

		// ---------------------------------------------------------------- game flow

		private function startLevel(n: int): void {
			currentLevel = n;
			screens.hide();
			state = LOADING;
			gameView.visible = true;
			gameView.load(n, LEVEL_FILES[n], resumeGame, onLevelFailed);
		}

		private function onLevelFailed(message: String): void {
			state = MENU;
			gameView.showMessage(message);
			screens.show("ScreenPause"); // only its Quit stays: back to the title
			screens.part("btn_resume").visible = false;
			screens.part("btn_settings").visible = false;
			screens.part("btn_restart").visible = false;
			screens.onClick("btn_quit", showTitle);
		}

		private function resumeGame(e: Event = null): void {
			if (stage.displayState == StageDisplayState.NORMAL) {
				stage.nativeWindow.activate(); // leaving fullscreen (Esc, F11) also took the window focus away
				setFullScreen(true);
			}
			screens.hide();
			state = PLAYING;
			input.clear();
			stage.focus = stage;
			gameView.setPaused(false);
			captureMouse(true);
		}

		private function pauseGame(): void {
			state = PAUSED;
			gameView.setPaused(true);
			captureMouse(false);
			showPause();
		}

		private function restartLevel(e: Event = null): void {
			gameView.restart();
			resumeGame();
		}

		/** Out of lives (or F7 for testing). */
		private function die(): void {
			state = OVER;
			gameView.setPaused(true);
			captureMouse(false);
			screens.show("ScreenDeath");
			screens.onClick("btn_restart", restartLevel);
			screens.onClick("btn_quit", showTitle);
		}

		/** Level goal reached (or F8 for testing). Accuracy, parries and rank come with the parry. */
		private function finishLevel(): void {
			state = OVER;
			gameView.setPaused(true);
			captureMouse(false);
			results = {time: formatTime(gameView.levelTime), accuracy: "-", parries: "-",
				damage: String(gameView.damageTaken), rank: "-"};
			showResults();
		}

		private function nextBuiltLevel(after: int): int {
			for (var n: int = after + 1; n < LEVEL_FILES.length; n++) if (LEVEL_FILES[n]) return n;
			return 0;
		}

		private static function formatTime(ms: Number): String {
			var s: int = int(ms / 1000);
			var sec: int = s % 60;
			return int(s / 60) + ":" + (sec < 10 ? "0" : "") + sec;
		}

		// ---------------------------------------------------------------- screens

		private function leaveLevel(): void {
			gameView.unload();
			gameView.visible = false;
			captureMouse(false);
			state = MENU;
		}

		private function showWarning(): void {
			screens.show("ScreenWarning");
			screens.onClick("btn_continue", showTitle);
		}

		private function showTitle(e: Event = null): void {
			leaveLevel();
			screens.show("ScreenTitle");
			screens.onClick("btn_play", onPlay);
			screens.onClick("btn_levels", showLevels);
			screens.onClick("btn_controls", showControls);
			screens.onClick("btn_settings", onTitleSettings);
			screens.onClick("btn_credits", showCredits);
			screens.onClick("btn_quit", onQuit);
		}

		private function onPlay(e: Event): void {
			startLevel(nextBuiltLevel(0));
		}

		private function onQuit(e: Event): void {
			NativeApplication.nativeApplication.exit();
		}

		private function showLevels(e: Event = null): void {
			screens.show("ScreenLevels");
			for (var n: int = 1; n < LEVEL_FILES.length; n++) {
				var button: UIButton = screens.part("btn_lvl" + n) as UIButton;
				if (LEVEL_FILES[n]) button.addEventListener(MouseEvent.CLICK, onLevelPicked);
				else button.setAvailable(false);
			}
			screens.onClick("btn_back", showTitle);
		}

		/** Buttons are named btn_lvl1..btn_lvl3: the digit is the level number. */
		private function onLevelPicked(e: MouseEvent): void {
			var name: String = UIButton(e.currentTarget).name;
			startLevel(int(name.charAt(name.length - 1)));
		}

		private function showControls(e: Event = null): void {
			screens.show("ScreenControls");
			screens.onClick("btn_back", showTitle);
		}

		private function showCredits(e: Event = null): void {
			screens.show("ScreenCredits");
			screens.onClick("btn_back", showTitle);
		}

		private function showPause(): void {
			screens.show("ScreenPause");
			screens.onClick("btn_resume", resumeGame);
			screens.onClick("btn_settings", onPauseSettings);
			screens.onClick("btn_restart", restartLevel);
			screens.onClick("btn_quit", showTitle);
		}

		private function onTitleSettings(e: Event): void {
			settingsFromPause = false;
			showSettings();
		}

		private function onPauseSettings(e: Event): void {
			settingsFromPause = true;
			showSettings();
		}

		/** Every change applies at once (sensitivity is read each frame); saved when the screen closes. */
		private function showSettings(): void {
			screens.show("ScreenSettings");
			slider("sld_music").value = settings.music;
			slider("sld_effects").value = settings.effects;
			slider("sld_voice").value = settings.voice;
			slider("sld_sensitivity").value = settings.sensitivity;
			toggle("tgl_mute").selected = settings.mute;
			toggle("tgl_flash").selected = settings.reduceFlashes;
			for each (var name: String in ["sld_music", "sld_effects", "sld_voice", "sld_sensitivity", "tgl_mute", "tgl_flash"]) {
				screens.part(name).addEventListener(Event.CHANGE, onSettingChanged);
			}
			screens.onClick("btn_back", closeSettings);
		}

		private function onSettingChanged(e: Event): void {
			settings.music = slider("sld_music").value;
			settings.effects = slider("sld_effects").value;
			settings.voice = slider("sld_voice").value;
			settings.sensitivity = slider("sld_sensitivity").value;
			settings.mute = toggle("tgl_mute").selected;
			settings.reduceFlashes = toggle("tgl_flash").selected;
		}

		private function closeSettings(e: Event = null): void {
			settings.save();
			if (settingsFromPause) showPause();
			else showTitle();
		}

		private function slider(name: String): UISlider {
			return screens.part(name) as UISlider;
		}

		private function toggle(name: String): UIToggle {
			return screens.part(name) as UIToggle;
		}

		private function showResults(): void {
			screens.show("ScreenResults");
			fillResults();
			screens.onClick("btn_print", showSheet);
			screens.onClick("btn_next", onNext);
			screens.onClick("btn_quit", showTitle);
		}

		/** The run report: the same figures plus level, name and date, without the Print button. */
		private function showSheet(e: Event): void {
			screens.show("PrintSheet");
			fillResults();
			text("txt_level").text = String(currentLevel);
			var now: Date = new Date();
			text("txt_date").text = now.getDate() + " " + MONTHS[now.getMonth()] + " " + now.getFullYear();
			screens.part("btn_print").visible = false;
			screens.onClick("btn_quit", showTitle);
			stage.focus = text("txt_name"); // the player can type a name straight away
		}

		private static const MONTHS: Array = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];

		private function fillResults(): void {
			text("txt_time").text = results.time;
			text("txt_accuracy").text = results.accuracy;
			text("txt_parries").text = results.parries;
			text("txt_damage").text = results.damage;
			text("txt_rank").text = results.rank;
		}

		private function text(name: String): TextField {
			return screens.part(name) as TextField;
		}

		private function onNext(e: Event): void {
			var n: int = nextBuiltLevel(currentLevel);
			if (n > 0) startLevel(n);
			else showEnding();
		}

		private function showEnding(): void {
			leaveLevel();
			screens.show("ScreenEnding");
			screens.onClick("btn_menu", showTitle);
		}
	}
}
