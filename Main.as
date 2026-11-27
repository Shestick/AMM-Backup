package {

	import flash.display.*;
	import flash.events.*;
	import flash.text.*;
	import flash.utils.*;
	import flash.ui.Keyboard;
	import flash.geom.Point;

	import flash.media.Sound;
	import flash.media.SoundChannel;
	import flash.media.SoundTransform;

	public class Main extends MovieClip {

		private var gameMode: String = "start";
		private var scoreWin: int = 1000;
		private var playerScore: int;
		private var playerLives: int;
		private var lastTime: Number;
		private var timeSinceLastSpawn: Number;
		private var spawnInterval: Number;

		private var projectileArray: Array = new Array();
		private var projectileArray2: Array = new Array();

		private var backgroundLayer: Sprite = new Sprite();
		private var projectileLayer: Sprite = new Sprite();
		private var playerLayer: Sprite = new Sprite();
		private var projectileLayer2: Sprite = new Sprite();
		private var uiLayer: Sprite = new Sprite();

		private var timeDiff: int;
		private var settings: GameSettings = new GameSettings();
		private var difficulty: DifficultyManager = new DifficultyManager();

		private var spawnZ: Number = 35.0;
		private var lineWidth: int = 300;

		private var zeroVec: Vec3 = new Vec3(0, 0, 0);
		private var spawnPoints: Array = [
			new Vec3(-lineWidth * 3 / 2, -lineWidth / 2, spawnZ), new Vec3(-lineWidth / 2, -lineWidth / 2, spawnZ),
			new Vec3(lineWidth / 2, -lineWidth / 2, spawnZ), new Vec3(lineWidth * 3 / 2, -lineWidth / 2, spawnZ)
		];
		private var playerPositions: Array = [
			new Vec3(-lineWidth * 3 / 2, -lineWidth * 2 / 3, settings.screenDistance), new Vec3(-lineWidth / 2, -lineWidth * 2 / 3, settings.screenDistance),
			new Vec3(lineWidth / 2, -lineWidth * 2 / 3, settings.screenDistance), new Vec3(lineWidth * 3 / 2, -lineWidth * 2 / 3, settings.screenDistance)
		];

		private var currentPlayerPos: Vec3 = playerPositions[0].clone();
		private var targetPlayerPos: Vec3 = playerPositions[0].clone();
		private var desiredPlayerWidth: int = 200;
		private var playerMovieSize: int = 650;

		private var player: MovieClip = new Hero();
		private var playerSpeed: Number;
		private var isJumping: Boolean = false;
		private var jumpProgress: Number = 0;
		private var jumpSpeed: Number = 0.35;
		private var maxJumpHeight: Number = 80;

		private var bgMusic: Sound = new MusicTrack();
		private var musicChannel: SoundChannel;
		private var volume: SoundTransform = new SoundTransform();
		
		private var edgeModifiedColor: uint;


		public function startGame() {
			stopMusicTrack();
			playMusicTrack();
			if (stage) {
				stage.focus = stage;
			}
			this.addEventListener(Event.ENTER_FRAME, gameLoop);
			stage.addEventListener(KeyboardEvent.KEY_DOWN, onKeyPressed);

			gameMode = "play";
			difficulty.currentLevel = 0;
			playerScore = 0;
			playerLives = 3;
			lastTime = 0;
			timeSinceLastSpawn = 0;
			/*spawnInterval = difficulty.currentSpawnInterval;*/

			currentPlayerPos = playerPositions[0].clone();
			targetPlayerPos = playerPositions[0].clone()
			player._currentLane = 0;
			player.targetLane = 0;
			isJumping = false;
			jumpProgress = 0;

			addChild(backgroundLayer);
			addChild(projectileLayer);
			addChild(playerLayer);
			addChild(projectileLayer2);

			spawnPlayer();
			txt_lives.text = String(playerLives);
			drawScene();
		}

		public function gameLoop(event: Event) {

			// get time difference
			if (lastTime == 0) lastTime = getTimer();
			var timeDiff: int = getTimer() - lastTime;
			lastTime += timeDiff;

			// only perform tasks if in play mode
			if (gameMode == "play") {
				playerSpeed = difficulty.currentPlayerSpeed;
				currentPlayerPos.x += (targetPlayerPos.x - currentPlayerPos.x) * playerSpeed;
				/*trace(currentPlayerPos.x);*/

				updatePlayer();

				timeSinceLastSpawn += timeDiff; //spawn intervals inside "play" mode to work with pause-debug
				spawnInterval = difficulty.currentSpawnInterval;
				if (timeSinceLastSpawn >= spawnInterval) {
					onSpawnTick();
					/*trace(spawnInterval);*/
					timeSinceLastSpawn = 0;
				}

				for (var i: int = projectileArray.length - 1; i >= 0; i--) {
					if (!projectileArray[i]) break;
					if (projectileArray[i].location.z > spawnZ * 0.8) { //spawn fade-in(redo with eventlisteners?)

						var rawAlpha: Number = (projectileArray[i].location.z - spawnZ) / (spawnZ * 0.8 - spawnZ);

						projectileArray[i].alpha = Math.max(0, Math.min(1, rawAlpha));
					}

					if (projectileArray[i].location.z < settings.screenDistance) { //move to second array behind the player
						projectileArray2.push(projectileArray[i]);
						projectileLayer2.addChild(projectileArray[i]);
						projectileArray[i].graphics.clear();
						projectileArray.removeAt(i)
					} else {
						projectileArray[i].projectileUpdate(timeDiff);
						if (gameMode != "play") return;
					}
				}

				for (var j: int = projectileArray2.length - 1; j >= 0; j--) {
					if (!projectileArray2[j]) break;
					projectileArray2[j].alpha = ((projectileArray2[j].location.z - 1) / (settings.screenDistance - 1)); //fade-out

					if (projectileArray2[j].location.z < 1) { //despawn
						projectileArray2[j].graphics.clear();
						projectileLayer2.removeChild(projectileArray2[j]);
						projectileArray2.removeAt(j)
					} else {
						projectileArray2[j].projectileUpdate(timeDiff);
					}
				}
				/*trace("!");*/
			}
		}

		private function onSpawnTick() {
			edgeModifiedColor = ProjectUtils.UINTrandomize(settings.primaryColor)
/*			trace(edgeModifiedColor);*/
			var spawnedAmount: int = 0;
			for (var i: int = 0; i < 4; i++) {
				if (Math.random() < 0.9) {
					var projectile: Octahedron = new Octahedron(settings, difficulty, spawnPoints[i], edgeModifiedColor);
					projectileArray.push(projectile);
					projectileLayer.addChild(projectile);
					projectile.addEventListener("inInteractZone", checkPlayerCollision);

					spawnedAmount += 1;
				}
			}
			if (spawnedAmount > 0) {
				projectileArray[projectileArray.length - spawnedAmount + (Math.floor(Math.random() * spawnedAmount))].setBreakable();
			}
			if ((spawnedAmount > 1) && (Math.random() > 0.8)) {
				projectileArray[projectileArray.length - spawnedAmount + (Math.floor(Math.random() * spawnedAmount))].setBreakable();
			}

			projectileArray.sortOn("depth", Array.NUMERIC | Array.DESCENDING); //reindex the array to get a proper layer arrangement
			for (var j: int = 0; j < projectileArray.length; j++) {
				projectileLayer.setChildIndex(projectileArray[j], j);
			}
			/*			trace(projectileArray);*/

		}

		private function checkPlayerCollision(e: Event): void {
			var octa: Octahedron = e.target as Octahedron;

			if (player.hitTestObject(octa)) {

				/*trace("Hit!");*/

				octa.removeEventListener("inInteractZone", checkPlayerCollision);
				octa.Collided = true;
				if (octa.isBreakable) {
					isJumping = true;
					jumpProgress = 0;
					playerScore += 1;
					difficulty.updateScore(playerScore);
					if (txt_score) txt_score.text = String(playerScore);
					if (playerScore % 10 == 0) {
						playerLives += 1;
						if (txt_lives) txt_lives.text = String(playerLives);
						if (effects) effects.gotoAndStop(2);
					}
					if (playerScore == scoreWin) {
						gameMode = "finish";
						clearUp();
						gotoAndStop("win");
						if (txt_lives) txt_lives.text = String(playerLives);
						if (txt_score) txt_score.text = String(playerScore);
					}
				} else {
					playerLives -= 1;
					if (txt_lives) txt_lives.text = String(playerLives);
					if (effects) effects.gotoAndStop(3);
					octa.incorrectCollision();
					if ((playerLives == 0) && (playerScore < 70)) {
						gameMode = "finish";
						clearUp();
						gotoAndStop("fail");
						if (txt_score) txt_score.text = String(playerScore);
					} else if ((playerLives == 0) && (playerScore >= 70)) {
						gameMode = "finish";
						clearUp();
						gotoAndStop("win");
						if (txt_lives) txt_lives.text = String(playerLives);
						if (txt_score) txt_score.text = String(playerScore);
					}
				}
			}
		}

		private function onKeyPressed(e: KeyboardEvent): void {
			if (e.keyCode == Keyboard.SPACE) {
				gameMode = (gameMode == "play") ? "debug" : "play";
			}

			if (gameMode != "play") return; // don't move until in play mode

			else if (e.keyCode == 37) {
				player.moveLeft();
				targetPlayerPos = playerPositions[player.targetLane];
			} else if (e.keyCode == 39) {
				player.moveRight();
				targetPlayerPos = playerPositions[player.targetLane];
			}
		}

		private function drawScene(): void {
			var floorLeftFar: Vec3 = new Vec3(-settings.floorX, settings.floorY, 100);
			var floorRightFar: Vec3 = new Vec3(settings.floorX, settings.floorY, 100);
			var floorRightClose: Vec3 = new Vec3(settings.floorX, settings.floorY, -(settings.screenDistance - 1));
			var floorLeftClose: Vec3 = new Vec3(-settings.floorX, settings.floorY, -(settings.screenDistance - 1));

			var interactLeftFar: Vec3 = new Vec3(-settings.floorX, settings.floorY, settings.screenDistance + 1);
			var interactRightFar: Vec3 = new Vec3(settings.floorX, settings.floorY, settings.screenDistance + 1);
			var interactRightClose: Vec3 = new Vec3(settings.floorX, settings.floorY, settings.screenDistance - 1);
			var interactLeftClose: Vec3 = new Vec3(-settings.floorX, settings.floorY, settings.screenDistance - 1);
			/*var tmp = new Vec3(0, 0, 0);*/

			var p1: Point = ProjectUtils.toScreen(zeroVec, floorLeftFar, 1, 1, settings);
			var p2: Point = ProjectUtils.toScreen(zeroVec, floorRightFar, 1, 1, settings);
			var p3: Point = ProjectUtils.toScreen(zeroVec, floorRightClose, 1, 1, settings);
			var p4: Point = ProjectUtils.toScreen(zeroVec, floorLeftClose, 1, 1, settings);

			backgroundLayer.graphics.beginFill(0xDDDDDD, 1.0);
			backgroundLayer.graphics.moveTo(p1.x, p1.y);
			backgroundLayer.graphics.lineTo(p2.x, p2.y);
			backgroundLayer.graphics.lineTo(p3.x, p3.y);
			backgroundLayer.graphics.lineTo(p4.x, p4.y);
			backgroundLayer.graphics.lineTo(p1.x, p1.y);
			backgroundLayer.graphics.endFill();

			p1 = ProjectUtils.toScreen(zeroVec, interactLeftFar, 1, 1, settings);
			p2 = ProjectUtils.toScreen(zeroVec, interactRightFar, 1, 1, settings);
			p3 = ProjectUtils.toScreen(zeroVec, interactRightClose, 1, 1, settings);
			p4 = ProjectUtils.toScreen(zeroVec, interactLeftClose, 1, 1, settings);

			backgroundLayer.graphics.beginFill(0x00DD00, 1.0);
			backgroundLayer.graphics.moveTo(p1.x, p1.y);
			backgroundLayer.graphics.lineTo(p2.x, p2.y);
			backgroundLayer.graphics.lineTo(p3.x, p3.y);
			backgroundLayer.graphics.lineTo(p4.x, p4.y);
			backgroundLayer.graphics.lineTo(p1.x, p1.y);
			backgroundLayer.graphics.endFill();
		}

		private function spawnPlayer(): void {
			playerLayer.addChild(player);
			player.gotoAndStop(0);
			updatePlayer();
		}

		private function updatePlayer() {
			var jumpOffsetY: Number = 0;
			var playerPosJumpAccounted: Vec3 = currentPlayerPos.clone();

			if (isJumping) {
				jumpProgress += jumpSpeed;

				jumpOffsetY = Math.sin(jumpProgress) * maxJumpHeight;
				playerPosJumpAccounted.y = currentPlayerPos.y + jumpOffsetY;

				if (jumpProgress >= Math.PI) {
					isJumping = false;
					jumpProgress = 0;
					jumpOffsetY = 0;
				}
			}

			player.currentLane = Math.round((currentPlayerPos.x / lineWidth) + 1.5);
			/*trace(player.currentLane);*/
			/*trace(currentPlayerPos.x, currentPlayerPos.y, currentPlayerPos.z);*/
			var currentProjectedPlayerPos: Point = ProjectUtils.toScreen(zeroVec, playerPosJumpAccounted, 1, 1, settings);

			player.x = currentProjectedPlayerPos.x;
			player.y = currentProjectedPlayerPos.y;
			/*trace(currentProjectedPlayerPos.x, currentProjectedPlayerPos.y);*/

			var playerScale: Number = (desiredPlayerWidth / playerMovieSize) * settings.focalModifier / (currentPlayerPos.z + settings.screenDistance);

			player.scaleX = playerScale;
			player.scaleY = playerScale;
			/*trace(playerMovieSize*playerScale, playerScale);*/

			var shadowPoint1: Vec3 = new Vec3(currentPlayerPos.x - desiredPlayerWidth / 2, settings.floorY, settings.screenDistance);
			var shadowPoint2: Vec3 = new Vec3(currentPlayerPos.x + desiredPlayerWidth / 2, settings.floorY, settings.screenDistance);
			var shadowProjectedPoint1: Point = ProjectUtils.toScreen(zeroVec, shadowPoint1, 1, 1, settings);
			var shadowProjectedPoint2: Point = ProjectUtils.toScreen(zeroVec, shadowPoint2, 1, 1, settings);
			/*trace(shadowProjectedPoint1.x, shadowProjectedPoint2.x);*/

			playerLayer.graphics.clear();
			playerLayer.graphics.lineStyle(1, settings.primaryColor, 0.75);
			playerLayer.graphics.moveTo(shadowProjectedPoint1.x, shadowProjectedPoint1.y);
			playerLayer.graphics.lineTo(shadowProjectedPoint2.x, shadowProjectedPoint2.y);
		}

		private function playMusicTrack() {
			if (musicChannel) {
				musicChannel.stop();
			}
			musicChannel = bgMusic.play(0, 9999);
		
			if (musicChannel != null) {
				volume.volume = 0.25;
				musicChannel.soundTransform = volume;
			}
		}

		private function stopMusicTrack(): void {
			if (musicChannel) {
				musicChannel.stop();
				musicChannel = null;
			}
		}

		private function clearUp(): void {
			var i: int;

			for (i = projectileArray.length - 1; i >= 0; i--) {
				var octa1: Octahedron = projectileArray[i];
				octa1.removeEventListener("inInteractZone", checkPlayerCollision);
				octa1.graphics.clear();
				if (projectileLayer.contains(octa1)) {
					projectileLayer.removeChild(octa1);
				}
			}
			projectileArray.length = 0;

			for (i = projectileArray2.length - 1; i >= 0; i--) {
				var octa2: Octahedron = projectileArray2[i];
				octa2.removeEventListener("inInteractZone", checkPlayerCollision);
				octa2.graphics.clear();
				if (projectileLayer2.contains(octa2)) {
					projectileLayer2.removeChild(octa2);
				}
			}
			projectileArray2.length = 0;

			if (playerLayer.contains(player)) {
				playerLayer.removeChild(player);
			}

			playerLayer.graphics.clear();

			backgroundLayer.graphics.clear();

			this.removeEventListener(Event.ENTER_FRAME, gameLoop);
			stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyPressed);
			stopMusicTrack();
		}
	}
}