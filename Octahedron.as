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

		private static const SPEED_VARIANCE: Number = 0.05; // +-5% per projectile
		private static const WAVE_AMPLITUDE: Number = 25;   // y units
		private static const WAVE_SPEED: Number = 3;        // rad/s
		private static const SPIN_SPEED: Number = 2;        // rad/s, both rotation modes
		private static const GROW_RATE_GOOD_HIT: Number = 5;   // relative scale change per second after a hit
		private static const GROW_RATE_BAD_HIT: Number = -2;

		private static const WIDTH_MODIFIER: Number = 2; // model z divisor (mixed units, removed in step 3)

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

		private var collided: Boolean = false;
		private var baseY: Number;
		private var velocityZ: Number;
		private var edgeColor: uint;

		// Kept as int on purpose: the original truncation affects the hit grow/shrink animation.
		// Becomes Number in step 3. See REFACTOR_LOG.md.
		private var scaleModifier: int = 60;
		private var growRate: Number = 0;

		private var isWaving: Boolean;
		private var wavePhase: Number = Math.random() * Math.PI * 2;

		private var isRotating: Boolean;
		private var rotationAngle: Number = 0;

		private var isFreeRotating: Boolean;
		private var orientation: Quaternion = new Quaternion();
		private var rotationAxis: Vec3;

		private var rotatedVertices: Array = [];
		private var projectedVertices: Array = [];
		private var shadowVertex: Vec3 = new Vec3();
		private var shadowLocation: Vec3 = new Vec3();

		public function Octahedron(difficulty: DifficultyManager, start: Vec3, color: uint) {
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
				rotatedVertices.push(new Vec3());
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
			if (isBreakable) {
				growRate = GROW_RATE_GOOD_HIT;
			} else {
				growRate = GROW_RATE_BAD_HIT;
				edgeColor = GameConfig.TERTIARY_COLOR;
			}
		}

		/** Advances the simulation by dt milliseconds and redraws. */
		public function update(dt: int): void {
			if (collided) {
				scaleModifier *= 1 + dt * growRate / 1000;
			}

			location.z += dt * velocityZ / 1000;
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

		private function drawMesh(): void {
			for (var i: int = 0; i < rotatedVertices.length; i++) {
				var p: Point = ProjectUtils.toScreen(rotatedVertices[i], location, scaleModifier, WIDTH_MODIFIER);
				projectedVertices[i] = p;

				graphics.beginFill(0x000000);
				graphics.drawRect(p.x - VERTEX_SIZE / 2, p.y - VERTEX_SIZE / 2, VERTEX_SIZE, VERTEX_SIZE);
				graphics.endFill();
			}

			graphics.lineStyle(EDGE_THICKNESS, edgeColor);
			drawEdges();
		}

		/** Vertices flattened onto the floor plane (y = 0 in model space, y = FLOOR_Y in world). */
		private function drawShadow(): void {
			shadowLocation.set(location.x, GameConfig.FLOOR_Y, location.z);

			for (var i: int = 0; i < rotatedVertices.length; i++) {
				var r: Vec3 = rotatedVertices[i];
				shadowVertex.set(r.x, 0, r.z);
				projectedVertices[i] = ProjectUtils.toScreen(shadowVertex, shadowLocation, scaleModifier, WIDTH_MODIFIER);
			}

			graphics.lineStyle(SHADOW_THICKNESS, edgeColor, SHADOW_ALPHA);
			drawEdges();
		}

		private function drawEdges(): void {
			for (var j: int = 0; j < EDGES.length; j += 2) {
				var a: Point = projectedVertices[EDGES[j]];
				var b: Point = projectedVertices[EDGES[j + 1]];
				graphics.moveTo(a.x, a.y);
				graphics.lineTo(b.x, b.y);
			}
		}
	}
}
