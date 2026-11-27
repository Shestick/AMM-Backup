package {

	import flash.display.GraphicsPathCommand;
	import flash.display.GraphicsPathWinding;
	import flash.display.Sprite;
	import flash.geom.Point;

	/**
	 * Projectile: a wireframe truncated octahedron (24 vertices, 36 edges) with a floor shadow.
	 * Holds its own motion, rotation and drawing; Main drives it through update() and checks collisions.
	 * Pooled (see ProjectileManager): no allocation after construction.
	 */
	public class Octahedron extends Sprite {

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
		private static const MODEL_VERTICES: Vector.<Vec3> = Vector.<Vec3>([
			new Vec3(0, 1, 2), new Vec3(0, 1, -2), new Vec3(0, -1, 2), new Vec3(0, -1, -2),
			new Vec3(0, 2, 1), new Vec3(0, 2, -1), new Vec3(0, -2, 1), new Vec3(0, -2, -1),
			new Vec3(1, 0, 2), new Vec3(1, 0, -2), new Vec3(-1, 0, 2), new Vec3(-1, 0, -2),
			new Vec3(2, 0, 1), new Vec3(2, 0, -1), new Vec3(-2, 0, 1), new Vec3(-2, 0, -1),
			new Vec3(1, 2, 0), new Vec3(1, -2, 0), new Vec3(-1, 2, 0), new Vec3(-1, -2, 0),
			new Vec3(2, 1, 0), new Vec3(2, -1, 0), new Vec3(-2, 1, 0), new Vec3(-2, -1, 0)
		]);

		// Pairs of vertex indices.
		private static const EDGES: Vector.<int> = Vector.<int>([
			0, 4, 0, 8, 0, 10, 1, 5, 1, 9, 1, 11,
			2, 6, 2, 8, 2, 10, 3, 7, 3, 9, 3, 11,
			4, 16, 4, 18, 5, 16, 5, 18, 6, 17, 6, 19,
			7, 17, 7, 19, 8, 12, 9, 13, 10, 14, 11, 15,
			12, 20, 12, 21, 13, 20, 13, 21, 14, 22, 14, 23,
			15, 22, 15, 23, 16, 20, 17, 21, 18, 22, 19, 23
		]);

		private static const VERTEX_COUNT: int = MODEL_VERTICES.length;
		private static const EDGE_COUNT: int = EDGES.length / 2;

		// drawPath commands for the vertex dots: one closed square per vertex. Shared, never modified.
		private static const DOT_COMMANDS: Vector.<int> = buildDotCommands();

		public var location: Vec3 = new Vec3();
		/** Sort key for draw order: view depth of the centre, updated by render(). */
		public var depth: Number;
		public var isBreakable: Boolean;

		private var camera: Camera;
		private var _isHit: Boolean;
		private var baseY: Number;
		private var velocityZ: Number;
		private var edgeColor: uint;

		private var scale: Number;
		private var hitRatio: Number;
		private var hitZ: Number;

		private var isWaving: Boolean;
		private var wavePhase: Number;

		private var isRotating: Boolean;
		private var rotationAngle: Number;

		private var isFreeRotating: Boolean;
		private var orientation: Quaternion = new Quaternion();
		private var rotationAxis: Vec3 = new Vec3();        // unit length
		private var deltaRotation: Quaternion = new Quaternion();

		// Per-vertex and per-edge buffers, allocated once.
		private var rotatedVertices: Vector.<Vec3> = new Vector.<Vec3>(VERTEX_COUNT, true);
		private var screenXY: Vector.<Number> = new Vector.<Number>(VERTEX_COUNT * 2, true); // [x0, y0, x1, y1, ...]
		private var pointVisible: Vector.<Boolean> = new Vector.<Boolean>(VERTEX_COUNT, true);
		private var dotData: Vector.<Number> = new Vector.<Number>(VERTEX_COUNT * 10, true);  // 5 points per square
		private var edgeCommands: Vector.<int> = new Vector.<int>(EDGE_COUNT * 2, true);      // MOVE_TO, LINE_TO per edge
		private var edgeData: Vector.<Number> = new Vector.<Number>(EDGE_COUNT * 4, true);
		private var viewXYZ: Vector.<Number> = new Vector.<Number>(VERTEX_COUNT * 3, true); // view space, for edge clipping
		private var worldVertex: Vec3 = new Vec3();
		private var viewVertex: Vec3 = new Vec3();
		private var screenPoint: Point = new Point();

		/** Allocates the buffers only; the projectile is set up by reset() each time it is taken from the pool. */
		public function Octahedron(camera: Camera) {
			this.camera = camera;
			for (var i: int = 0; i < VERTEX_COUNT; i++) {
				rotatedVertices[i] = new Vec3();
			}
		}

		/** (Re)initializes every piece of state for a fresh flight from (x, y, z). No allocation. */
		public function reset(x: Number, y: Number, z: Number, color: uint, difficulty: DifficultyManager): void {
			location.set(x, y, z);
			depth = z;
			baseY = y;
			edgeColor = color;
			isBreakable = false;
			_isHit = false;
			scale = MODEL_SCALE;
			hitRatio = 1;
			hitZ = z;

			velocityZ = ProjectUtils.randomize(difficulty.projectileVelocityZ, SPEED_VARIANCE);
			isWaving = difficulty.isWaveEnabled;
			isRotating = difficulty.isRotating;
			isFreeRotating = difficulty.isFreeRotating;

			wavePhase = Math.random() * Math.PI * 2;
			rotationAngle = 0;
			orientation.setIdentity();
			rotationAxis.set(Math.random() * 2 - 1, Math.random() * 2 - 1, Math.random() * 2 - 1);
			rotationAxis.normalize();

			updateAlpha();
		}

		/** True once the player has touched it; a hit projectile no longer collides. */
		public function get isHit(): Boolean {
			return _isHit;
		}

		public function setBreakable(): void {
			isBreakable = true;
			edgeColor = GameConfig.SECONDARY_COLOR;
		}

		/** Called once when the player touches this projectile; starts the grow (good) or shrink (bad) animation. */
		public function hit(): void {
			_isHit = true;
			hitZ = location.z;
			velocityZ /= HIT_LINGER;
			if (isBreakable) {
				hitRatio = HIT_GROW_RATIO;
			} else {
				hitRatio = HIT_SHRINK_RATIO;
				edgeColor = GameConfig.TERTIARY_COLOR;
			}
		}

		/** Advances the simulation by dt milliseconds. Drawing is separate (render), so a paused game can still be redrawn. */
		public function update(dt: Number): void {
			location.z += dt * velocityZ / 1000;

			if (_isHit) {
				var progress: Number = (hitZ - location.z) / Math.max(1, hitZ - GameConfig.DESPAWN_Z);
				scale = MODEL_SCALE * Math.pow(hitRatio, Math.min(1, Math.max(0, progress)));
			}

			if (isWaving) {
				wavePhase += dt * WAVE_SPEED / 1000;
				location.y = baseY + Math.sin(wavePhase) * WAVE_AMPLITUDE;
			}

			if (isRotating) {
				rotationAngle += dt * SPIN_SPEED / 1000;
			}

			if (isFreeRotating) {
				deltaRotation.setAxisAngle(rotationAxis, SPIN_SPEED * dt / 1000);
				orientation.multiply(deltaRotation);
			}

			updateAlpha();
		}

		/** Fade in after spawning, full opacity until the player, fade out between the player and DESPAWN_Z. */
		private function updateAlpha(): void {
			var z: Number = location.z;
			if (z > GameConfig.FADE_IN_END_Z) {
				alpha = Math.max(0, Math.min(1, (z - GameConfig.SPAWN_Z) / (GameConfig.FADE_IN_END_Z - GameConfig.SPAWN_Z)));
			} else if (z < GameConfig.PLAYER_Z) {
				alpha = Math.max(0, (z - GameConfig.DESPAWN_Z) / (GameConfig.PLAYER_Z - GameConfig.DESPAWN_Z));
			} else {
				alpha = 1;
			}
		}

		/** Redraws the projectile for the camera's current position and orientation; updates depth. */
		public function render(): void {
			depth = camera.depthOfXYZ(location.x, location.y, location.z);
			graphics.clear();
			rotateVertices();

			projectVertices(location.x, location.y, location.z, false);
			// Dots under the edges on purpose: drawn on top, the fixed 3 px dots cover almost the whole mesh near the
			// spawn line (the projectile is only ~17 px across there), and pixel-sized dots cannot be scaled smoothly.
			drawDots();
			graphics.lineStyle(EDGE_THICKNESS, edgeColor);
			drawEdges();

			// Shadow: the same mesh flattened onto the floor directly below it.
			projectVertices(location.x, GameConfig.FLOOR_Y, location.z, true);
			graphics.lineStyle(SHADOW_THICKNESS, edgeColor, SHADOW_ALPHA);
			drawEdges();
		}

		private function rotateVertices(): void {
			var cosA: Number = Math.cos(rotationAngle);
			var sinA: Number = Math.sin(rotationAngle);

			for (var i: int = 0; i < VERTEX_COUNT; i++) {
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

		/** Projects rotated vertices placed at (cx, cy, cz) into screenXY; flattenY puts them all on the plane y = cy. */
		private function projectVertices(cx: Number, cy: Number, cz: Number, flattenY: Boolean): void {
			for (var i: int = 0; i < VERTEX_COUNT; i++) {
				var r: Vec3 = rotatedVertices[i];
				worldVertex.set(cx + r.x * scale, flattenY ? cy : cy + r.y * scale, cz + r.z * scale);
				camera.toView(worldVertex, viewVertex);
				viewXYZ[i * 3] = viewVertex.x;
				viewXYZ[i * 3 + 1] = viewVertex.y;
				viewXYZ[i * 3 + 2] = viewVertex.z;
				pointVisible[i] = viewVertex.z > camera.near;
				if (pointVisible[i]) {
					camera.viewToScreen(viewVertex.x, viewVertex.y, viewVertex.z, screenPoint);
					screenXY[i * 2] = screenPoint.x;
					screenXY[i * 2 + 1] = screenPoint.y;
				}
			}
		}

		/**
		 * All vertex dots in one fill. NON_ZERO winding: squares that overlap (far away) merge instead of
		 * cancelling out, which the default EVEN_ODD rule would do. A hidden vertex becomes a zero-area square.
		 */
		private function drawDots(): void {
			var h: Number = VERTEX_SIZE / 2;
			for (var i: int = 0; i < VERTEX_COUNT; i++) {
				var x: Number = screenXY[i * 2];
				var y: Number = screenXY[i * 2 + 1];
				var s: Number = pointVisible[i] ? h : 0;
				var k: int = i * 10;
				dotData[k]     = x - s; dotData[k + 1] = y - s;
				dotData[k + 2] = x + s; dotData[k + 3] = y - s;
				dotData[k + 4] = x + s; dotData[k + 5] = y + s;
				dotData[k + 6] = x - s; dotData[k + 7] = y + s;
				dotData[k + 8] = x - s; dotData[k + 9] = y - s;
			}
			graphics.beginFill(0x000000);
			graphics.drawPath(DOT_COMMANDS, dotData, GraphicsPathWinding.NON_ZERO);
			graphics.endFill();
		}

		/**
		 * All edges in one drawPath with the current line style. Edges are clipped against the near plane:
		 * an edge with one vertex behind it is cut at the plane, an edge with both behind draws nothing (MOVE_TO).
		 */
		private function drawEdges(): void {
			for (var j: int = 0; j < EDGE_COUNT; j++) {
				var a: int = EDGES[j * 2];
				var b: int = EDGES[j * 2 + 1];
				var visibleA: Boolean = pointVisible[a];
				var visibleB: Boolean = pointVisible[b];

				edgeCommands[j * 2] = GraphicsPathCommand.MOVE_TO;
				edgeCommands[j * 2 + 1] = (visibleA || visibleB) ? GraphicsPathCommand.LINE_TO : GraphicsPathCommand.MOVE_TO;

				if (visibleA && visibleB) {
					setEdgeEnd(j * 4, a);
					setEdgeEnd(j * 4 + 2, b);
				} else if (visibleA) {
					setEdgeEnd(j * 4, a);
					setClippedEnd(j * 4 + 2, a, b);
				} else if (visibleB) {
					setClippedEnd(j * 4, b, a);
					setEdgeEnd(j * 4 + 2, b);
				}
				// both hidden: MOVE_TO + MOVE_TO, the data is never drawn
			}
			graphics.drawPath(edgeCommands, edgeData);
		}

		private function setEdgeEnd(k: int, vertex: int): void {
			edgeData[k] = screenXY[vertex * 2];
			edgeData[k + 1] = screenXY[vertex * 2 + 1];
		}

		/** Screen position where the edge from `inside` (in front of the near plane) to `outside` crosses the plane. */
		private function setClippedEnd(k: int, inside: int, outside: int): void {
			var ix: Number = viewXYZ[inside * 3], iy: Number = viewXYZ[inside * 3 + 1], iz: Number = viewXYZ[inside * 3 + 2];
			var ox: Number = viewXYZ[outside * 3], oy: Number = viewXYZ[outside * 3 + 1], oz: Number = viewXYZ[outside * 3 + 2];
			var t: Number = (iz - camera.near) / (iz - oz);
			camera.viewToScreen(ix + t * (ox - ix), iy + t * (oy - iy), camera.near, screenPoint);
			edgeData[k] = screenPoint.x;
			edgeData[k + 1] = screenPoint.y;
		}

		private static function buildDotCommands(): Vector.<int> {
			var c: Vector.<int> = new Vector.<int>();
			for (var i: int = 0; i < VERTEX_COUNT; i++) {
				c.push(GraphicsPathCommand.MOVE_TO,
					GraphicsPathCommand.LINE_TO, GraphicsPathCommand.LINE_TO,
					GraphicsPathCommand.LINE_TO, GraphicsPathCommand.LINE_TO);
			}
			c.fixed = true;
			return c;
		}
	}
}
