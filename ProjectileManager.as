package {

	import flash.display.Sprite;

	/**
	 * Owns every projectile: a pool of Octahedron objects, wave spawning, per-frame update, despawn,
	 * and the active list kept sorted by depth. Main reads `active` for collisions and draw order.
	 *
	 * Pool: INITIAL_POOL_SIZE objects are created up front. If a spawn finds the pool empty, it grows by
	 * POOL_GROW_STEP and logs the new size (use the log to tune INITIAL_POOL_SIZE). It never shrinks: an idle
	 * projectile costs a few KB, while shrinking would bring back the allocation and GC spikes the pool exists to avoid.
	 */
	public class ProjectileManager {

		private static const INITIAL_POOL_SIZE: int = 50;
		private static const POOL_GROW_STEP: int = 10;

		// Spawn rules
		private static const SPAWN_CHANCE: Number = 0.9; // per lane per wave
		private static const SECOND_BREAKABLE_CHANCE: Number = 0.2;

		/** Live projectiles, sorted by depth far to near (= draw order) after sortByDepth(). Read-only for callers. */
		public var active: Vector.<Octahedron> = new Vector.<Octahedron>();

		private var free: Vector.<Octahedron> = new Vector.<Octahedron>();
		private var poolSize: int = 0;
		private var wave: Vector.<Octahedron> = new Vector.<Octahedron>(); // scratch list for spawnWave

		private var camera: Camera;
		private var layer: Sprite;
		private var difficulty: DifficultyManager;
		private var palette: WavePalette = new WavePalette();

		public function ProjectileManager(camera: Camera, layer: Sprite, difficulty: DifficultyManager) {
			this.camera = camera;
			this.layer = layer;
			this.difficulty = difficulty;
			growPool(INITIAL_POOL_SIZE);
		}

		/** Returns every live projectile to the pool and restarts the palette. */
		public function reset(): void {
			while (active.length > 0) release(active.length - 1);
			wave.length = 0;
			palette.reset();
		}

		/** Spawns one projectile per lane with SPAWN_CHANCE; one (sometimes two) of the wave are breakable. */
		public function spawnWave(): void {
			var color: uint = palette.next();
			wave.length = 0;

			for (var lane: int = 0; lane < GameConfig.LANE_COUNT; lane++) {
				if (Math.random() >= SPAWN_CHANCE) continue;

				var octa: Octahedron = acquire();
				octa.reset(GameConfig.laneX(lane), GameConfig.SPAWN_Y, GameConfig.SPAWN_Z, color, difficulty);
				wave.push(octa);
				active.push(octa); // sortByDepth moves it to the far end of the list
				layer.addChild(octa);
			}

			if (wave.length > 0) {
				randomFromWave().setBreakable();
				if (wave.length > 1 && Math.random() < SECOND_BREAKABLE_CHANCE) {
					randomFromWave().setBreakable(); // may pick the same one again
				}
			}
		}

		/** Moves every projectile by dt ms and returns the ones past DESPAWN_Z to the pool. Does not draw (see render). */
		public function update(dt: Number): void {
			for (var i: int = active.length - 1; i >= 0; i--) {
				var octa: Octahedron = active[i];
				octa.update(dt);
				if (octa.location.z < GameConfig.DESPAWN_Z) release(i);
			}
		}

		/** Redraws every live projectile (also while paused, when the camera moves). */
		public function render(): void {
			for (var i: int = 0; i < active.length; i++) {
				active[i].render();
			}
		}

		/** Insertion sort by depth, far to near: the list is almost sorted from the previous frame, so ~O(n). */
		public function sortByDepth(): void {
			for (var i: int = 1; i < active.length; i++) {
				var item: Octahedron = active[i];
				var j: int = i - 1;
				while (j >= 0 && active[j].depth < item.depth) {
					active[j + 1] = active[j];
					j--;
				}
				active[j + 1] = item;
			}
		}

		private function acquire(): Octahedron {
			if (free.length == 0) {
				growPool(POOL_GROW_STEP);
				trace("[pool] grown to " + poolSize + " projectiles");
			}
			return free.pop();
		}

		private function release(index: int): void {
			var octa: Octahedron = active[index];
			active.removeAt(index);
			octa.graphics.clear();
			if (octa.parent) octa.parent.removeChild(octa);
			free.push(octa);
		}

		private function growPool(count: int): void {
			for (var i: int = 0; i < count; i++) {
				free.push(new Octahedron(camera));
			}
			poolSize += count;
		}

		private function randomFromWave(): Octahedron {
			return wave[int(Math.random() * wave.length)];
		}
	}
}
