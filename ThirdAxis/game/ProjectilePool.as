package game {

	import engine.Camera;

	import flash.display.Graphics;

	import world.GridMap;

	/**
	 * Every enemy projectile: a pool of Projectile objects (no allocation or GC spikes during play), per-frame update,
	 * removal, and drawing far to near into one Graphics.
	 * A projectile is removed when its hit reaction ends or when its centre enters a solid cell (it breaks on walls).
	 * Steps stay far below a cell (1800 units/s * 50 ms = 90 < 300), so a wall cannot be skipped.
	 */
	public class ProjectilePool {

		private static const INITIAL_SIZE: int = 60;
		private static const GROW_STEP: int = 10;

		/** Live projectiles; after draw() sorted far to near. Read-only for callers. */
		public var active: Vector.<Projectile> = new Vector.<Projectile>();
		private var free: Vector.<Projectile> = new Vector.<Projectile>();
		private var size: int = 0;

		public function ProjectilePool() {
			grow(INITIAL_SIZE);
		}

		/** A reset-ready projectile, already in the active list. */
		public function spawn(): Projectile {
			if (free.length == 0) {
				grow(GROW_STEP);
				trace("[pool] grown to " + size + " projectiles");
			}
			var p: Projectile = free.pop();
			active.push(p);
			return p;
		}

		public function clear(): void {
			while (active.length > 0) free.push(active.pop());
		}

		public function update(dt: Number, map: GridMap): void {
			for (var i: int = active.length - 1; i >= 0; i--) {
				var p: Projectile = active[i];
				p.update(dt);
				if (p.finished || map.isSolid(map.colAt(p.position.x), map.rowAt(p.position.z))) {
					active.removeAt(i);
					free.push(p);
				}
			}
		}

		/**
		 * Draws far to near. Depths come from the previous frame's draw, so the list is nearly sorted and the
		 * insertion sort is ~O(n); one frame of slightly wrong order between two crossing projectiles is invisible.
		 */
		public function draw(g: Graphics, camera: Camera): void {
			for (var i: int = 1; i < active.length; i++) {
				var item: Projectile = active[i];
				var j: int = i - 1;
				while (j >= 0 && active[j].depth < item.depth) {
					active[j + 1] = active[j];
					j--;
				}
				active[j + 1] = item;
			}
			for (i = 0; i < active.length; i++) active[i].draw(g, camera);
		}

		private function grow(count: int): void {
			for (var i: int = 0; i < count; i++) free.push(new Projectile());
			size += count;
		}
	}
}
