package {

	import flash.display.DisplayObject;
	import flash.display.Graphics;
	import flash.display.MovieClip;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.events.KeyboardEvent;
	import flash.events.MouseEvent; // used by the FLA frame scripts (they compile inside Main and share its imports)
	import flash.geom.Point;
	import flash.media.Sound;
	import flash.media.SoundChannel;
	import flash.media.SoundTransform;
	import flash.ui.Keyboard;
	import flash.utils.getTimer;

	/**
	 * Document class of OctaHero.fla.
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
		private static const SPAWN_CHANCE: Number = 0.9;  // per lane per wave
		private static const SECOND_BREAKABLE_CHANCE: Number = 0.2;

		/**
		 * Longest simulated step (ms). Only a frame hitch exceeds it. Keeps projectiles from skipping the hit zone:
		 * at 3000 units/s a 50 ms step is 150 units, less than the 2 * HIT_REACH_FRONTAL = 260 deep zone.
		 */
		private static const MAX_DT: Number = 50;

		// Player
		private static const PLAYER_SPRITE_SIZE: Number = 650; // px, every frame of the hero symbol is normalized to this
		private static const JUMP_SPEED: Number = 8.4;         // jump phase, rad/s (was 0.35 rad per frame at 24 fps)
		private static const JUMP_HEIGHT: Number = 80;
		private static const SHADOW_ALPHA: Number = 0.75;

		private static const MUSIC_VOLUME: Number = 0.25;
		private static const MUSIC_LOOPS: int = 9999;

		// Effects symbol frames
		private static const EFFECT_BONUS_LIFE: int = 2;
		private static const EFFECT_LOST_LIFE: int = 3;
		private static const EFFECT_DURATION: Number = 300; // ms (the symbol's own frame scripts used 500)

		private var camera: Camera = new Camera(new Vec3(0, 0, GameConfig.CAMERA_Z), GameConfig.CAMERA_FOCAL,
			GameConfig.CAMERA_NEAR, GameConfig.GAME_WIDTH, GameConfig.GAME_HEIGHT);
		private var tmpVec: Vec3 = new Vec3();
		private var tmpPoint: Point = new Point();

		private var gameMode: String = MODE_START;
		private var score: int;
		private var lives: int;
		private var lastTime: int;
		private var timeSinceLastSpawn: Number;
		// Set by a hit that ends the game; acted on after the collision pass, never in the middle of a loop.
		private var gameOver: Boolean;
		private var gameWon: Boolean;

		private var difficulty: DifficultyManager = new DifficultyManager();
		private var bakedEffects: BakedEffects = new BakedEffects();
		private var palette: WavePalette = new WavePalette();

		// Back to front: floor, floor decals (player shadow), world (player and projectiles, depth-sorted every frame).
		private var backgroundLayer: Sprite = new Sprite();
		private var shadowLayer: Sprite = new Sprite();
		private var worldLayer: Sprite = new Sprite();

		/** All live projectiles, kept sorted by depth, far to near (= draw order). */
		private var projectiles: Vector.<Octahedron> = new Vector.<Octahedron>();
		private var wave: Vector.<Octahedron> = new Vector.<Octahedron>(); // scratch list for spawnWave

		private var player: Hero = new Hero();
		private var playerPos: Vec3 = new Vec3(GameConfig.laneX(0), GameConfig.PLAYER_Y, GameConfig.PLAYER_Z);
		private var jumpOffset: Number = 0;
		private var isJumping: Boolean = false;
		private var jumpPhase: Number = 0;

		private var music: Sound = new MusicTrack();
		private var musicChannel: SoundChannel;
		private var musicPausedAt: Number = 0; // ms

		public function Main() {
			super();
		}

		/** Called from the "play" frame script; also on every restart. */
		public function startGame(): void {
			playMusic();
			if (stage) stage.focus = stage;
			addEventListener(Event.ENTER_FRAME, gameLoop);
			stage.addEventListener(KeyboardEvent.KEY_DOWN, onKeyPressed);

			gameMode = MODE_PLAY;
			gameOver = false;
			difficulty.reset();
			palette.reset();
			score = 0;
			lives = START_LIVES;
			lastTime = 0;
			timeSinceLastSpawn = 0;

			playerPos.x = GameConfig.laneX(0);
			player.reset();
			isJumping = false;
			jumpPhase = 0;
			jumpOffset = 0;

			setUpEffects();
			addChild(backgroundLayer);
			addChild(shadowLayer);
			addChild(worldLayer);

			worldLayer.addChild(player);
			updatePlayer(0);
			updateHud();
			drawFloor();
		}

		private function gameLoop(e: Event): void {
			if (lastTime == 0) lastTime = getTimer();
			var now: int = getTimer();
			var dt: Number = Math.min(now - lastTime, MAX_DT);
			lastTime = now;

			if (gameMode != MODE_PLAY) return;

			updatePlayer(dt);
			bakedEffects.update(dt);

			timeSinceLastSpawn += dt;
			if (timeSinceLastSpawn >= difficulty.spawnInterval) {
				spawnWave();
				timeSinceLastSpawn = 0;
			}

			updateProjectiles(dt);
			checkCollisions();
			if (gameOver) {
				endGame(gameWon);
				return;
			}
			sortWorld();
		}

		private function updateProjectiles(dt: Number): void {
			for (var i: int = projectiles.length - 1; i >= 0; i--) {
				var octa: Octahedron = projectiles[i];
				octa.update(dt);

				if (octa.location.z < GameConfig.DESPAWN_Z) {
					octa.graphics.clear();
					worldLayer.removeChild(octa);
					projectiles.removeAt(i);
				}
			}
		}

		/**
		 * Ellipsoid test (GameConfig.HIT_REACH_LATERAL / HIT_REACH_FRONTAL) between the player and every projectile
		 * not hit yet, on both sides of the player. Only marks the end of the game; endGame runs after the pass.
		 */
		private function checkCollisions(): void {
			var px: Number = playerPos.x;
			var py: Number = playerPos.y + jumpOffset;
			var pz: Number = playerPos.z;
			var lateral: Number = GameConfig.HIT_REACH_LATERAL;
			var frontal: Number = GameConfig.HIT_REACH_FRONTAL;

			for (var i: int = 0; i < projectiles.length && !gameOver; i++) {
				var octa: Octahedron = projectiles[i];
				if (octa.isHit) continue;

				var dz: Number = (octa.location.z - pz) / frontal;
				if (dz > 1 || dz < -1) continue;
				var dx: Number = (octa.location.x - px) / lateral;
				var dy: Number = (octa.location.y - py) / lateral;
				if (dx * dx + dy * dy + dz * dz > 1) continue;

				octa.hit();
				if (octa.isBreakable) {
					onGoodHit();
				} else {
					onBadHit();
				}
			}
		}

		/**
		 * Keeps projectiles sorted by depth (insertion sort: the list is almost sorted from the previous frame, ~O(n)),
		 * then puts the player between the projectiles behind and in front of it, and fixes child indices that changed.
		 */
		private function sortWorld(): void {
			var i: int, j: int;
			for (i = 1; i < projectiles.length; i++) {
				var item: Octahedron = projectiles[i];
				for (j = i - 1; j >= 0 && projectiles[j].depth < item.depth; j--) {
					projectiles[j + 1] = projectiles[j];
				}
				projectiles[j + 1] = item;
			}

			var index: int = 0;
			var playerPlaced: Boolean = false;
			for (i = 0; i < projectiles.length; i++) {
				if (!playerPlaced && projectiles[i].depth < playerPos.z) {
					placeChild(player, index++);
					playerPlaced = true;
				}
				placeChild(projectiles[i], index++);
			}
			if (!playerPlaced) placeChild(player, index);
		}

		private function placeChild(child: DisplayObject, index: int): void {
			if (worldLayer.getChildAt(index) != child) worldLayer.setChildIndex(child, index);
		}

		/** Spawns one projectile per lane with SPAWN_CHANCE; one (sometimes two) of the wave are breakable. */
		private function spawnWave(): void {
			var color: uint = palette.next();
			wave.length = 0;

			for (var lane: int = 0; lane < GameConfig.LANE_COUNT; lane++) {
				if (Math.random() >= SPAWN_CHANCE) continue;

				var start: Vec3 = new Vec3(GameConfig.laneX(lane), GameConfig.SPAWN_Y, GameConfig.SPAWN_Z);
				var octa: Octahedron = new Octahedron(camera, difficulty, start, color);
				wave.push(octa);
				projectiles.push(octa); // sortWorld moves it to the far end of the list
				worldLayer.addChild(octa);
			}

			if (wave.length > 0) {
				randomFromWave().setBreakable();
				if (wave.length > 1 && Math.random() < SECOND_BREAKABLE_CHANCE) {
					randomFromWave().setBreakable(); // may pick the same one again
				}
			}
		}

		private function randomFromWave(): Octahedron {
			return wave[int(Math.random() * wave.length)];
		}

		private function onGoodHit(): void {
			isJumping = true;
			jumpPhase = 0;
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

		private function onKeyPressed(e: KeyboardEvent): void {
			if (e.keyCode == Keyboard.SPACE) {
				togglePause();
			}

			if (gameMode != MODE_PLAY) return;

			if (e.keyCode == Keyboard.LEFT) {
				player.moveLeft();
			} else if (e.keyCode == Keyboard.RIGHT) {
				player.moveRight();
			}
		}

		private function togglePause(): void {
			if (gameMode == MODE_PLAY) {
				gameMode = MODE_PAUSED;
				pauseMusic();
			} else if (gameMode == MODE_PAUSED) {
				gameMode = MODE_PLAY;
				resumeMusic();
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

		/** Floor and the green collision strip at the player's depth. */
		private function drawFloor(): void {
			var w: Number = GameConfig.FLOOR_HALF_WIDTH;
			var y: Number = GameConfig.FLOOR_Y;
			var zone: Number = GameConfig.INTERACT_HALF_DEPTH;

			drawFloorQuad(-w, w, y, GameConfig.FLOOR_FAR_Z, GameConfig.FLOOR_NEAR_Z, GameConfig.FLOOR_COLOR);
			drawFloorQuad(-w, w, y, GameConfig.PLAYER_Z + zone, GameConfig.PLAYER_Z - zone, GameConfig.INTERACT_ZONE_COLOR);
		}

		/** Fills the floor rectangle [x1, x2] x [nearZ, farZ] at height y. All corners are in front of the camera. */
		private function drawFloorQuad(x1: Number, x2: Number, y: Number, farZ: Number, nearZ: Number, color: uint): void {
			var g: Graphics = backgroundLayer.graphics;
			g.beginFill(color, 1);
			projectTo(x1, y, farZ, tmpPoint);  g.moveTo(tmpPoint.x, tmpPoint.y);
			projectTo(x2, y, farZ, tmpPoint);  g.lineTo(tmpPoint.x, tmpPoint.y);
			projectTo(x2, y, nearZ, tmpPoint); g.lineTo(tmpPoint.x, tmpPoint.y);
			projectTo(x1, y, nearZ, tmpPoint); g.lineTo(tmpPoint.x, tmpPoint.y);
			g.endFill();
		}

		/**
		 * Moves the player towards its target lane (exponential approach, frame-rate independent), advances the jump,
		 * then places and scales the hero sprite and draws its shadow line on the floor.
		 */
		private function updatePlayer(dt: Number): void {
			var targetX: Number = GameConfig.laneX(player.targetLane);
			playerPos.x += (targetX - playerPos.x) * (1 - Math.exp(-difficulty.playerSnapRate * dt / 1000));

			jumpOffset = 0;
			if (isJumping) {
				jumpPhase += JUMP_SPEED * dt / 1000;
				if (jumpPhase >= Math.PI) {
					isJumping = false;
					jumpPhase = 0;
				} else {
					jumpOffset = Math.sin(jumpPhase) * JUMP_HEIGHT;
				}
			}

			player.currentLane = GameConfig.laneAt(playerPos.x);

			projectTo(playerPos.x, playerPos.y + jumpOffset, playerPos.z, tmpPoint);
			player.x = tmpPoint.x;
			player.y = tmpPoint.y;

			var scale: Number = (GameConfig.PLAYER_WIDTH / PLAYER_SPRITE_SIZE) * camera.scaleAt(playerPos.z);
			player.scaleX = scale;
			player.scaleY = scale;

			var g: Graphics = shadowLayer.graphics;
			g.clear();
			g.lineStyle(1, GameConfig.PRIMARY_COLOR, SHADOW_ALPHA);
			projectTo(playerPos.x - GameConfig.PLAYER_WIDTH / 2, GameConfig.FLOOR_Y, playerPos.z, tmpPoint);
			g.moveTo(tmpPoint.x, tmpPoint.y);
			projectTo(playerPos.x + GameConfig.PLAYER_WIDTH / 2, GameConfig.FLOOR_Y, playerPos.z, tmpPoint);
			g.lineTo(tmpPoint.x, tmpPoint.y);
		}

		/** camera.project for loose coordinates, through a reused Vec3. */
		private function projectTo(x: Number, y: Number, z: Number, out: Point): Boolean {
			tmpVec.set(x, y, z);
			return camera.project(tmpVec, out);
		}

		private function playMusic(): void {
			startMusicAt(0, MUSIC_LOOPS);
		}

		private function pauseMusic(): void {
			// position is within the current loop (it resets to 0 at each loop start)
			musicPausedAt = musicChannel ? musicChannel.position : 0;
			stopMusic();
		}

		/**
		 * Sound.play(start, loops) restarts every loop at `start`, not at 0.
		 * So: play the rest of the track once, then return to the normal loop from the beginning.
		 */
		private function resumeMusic(): void {
			startMusicAt(musicPausedAt, 0);
			if (musicChannel) musicChannel.addEventListener(Event.SOUND_COMPLETE, onResumedMusicComplete);
		}

		private function onResumedMusicComplete(e: Event): void {
			playMusic();
		}

		private function startMusicAt(position: Number, loops: int): void {
			stopMusic();
			musicChannel = music.play(position, loops);
			if (musicChannel) musicChannel.soundTransform = new SoundTransform(MUSIC_VOLUME);
		}

		private function stopMusic(): void {
			if (musicChannel) {
				musicChannel.removeEventListener(Event.SOUND_COMPLETE, onResumedMusicComplete);
				musicChannel.stop();
				musicChannel = null;
			}
		}

		/** Removes everything the game added; the end frames are shown over an empty stage. */
		private function clearUp(): void {
			for each (var octa: Octahedron in projectiles) {
				octa.graphics.clear();
				worldLayer.removeChild(octa);
			}
			projectiles.length = 0;
			wave.length = 0;

			if (worldLayer.contains(player)) worldLayer.removeChild(player);
			bakedEffects.hide();
			if (bakedEffects.display.parent) bakedEffects.display.parent.removeChild(bakedEffects.display);
			shadowLayer.graphics.clear();
			backgroundLayer.graphics.clear();

			removeEventListener(Event.ENTER_FRAME, gameLoop);
			stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyPressed);
			stopMusic();
		}
	}
}
