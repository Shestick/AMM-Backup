package {

	import flash.display.Graphics;
	import flash.geom.Point;

	/**
	 * The player as a game entity: lane movement, jump, hit-zone centre, and drawing (hero sprite + floor shadow).
	 * The sprite (Hero) is only the view.
	 */
	public class Player {

		private static const SPRITE_SIZE: Number = 650; // px, every frame of the hero symbol is normalized to this
		private static const JUMP_SPEED: Number = 8.4;  // jump phase, rad/s (was 0.35 rad per frame at 24 fps)
		private static const JUMP_HEIGHT: Number = 80;
		private static const SHADOW_ALPHA: Number = 0.75;

		public var sprite: Hero = new Hero();

		/** Position on the ground track (without the jump). */
		private var position: Vec3 = new Vec3(GameConfig.laneX(0), GameConfig.PLAYER_Y, GameConfig.PLAYER_Z);
		private var targetLane: int;
		private var currentLane: int; // lane the player is visually in (nearest to position.x)

		private var isJumping: Boolean;
		private var jumpPhase: Number;
		private var jumpOffset: Number;

		private var camera: Camera;
		private var shadow: Graphics;
		private var tmpPoint: Point = new Point();

		public function Player(camera: Camera, shadow: Graphics) {
			this.camera = camera;
			this.shadow = shadow;
			reset();
		}

		public function reset(): void {
			position.x = GameConfig.laneX(0);
			targetLane = 0;
			currentLane = 0;
			isJumping = false;
			jumpPhase = 0;
			jumpOffset = 0;
			sprite.reset();
		}

		// Hit-zone centre (centre of the sprite, including the jump).
		public function get x(): Number { return position.x; }
		public function get y(): Number { return position.y + jumpOffset; }
		public function get z(): Number { return position.z; }

		/** Steps one lane left; refused at the edge (both the current and the target lane must allow it). */
		public function moveLeft(): void {
			if (currentLane > 0 && targetLane > 0) targetLane--;
		}

		public function moveRight(): void {
			var last: int = GameConfig.LANE_COUNT - 1;
			if (currentLane < last && targetLane < last) targetLane++;
		}

		public function jump(): void {
			isJumping = true;
			jumpPhase = 0;
		}

		/** Exponential approach to the target lane at snapRate (1/s), frame-rate independent; advances the jump. */
		public function update(dt: Number, snapRate: Number): void {
			position.x += (GameConfig.laneX(targetLane) - position.x) * (1 - Math.exp(-snapRate * dt / 1000));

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

			currentLane = GameConfig.laneAt(position.x);
			sprite.showLane(currentLane);
		}

		/** Places and scales the sprite and draws the shadow line on the floor. */
		public function draw(): void {
			camera.projectXYZ(x, y, z, tmpPoint);
			sprite.x = tmpPoint.x;
			sprite.y = tmpPoint.y;

			var scale: Number = (GameConfig.PLAYER_WIDTH / SPRITE_SIZE) * camera.scaleAt(position.z);
			sprite.scaleX = scale;
			sprite.scaleY = scale;

			var halfWidth: Number = GameConfig.PLAYER_WIDTH / 2;
			shadow.clear();
			shadow.lineStyle(1, GameConfig.PRIMARY_COLOR, SHADOW_ALPHA);
			camera.projectXYZ(position.x - halfWidth, GameConfig.FLOOR_Y, position.z, tmpPoint);
			shadow.moveTo(tmpPoint.x, tmpPoint.y);
			camera.projectXYZ(position.x + halfWidth, GameConfig.FLOOR_Y, position.z, tmpPoint);
			shadow.lineTo(tmpPoint.x, tmpPoint.y);
		}
	}
}
