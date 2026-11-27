package {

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

		// Player
		private static const PLAYER_WIDTH: Number = 200;       // world units
		private static const PLAYER_SPRITE_SIZE: Number = 650; // px, size of the hero artwork
		private static const JUMP_SPEED: Number = 0.35;        // jump phase (rad) per frame
		private static const JUMP_HEIGHT: Number = 80;
		private static const SHADOW_ALPHA: Number = 0.75;

		private static const MUSIC_VOLUME: Number = 0.25;
		private static const MUSIC_LOOPS: int = 9999;

		// Effects symbol frames
		private static const EFFECT_BONUS_LIFE: int = 2;
		private static const EFFECT_LOST_LIFE: int = 3;

		private var camera: Camera = new Camera(new Vec3(0, 0, GameConfig.CAMERA_Z), GameConfig.CAMERA_FOCAL,
			GameConfig.CAMERA_NEAR, GameConfig.GAME_WIDTH, GameConfig.GAME_HEIGHT);
		private var tmpVec: Vec3 = new Vec3();
		private var tmpPoint: Point = new Point();

		private var gameMode: String = MODE_START;
		private var score: int;
		private var lives: int;
		private var lastTime: int;
		private var timeSinceLastSpawn: Number;

		private var difficulty: DifficultyManager = new DifficultyManager();
		private var palette: WavePalette = new WavePalette();

		// Draw order back to front: floor, projectiles in front of the player, player, projectiles that passed the player.
		private var backgroundLayer: Sprite = new Sprite();
		private var projectileLayer: Sprite = new Sprite();
		private var playerLayer: Sprite = new Sprite();
		private var passedProjectileLayer: Sprite = new Sprite();

		private var projectiles: Array = [];       // z >= PLAYER_Z, in projectileLayer
		private var passedProjectiles: Array = []; // z < PLAYER_Z, in passedProjectileLayer

		private var player: Hero = new Hero();
		private var playerPos: Vec3 = new Vec3(GameConfig.laneX(0), GameConfig.PLAYER_Y, GameConfig.PLAYER_Z);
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

			addChild(backgroundLayer);
			addChild(projectileLayer);
			addChild(playerLayer);
			addChild(passedProjectileLayer);

			playerLayer.addChild(player);
			updatePlayer();
			updateHud();
			drawFloor();
		}

		private function gameLoop(e: Event): void {
			if (lastTime == 0) lastTime = getTimer();
			var dt: int = getTimer() - lastTime;
			lastTime += dt;

			if (gameMode != MODE_PLAY) return;

			playerPos.x += (GameConfig.laneX(player.targetLane) - playerPos.x) * difficulty.playerSpeed;
			updatePlayer();

			timeSinceLastSpawn += dt;
			if (timeSinceLastSpawn >= difficulty.spawnInterval) {
				spawnWave();
				timeSinceLastSpawn = 0;
			}

			updateProjectiles(dt);
			updatePassedProjectiles(dt);
		}

		private function updateProjectiles(dt: int): void {
			for (var i: int = projectiles.length - 1; i >= 0; i--) {
				// A collision inside update() can end the game and empty the arrays mid-loop (fixed in step 4).
				if (!projectiles[i]) break;
				var octa: Octahedron = projectiles[i];

				if (octa.location.z > GameConfig.FADE_IN_END_Z) {
					var t: Number = (octa.location.z - GameConfig.SPAWN_Z) / (GameConfig.FADE_IN_END_Z - GameConfig.SPAWN_Z);
					octa.alpha = Math.max(0, Math.min(1, t));
				}

				if (octa.location.z < GameConfig.PLAYER_Z) {
					// Passed the player: move it to the layer drawn over the player. Skips this frame's update.
					passedProjectiles.push(octa);
					passedProjectileLayer.addChild(octa);
					octa.graphics.clear();
					projectiles.removeAt(i);
				} else {
					octa.update(dt);
					if (gameMode != MODE_PLAY) return;
				}
			}
		}

		private function updatePassedProjectiles(dt: int): void {
			for (var i: int = passedProjectiles.length - 1; i >= 0; i--) {
				if (!passedProjectiles[i]) break;
				var octa: Octahedron = passedProjectiles[i];

				// Fade out between the player and the camera.
				octa.alpha = (octa.location.z - GameConfig.DESPAWN_Z) / (GameConfig.PLAYER_Z - GameConfig.DESPAWN_Z);

				if (octa.location.z < GameConfig.DESPAWN_Z) {
					octa.graphics.clear();
					passedProjectileLayer.removeChild(octa);
					passedProjectiles.removeAt(i);
				} else {
					octa.update(dt);
				}
			}
		}

		/** Spawns one projectile per lane with SPAWN_CHANCE; one (sometimes two) of the wave are breakable. */
		private function spawnWave(): void {
			var color: uint = palette.next();
			var spawned: int = 0;

			for (var lane: int = 0; lane < GameConfig.LANE_COUNT; lane++) {
				if (Math.random() >= SPAWN_CHANCE) continue;

				var start: Vec3 = new Vec3(GameConfig.laneX(lane), GameConfig.SPAWN_Y, GameConfig.SPAWN_Z);
				var octa: Octahedron = new Octahedron(camera, difficulty, start, color);
				octa.addEventListener(Octahedron.IN_INTERACT_ZONE, onProjectileInInteractZone);
				projectiles.push(octa);
				projectileLayer.addChild(octa);
				spawned++;
			}

			if (spawned > 0) {
				randomFromWave(spawned).setBreakable();
				if (spawned > 1 && Math.random() < SECOND_BREAKABLE_CHANCE) {
					randomFromWave(spawned).setBreakable(); // may pick the same one again
				}
			}

			// Far projectiles first, so nearer ones are drawn on top.
			projectiles.sortOn("depth", Array.NUMERIC | Array.DESCENDING);
			for (var i: int = 0; i < projectiles.length; i++) {
				projectileLayer.setChildIndex(projectiles[i], i);
			}
		}

		/** A random projectile among the last `waveSize` spawned. */
		private function randomFromWave(waveSize: int): Octahedron {
			return projectiles[projectiles.length - waveSize + Math.floor(Math.random() * waveSize)];
		}

		private function onProjectileInInteractZone(e: Event): void {
			var octa: Octahedron = e.target as Octahedron;
			if (!player.hitTestObject(octa)) return;

			octa.removeEventListener(Octahedron.IN_INTERACT_ZONE, onProjectileInInteractZone);
			octa.hit();

			if (octa.isBreakable) {
				onGoodHit();
			} else {
				onBadHit();
			}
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

			if (score == WIN_SCORE) endGame(true);
		}

		private function onBadHit(): void {
			lives--;
			playEffect(EFFECT_LOST_LIFE);
			updateHud();

			if (lives == 0) endGame(score >= MIN_SCORE_TO_WIN);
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

		private function playEffect(frame: int): void {
			if (effects) effects.gotoAndStop(frame);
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

		/** Places and scales the hero sprite (with jump offset) and draws its shadow line on the floor. */
		private function updatePlayer(): void {
			var jumpOffset: Number = 0;

			if (isJumping) {
				jumpPhase += JUMP_SPEED;
				jumpOffset = Math.sin(jumpPhase) * JUMP_HEIGHT;
				if (jumpPhase >= Math.PI) {
					isJumping = false;
					jumpPhase = 0;
				}
			}

			player.currentLane = GameConfig.laneAt(playerPos.x);

			projectTo(playerPos.x, playerPos.y + jumpOffset, playerPos.z, tmpPoint);
			player.x = tmpPoint.x;
			player.y = tmpPoint.y;

			var scale: Number = (PLAYER_WIDTH / PLAYER_SPRITE_SIZE) * camera.scaleAt(playerPos.z);
			player.scaleX = scale;
			player.scaleY = scale;

			var g: Graphics = playerLayer.graphics;
			g.clear();
			g.lineStyle(1, GameConfig.PRIMARY_COLOR, SHADOW_ALPHA);
			projectTo(playerPos.x - PLAYER_WIDTH / 2, GameConfig.FLOOR_Y, playerPos.z, tmpPoint);
			g.moveTo(tmpPoint.x, tmpPoint.y);
			projectTo(playerPos.x + PLAYER_WIDTH / 2, GameConfig.FLOOR_Y, playerPos.z, tmpPoint);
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
			removeProjectiles(projectiles, projectileLayer);
			removeProjectiles(passedProjectiles, passedProjectileLayer);

			if (playerLayer.contains(player)) playerLayer.removeChild(player);
			playerLayer.graphics.clear();
			backgroundLayer.graphics.clear();

			removeEventListener(Event.ENTER_FRAME, gameLoop);
			stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyPressed);
			stopMusic();
		}

		private function removeProjectiles(list: Array, layer: Sprite): void {
			for each (var octa: Octahedron in list) {
				octa.removeEventListener(Octahedron.IN_INTERACT_ZONE, onProjectileInInteractZone);
				octa.graphics.clear();
				if (layer.contains(octa)) layer.removeChild(octa);
			}
			list.length = 0;
		}
	}
}
