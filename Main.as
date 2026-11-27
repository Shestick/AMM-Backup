package {

	import flash.display.DisplayObject;
	import flash.display.MovieClip;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.events.MouseEvent; // used by the FLA frame scripts (they compile inside Main and share its imports)
	import flash.ui.Keyboard;
	import flash.utils.getTimer;

	/**
	 * Document class of OctaHero.fla: game flow, rules, HUD, and wiring of the parts.
	 * FLA contract (see REFACTOR_LOG.md): frame "play" calls startGame(); the game jumps to "win"/"fail" when it ends;
	 * stage instances txt_score, txt_lives, effects, btn_start, btn_replay are auto-declared by Animate.
	 */
	public class Main extends MovieClip {

		// Game modes
		private static const MODE_START: String = "start";
		private static const MODE_PLAY: String = "play";
		private static const MODE_PAUSED: String = "paused";
		private static const MODE_FINISHED: String = "finished";

		// Rules
		private static const START_LIVES: int = 3;
		private static const BONUS_LIFE_EVERY: int = 10;  // points
		private static const WIN_SCORE: int = 1000;       // reaching it ends the game immediately
		private static const MIN_SCORE_TO_WIN: int = 70;  // when lives run out: below = fail, otherwise win

		/**
		 * Longest simulated step (ms). Only a frame hitch exceeds it. Keeps projectiles from skipping the hit zone:
		 * at 3000 units/s a 50 ms step is 150 units, less than the 2 * HIT_REACH_FRONTAL = 260 deep zone.
		 */
		private static const MAX_DT: Number = 50;

		private static const MUSIC_VOLUME: Number = 0.25;

		// Effects symbol frames
		private static const EFFECT_BONUS_LIFE: int = 2;
		private static const EFFECT_LOST_LIFE: int = 3;
		private static const EFFECT_DURATION: Number = 300; // ms (the symbol's own frame scripts used 500)

		private var gameMode: String = MODE_START;
		private var score: int;
		private var lives: int;
		private var lastTime: int;
		private var timeSinceLastSpawn: Number;
		// Set by a hit that ends the game; acted on after the collision pass, never in the middle of a loop.
		private var gameOver: Boolean;
		private var gameWon: Boolean;

		// Back to front: floor, floor decals (player shadow), world (player and projectiles, depth-sorted every frame).
		private var backgroundLayer: Sprite = new Sprite();
		private var shadowLayer: Sprite = new Sprite();
		private var worldLayer: Sprite = new Sprite();

		private var camera: Camera = new Camera(new Vec3(0, 0, GameConfig.CAMERA_Z), GameConfig.CAMERA_FOCAL,
			GameConfig.CAMERA_NEAR, GameConfig.GAME_WIDTH, GameConfig.GAME_HEIGHT);
		private var difficulty: DifficultyManager = new DifficultyManager();
		private var projectiles: ProjectileManager = new ProjectileManager(camera, worldLayer, difficulty);
		private var player: Player = new Player(camera, shadowLayer.graphics);
		private var input: Input = new Input();
		private var music: MusicPlayer = new MusicPlayer(new MusicTrack(), MUSIC_VOLUME);
		private var bakedEffects: BakedEffects = new BakedEffects();

		public function Main() {
			super();
		}

		/** Called from the "play" frame script; also on every restart. */
		public function startGame(): void {
			music.play();
			if (stage) stage.focus = stage;
			input.attach(stage);
			addEventListener(Event.ENTER_FRAME, gameLoop);

			gameMode = MODE_PLAY;
			gameOver = false;
			difficulty.reset();
			projectiles.reset();
			player.reset();
			score = 0;
			lives = START_LIVES;
			lastTime = 0;
			timeSinceLastSpawn = 0;

			setUpEffects();
			addChild(backgroundLayer);
			addChild(shadowLayer);
			addChild(worldLayer);
			worldLayer.addChild(player.sprite);

			player.update(0, difficulty.playerSnapRate);
			player.draw();
			updateHud();
			Floor.draw(backgroundLayer.graphics, camera);
		}

		private function gameLoop(e: Event): void {
			if (lastTime == 0) lastTime = getTimer();
			var now: int = getTimer();
			var dt: Number = Math.min(now - lastTime, MAX_DT);
			lastTime = now;

			handleInput();
			if (gameMode != MODE_PLAY) return;

			player.update(dt, difficulty.playerSnapRate);
			player.draw();
			bakedEffects.update(dt);

			timeSinceLastSpawn += dt;
			if (timeSinceLastSpawn >= difficulty.spawnInterval) {
				projectiles.spawnWave();
				timeSinceLastSpawn = 0;
			}

			projectiles.update(dt);
			checkCollisions();
			if (gameOver) {
				endGame(gameWon);
				return;
			}
			sortWorld();
		}

		/** Space toggles pause (an odd number of presses this frame); arrows move only while playing. */
		private function handleInput(): void {
			if (input.consumePresses(Keyboard.SPACE) % 2 == 1) togglePause();

			var left: int = input.consumePresses(Keyboard.LEFT);
			var right: int = input.consumePresses(Keyboard.RIGHT);
			if (gameMode != MODE_PLAY) return; // presses while paused are dropped

			for (; left > 0; left--) player.moveLeft();
			for (; right > 0; right--) player.moveRight();
		}

		/**
		 * Ellipsoid test (GameConfig.HIT_REACH_LATERAL / HIT_REACH_FRONTAL) between the player and every projectile
		 * not hit yet, on both sides of the player. Only marks the end of the game; endGame runs after the pass.
		 */
		private function checkCollisions(): void {
			var list: Vector.<Octahedron> = projectiles.active;
			for (var i: int = 0; i < list.length && !gameOver; i++) {
				var octa: Octahedron = list[i];
				if (octa.isHit) continue;
				if (!HitTest.inEllipsoid(player.x, player.y, player.z, octa.location.x, octa.location.y, octa.location.z,
						GameConfig.HIT_REACH_LATERAL, GameConfig.HIT_REACH_FRONTAL)) continue;

				octa.hit();
				if (octa.isBreakable) {
					onGoodHit();
				} else {
					onBadHit();
				}
			}
		}

		/**
		 * Sorts the projectiles by depth, puts the player between the ones behind and in front of it,
		 * and fixes only the child indices that changed.
		 */
		private function sortWorld(): void {
			projectiles.sortByDepth();
			var list: Vector.<Octahedron> = projectiles.active;
			var index: int = 0;
			var playerPlaced: Boolean = false;
			for (var i: int = 0; i < list.length; i++) {
				if (!playerPlaced && list[i].depth < player.z) {
					placeChild(player.sprite, index++);
					playerPlaced = true;
				}
				placeChild(list[i], index++);
			}
			if (!playerPlaced) placeChild(player.sprite, index);
		}

		private function placeChild(child: DisplayObject, index: int): void {
			if (worldLayer.getChildAt(index) != child) worldLayer.setChildIndex(child, index);
		}

		private function onGoodHit(): void {
			player.jump();
			score++;
			difficulty.updateScore(score);

			if (score % BONUS_LIFE_EVERY == 0) {
				lives++;
				playEffect(EFFECT_BONUS_LIFE);
			}
			updateHud();

			if (score == WIN_SCORE) setGameOver(true);
		}

		private function onBadHit(): void {
			lives--;
			playEffect(EFFECT_LOST_LIFE);
			updateHud();

			if (lives == 0) setGameOver(score >= MIN_SCORE_TO_WIN);
		}

		private function setGameOver(won: Boolean): void {
			gameOver = true;
			gameWon = won;
		}

		private function endGame(won: Boolean): void {
			gameMode = MODE_FINISHED;
			clearUp();
			gotoAndStop(won ? "win" : "fail");
			updateHud(); // the end frames have their own text fields
		}

		private function togglePause(): void {
			if (gameMode == MODE_PLAY) {
				gameMode = MODE_PAUSED;
				music.pause();
			} else if (gameMode == MODE_PAUSED) {
				gameMode = MODE_PLAY;
				music.resume();
			}
		}

		/** Text fields exist only on some frames, hence the null checks. */
		private function updateHud(): void {
			if (txt_score) txt_score.text = String(score);
			if (txt_lives) txt_lives.text = String(lives);
		}

		/**
		 * Bakes the Effects symbol's filtered frames once per session (see BakedEffects) and puts the bitmap right above
		 * the (now always empty) effects clip, so it keeps the same place in the draw order.
		 * The bake runs on the first frame of the first game, where dt is 0, so the cost does not touch gameplay.
		 */
		private function setUpEffects(): void {
			bakedEffects.hide();
			if (!effects) return;
			if (!bakedEffects.isBaked) {
				bakedEffects.bake(effects, [EFFECT_BONUS_LIFE, EFFECT_LOST_LIFE], GameConfig.GAME_WIDTH, GameConfig.GAME_HEIGHT);
			}
			effects.gotoAndStop(1);
			addChildAt(bakedEffects.display, getChildIndex(effects) + 1);
		}

		/** Shows an effect frame for EFFECT_DURATION ms of game time. */
		private function playEffect(frame: int): void {
			bakedEffects.show(frame, EFFECT_DURATION);
		}

		/** Removes everything the game added; the end frames are shown over an empty stage. */
		private function clearUp(): void {
			projectiles.reset();

			if (worldLayer.contains(player.sprite)) worldLayer.removeChild(player.sprite);
			bakedEffects.hide();
			if (bakedEffects.display.parent) bakedEffects.display.parent.removeChild(bakedEffects.display);
			shadowLayer.graphics.clear();
			backgroundLayer.graphics.clear();

			removeEventListener(Event.ENTER_FRAME, gameLoop);
			input.detach();
			music.stop();
		}
	}
}
