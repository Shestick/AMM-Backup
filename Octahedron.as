package {

	import flash.display.Sprite;
	import flash.events.Event;
	import flash.geom.Point;

	/**
	 * Projectile: a wireframe truncated octahedron (24 vertices, 36 edges) with a floor shadow.
	 * Holds its own motion, rotation and drawing; Main drives it through update().
	 */
	public class Octahedron extends Sprite {

		/** Dispatched every update while the projectile is inside the player's collision window. */
		public static const IN_INTERACT_ZONE: String = "inInteractZone";

		private static const VERTEX_SIZE: Number = 3;
		private static const EDGE_THICKNESS: Number = 2;
		private static const SHADOW_THICKNESS: Number = 1;
		private static const SHADOW_ALPHA: Number = 0.2;

		private static const MODEL_SCALE: Number = 60;      // world units per model unit
		private static const SPEED_VARIANCE: Number = 0.05; // +-5% per projectile
		private static const WAVE_AMPLITUDE: Number = 25;   // world units
		private static const WAVE_SPEED: Number = 3;        // rad/s
		private static const SPIN_SPEED: Number = 2;        // rad/s, both rotation modes

		// Hit reaction. A hit projectile slows down, so it stays on screen HIT_LINGER times longer before it despawns.
		// Its scale follows the path from the hit point to DESPAWN_Z, not time: scale = MODEL_SCALE * ratio^progress.
		// So the size at despawn is always MODEL_SCALE * ratio, whatever the speed, level, frame rate or hit distance.
		private static const HIT_LINGER: Number = 1.5;
		private static const HIT_GROW_RATIO: Number = 6;     // breakable
		private static const HIT_SHRINK_RATIO: Number = 0.25; // wrong hit

		// Truncated octahedron: all permutations of (0, +-1, +-2).
		private static const MODEL_VERTICES: Array = [
			new Vec3(0, 1, 2), new Vec3(0, 1, -2), new Vec3(0, -1, 2), new Vec3(0, -1, -2),
			new Vec3(0, 2, 1), new Vec3(0, 2, -1), new Vec3(0, -2, 1), new Vec3(0, -2, -1),
			new Vec3(1, 0, 2), new Vec3(1, 0, -2), new Vec3(-1, 0, 2), new Vec3(-1, 0, -2),
			new Vec3(2, 0, 1), new Vec3(2, 0, -1), new Vec3(-2, 0, 1), new Vec3(-2, 0, -1),
			new Vec3(1, 2, 0), new Vec3(1, -2, 0), new Vec3(-1, 2, 0), new Vec3(-1, -2, 0),
			new Vec3(2, 1, 0), new Vec3(2, -1, 0), new Vec3(-2, 1, 0), new Vec3(-2, -1, 0)
		];

		// Pairs of vertex indices.
		private static const EDGES: Array = [
			0, 4, 0, 8, 0, 10, 1, 5, 1, 9, 1, 11,
			2, 6, 2, 8, 2, 10, 3, 7, 3, 9, 3, 11,
			4, 16, 4, 18, 5, 16, 5, 18, 6, 17, 6, 19,
			7, 17, 7, 19, 8, 12, 9, 13, 10, 14, 11, 15,
			12, 20, 12, 21, 13, 20, 13, 21, 14, 22, 14, 23,
			15, 22, 15, 23, 16, 20, 17, 21, 18, 22, 19, 23
		];

		public var location: Vec3;
		/** Sort key for draw order (= location.z). */
		public var depth: Number;
		public var isBreakable: Boolean = false;

		private var camera: Camera;
		private var collided: Boolean = false;
		private var baseY: Number;
		private var velocityZ: Number;
		private var edgeColor: uint;

		private var scale: Number = MODEL_SCALE;
		private var hitRatio: Number = 1;
		private var hitZ: Number;

		private var isWaving: Boolean;
		private var wavePhase: Number = Math.random() * Math.PI * 2;

		private var isRotating: Boolean;
		private var rotationAngle: Number = 0;

		private var isFreeRotating: Boolean;
		private var orientation: Quaternion = new Quaternion();
		private var rotationAxis: Vec3;

		// Per-vertex buffers, allocated once.
		private var rotatedVertices: Vector.<Vec3> = new Vector.<Vec3>(MODEL_VERTICES.length, true);
		private var screenPoints: Vector.<Point> = new Vector.<Point>(MODEL_VERTICES.length, true);
		private var pointVisible: Vector.<Boolean> = new Vector.<Boolean>(MODEL_VERTICES.length, true);
		private var worldVertex: Vec3 = new Vec3();

		public function Octahedron(camera: Camera, difficulty: DifficultyManager, start: Vec3, color: uint) {
			this.camera = camera;
			edgeColor = color;
			location = start.clone();
			depth = location.z;
			baseY = location.y;
			velocityZ = ProjectUtils.randomize(difficulty.projectileVelocityZ, SPEED_VARIANCE);
			isWaving = difficulty.isWaveEnabled;
			isRotating = difficulty.isRotating;
			isFreeRotating = difficulty.isFreeRotating;
			rotationAxis = new Vec3(Math.random() * 2 - 1, Math.random() * 2 - 1, Math.random() * 2 - 1);

			for (var i: int = 0; i < MODEL_VERTICES.length; i++) {
				rotatedVertices[i] = new Vec3();
				screenPoints[i] = new Point();
			}

			draw();
		}

		public function setBreakable(): void {
			isBreakable = true;
			edgeColor = GameConfig.SECONDARY_COLOR;
		}

		/** Called once when the player touches this projectile; starts the grow (good) or shrink (bad) animation. */
		public function hit(): void {
			collided = true;
			hitZ = location.z;
			velocityZ /= HIT_LINGER;
			if (isBreakable) {
				hitRatio = HIT_GROW_RATIO;
			} else {
				hitRatio = HIT_SHRINK_RATIO;
				edgeColor = GameConfig.TERTIARY_COLOR;
			}
		}

		/** Advances the simulation by dt milliseconds and redraws. */
		public function update(dt: int): void {
			location.z += dt * velocityZ / 1000;

			if (collided) {
				var progress: Number = (hitZ - location.z) / Math.max(1, hitZ - GameConfig.DESPAWN_Z);
				scale = MODEL_SCALE * Math.pow(hitRatio, Math.min(1, Math.max(0, progress)));
			}
			depth = location.z;

			if (isWaving) {
				wavePhase += dt * WAVE_SPEED / 1000;
				location.y = baseY + Math.sin(wavePhase) * WAVE_AMPLITUDE;
			}

			if (isRotating) {
				rotationAngle += dt * SPIN_SPEED / 1000;
			}

			if (isFreeRotating) {
				orientation.multiply(Quaternion.fromAxisAngle(rotationAxis, SPIN_SPEED * dt / 1000));
			}

			draw();

			if (Math.abs(location.z - GameConfig.PLAYER_Z) <= GameConfig.INTERACT_HALF_DEPTH) {
				dispatchEvent(new Event(IN_INTERACT_ZONE));
			}
		}

		private function draw(): void {
			graphics.clear();
			rotateVertices();
			drawMesh();
			drawShadow();
		}

		private function rotateVertices(): void {
			var cosA: Number = Math.cos(rotationAngle);
			var sinA: Number = Math.sin(rotationAngle);

			for (var i: int = 0; i < MODEL_VERTICES.length; i++) {
				var v: Vec3 = MODEL_VERTICES[i];
				var r: Vec3 = rotatedVertices[i];

				if (isFreeRotating) {
					orientation.rotateVec3(v, r);
				} else if (isRotating) {
					r.set(v.x * cosA - v.z * sinA, v.y, v.x * sinA + v.z * cosA); // around Y
				} else {
					r.set(v.x, v.y, v.z);
				}
			}
		}

		/** Projects rotated vertices placed at (cx, cy, cz); flattenY puts them all on the plane y = cy. */
		private function projectVertices(cx: Number, cy: Number, cz: Number, flattenY: Boolean): void {
			for (var i: int = 0; i < rotatedVertices.length; i++) {
				var r: Vec3 = rotatedVertices[i];
				worldVertex.set(cx + r.x * scale, flattenY ? cy : cy + r.y * scale, cz + r.z * scale);
				pointVisible[i] = camera.project(worldVertex, screenPoints[i]);
			}
		}

		private function drawMesh(): void {
			projectVertices(location.x, location.y, location.z, false);

			for (var i: int = 0; i < screenPoints.length; i++) {
				if (!pointVisible[i]) continue;
				var p: Point = screenPoints[i];
				graphics.beginFill(0x000000);
				graphics.drawRect(p.x - VERTEX_SIZE / 2, p.y - VERTEX_SIZE / 2, VERTEX_SIZE, VERTEX_SIZE);
				graphics.endFill();
			}

			graphics.lineStyle(EDGE_THICKNESS, edgeColor);
			drawEdges();
		}

		/** The mesh flattened onto the floor directly below it. */
		private function drawShadow(): void {
			projectVertices(location.x, GameConfig.FLOOR_Y, location.z, true);
			graphics.lineStyle(SHADOW_THICKNESS, edgeColor, SHADOW_ALPHA);
			drawEdges();
		}

		/** Edges with a vertex behind the near plane are skipped (proper clipping comes with the free camera). */
		private function drawEdges(): void {
			for (var j: int = 0; j < EDGES.length; j += 2) {
				var ia: int = EDGES[j];
				var ib: int = EDGES[j + 1];
				if (!pointVisible[ia] || !pointVisible[ib]) continue;
				graphics.moveTo(screenPoints[ia].x, screenPoints[ia].y);
				graphics.lineTo(screenPoints[ib].x, screenPoints[ib].y);
			}
		}
	}
}
