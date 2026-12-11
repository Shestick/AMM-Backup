package game {

	import engine.Vec3;

	import world.GridMap;
	import world.MapMarker;

	/**
	 * Level 1 rules: a straight corridor (running north), the Warden at its far end firing waves down it.
	 * All numbers come from the level file's "warden" block.
	 *
	 * - Every `period` s a wave leaves the Warden: one projectile per lane with `spawnChance`, all at `speed` towards
	 *   the south. Every non-empty wave has a green one (sometimes two), so there is always a way through: lanes are
	 *   one cell (300) apart and a projectile blocks HIT_REACH = 160 to each side, so two neighbours leave no gap.
	 * - The wave's motion depends on how close the player is to the Warden (`stages`): the original difficulty stages.
	 * - Within `quietDistance` the Warden stops; within `completeDistance` the level is complete (the fist finale
	 *   comes next).
	 * Spawn period vs. walking: waves are speed * period apart; walking towards them at v_player the player meets
	 * one every period * speed / (speed + v_player) s (1.5 s with the starting values), see PROJECT_NOTES.
	 */
	public class WardenCorridor {

		/** Horizontal distance between the player's and a projectile's centres that counts as touching. */
		public static const HIT_REACH: Number = 160;
		private static const CHARGE_TIME: Number = 400; // ms the Warden shows "charge" before a wave

		public var warden: Warden = new Warden();
		/** Hurting hits taken this frame and in total (since the last reset). */
		public var hitsThisFrame: int = 0;
		public var hitsTotal: int = 0;
		public var greensTouched: int = 0;

		private var map: GridMap;
		private var pool: ProjectilePool;
		private var palette: WavePalette = new WavePalette();

		private var period: Number;     // ms
		private var speed: Number;
		private var lanes: int;
		private var height: Number;
		private var spawnChance: Number;
		private var secondGreenChance: Number;
		private var quietDistance: Number;
		private var completeDistance: Number;
		private var stageDistances: Array = [];
		private var stageMotions: Array = [];

		private var laneLeft: Number;   // x of the corridor's west edge
		private var laneWidth: Number;
		private var timer: Number = 0;
		private var completed: Boolean = false;
		private var wave: Vector.<Projectile> = new Vector.<Projectile>();

		public function WardenCorridor(map: GridMap, rules: Object, pool: ProjectilePool) {
			this.map = map;
			this.pool = pool;
			period = number(rules, "period") * 1000;
			speed = number(rules, "speed");
			lanes = int(number(rules, "lanes"));
			height = number(rules, "height");
			spawnChance = number(rules, "spawnChance");
			secondGreenChance = number(rules, "secondGreenChance");
			quietDistance = number(rules, "quietDistance");
			completeDistance = number(rules, "completeDistance");
			for each (var stage: Object in rules.stages) {
				stageDistances.push(number(stage, "distance"));
				stageMotions.push(motionByName(stage.motion));
			}

			var mark: MapMarker = null;
			for each (var m: MapMarker in map.markers) if (m.kind == "warden") mark = m;
			if (!mark) throw new Error("Level 1 needs a Warden marker");
			// Corridor = every column except the outer walls; the Warden stands in its middle.
			laneLeft = map.cellMinX(1);
			laneWidth = (map.cols - 2) * map.cellSize / lanes;
			warden.position.set(map.cols * map.cellSize / 2, 0, mark.z);
		}

		public function reset(): void {
			timer = 0;
			completed = false;
			hitsThisFrame = 0;
			hitsTotal = 0;
			greensTouched = 0;
			palette.reset();
			warden.setState(Warden.IDLE);
		}

		public function distanceTo(player: Vec3): Number {
			return warden.position.z - player.z;
		}

		/** The player has reached the Warden. */
		public function get isComplete(): Boolean {
			return completed;
		}

		public function update(dt: Number, player: Vec3): void {
			var d: Number = distanceTo(player);
			completed = d < completeDistance;
			hitsThisFrame = 0;

			if (d > quietDistance) {
				timer += dt;
				warden.setState(timer > period - CHARGE_TIME ? Warden.CHARGE : Warden.IDLE);
				if (timer >= period) {
					timer -= period;
					spawnWave(motionAt(d));
				}
			} else {
				warden.setState(Warden.IDLE);
			}
			checkHits(player);
		}

		private function spawnWave(motion: int): void {
			var color: uint = palette.next();
			var z: Number = warden.position.z - map.cellSize; // just in front of the Warden
			wave.length = 0;
			for (var lane: int = 0; lane < lanes; lane++) {
				if (Math.random() >= spawnChance) continue;
				var p: Projectile = pool.spawn();
				p.reset(laneLeft + (lane + 0.5) * laneWidth, height, z, 0, 0, -speed, color, motion);
				wave.push(p);
			}
			if (wave.length == 0) return;
			wave[int(Math.random() * wave.length)].makeGreen();
			if (wave.length > 1 && Math.random() < secondGreenChance) wave[int(Math.random() * wave.length)].makeGreen();
		}

		/** Horizontal circle test: the player is a vertical cylinder, projectiles fly at chest height. */
		private function checkHits(player: Vec3): void {
			var list: Vector.<Projectile> = pool.active;
			for (var i: int = 0; i < list.length; i++) {
				var p: Projectile = list[i];
				if (p.isHit) continue;
				var dx: Number = p.position.x - player.x;
				var dz: Number = p.position.z - player.z;
				if (dx * dx + dz * dz > HIT_REACH * HIT_REACH) continue;
				p.hit();
				if (p.isGreen) {
					greensTouched++;
				} else {
					hitsThisFrame++;
					hitsTotal++;
				}
			}
		}

		/** The last stage whose distance the player is already within. */
		private function motionAt(d: Number): int {
			var motion: int = Projectile.MOTION_PLAIN;
			for (var i: int = 0; i < stageDistances.length; i++) if (d < stageDistances[i]) motion = stageMotions[i];
			return motion;
		}

		private static function motionByName(name: String): int {
			switch (name) {
				case "plain": return Projectile.MOTION_PLAIN;
				case "wave": return Projectile.MOTION_WAVE;
				case "spin": return Projectile.MOTION_SPIN;
				case "tumble": return Projectile.MOTION_TUMBLE;
			}
			throw new Error("Unknown motion '" + name + "' (plain, wave, spin, tumble)");
		}

		private static function number(o: Object, key: String): Number {
			var v: * = o[key];
			if (!(v is Number)) throw new Error("warden." + key + " must be a number");
			return v;
		}
	}
}
