package game {

	import engine.Camera;
	import engine.Quaternion;
	import engine.Vec3;

	import flash.display.Graphics;
	import flash.display.GraphicsPathCommand;
	import flash.display.GraphicsPathWinding;
	import flash.geom.Point;

	import world.GridRenderer;

	/**
	 * Enemy projectile: the wireframe truncated octahedron from OctaHero (24 vertices, 36 edges) with a floor shadow.
	 * Moves along a velocity vector; optional motions from the original stages: vertical wave, spin around the
	 * vertical, free rotation about a random axis. Draws itself into a shared Graphics (see ProjectilePool).
	 * Pooled: no allocation after construction.
	 */
	public class Projectile {

		public static const MOTION_PLAIN: int = 0;
		public static const MOTION_WAVE: int = 1;    // vertical sine
		public static const MOTION_SPIN: int = 2;    // wave + rotation around the vertical
		public static const MOTION_TUMBLE: int = 3;  // wave + free rotation

		/** Distance from the centre to the square faces: 2 model units. */
		public static const RADIUS: Number = 120;

		public static const GREEN: uint = 0x009900;
		private static const HURT_COLOR: uint = 0xBB0000;

		private static const MODEL_SCALE: Number = 60;      // world units per model unit
		private static const VERTEX_SIZE: Number = 3;
		private static const EDGE_THICKNESS: Number = 2;
		private static const SHADOW_THICKNESS: Number = 1;
		private static const SHADOW_ALPHA: Number = 0.2;

		private static const WAVE_AMPLITUDE: Number = 25;   // world units
		private static const WAVE_SPEED: Number = 3;        // rad/s
		private static const SPIN_SPEED: Number = 2;        // rad/s, both rotation modes
		private static const FADE_IN: Number = 250;         // ms after spawning

		// After touching the player: slows down, grows (green) or shrinks (hurt) by RATIO^(t / HIT_LINGER) and fades out.
		private static const HIT_LINGER: Number = 600;      // ms
		private static const HIT_SLOWDOWN: Number = 3;
		private static const HIT_GROW_RATIO: Number = 6;
		private static const HIT_SHRINK_RATIO: Number = 0.25;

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
		private static const DOT_COMMANDS: Vector.<int> = buildDotCommands();

		public var position: Vec3 = new Vec3();
		public var velocity: Vec3 = new Vec3();  // units / s
		/** View depth of the centre, updated by draw(); the pool sorts by it. */
		public var depth: Number = 0;
		public var isGreen: Boolean;
		public var isHit: Boolean;

		private var color: uint;
		private var motion: int;
		private var baseY: Number;
		private var age: Number;       // ms since spawning
		private var hitTime: Number;   // ms since the hit
		private var hitRatio: Number;
		private var scale: Number;
		private var wavePhase: Number;
		private var spinAngle: Number;
		private var orientation: Quaternion = new Quaternion();
		private var spinAxis: Vec3 = new Vec3();
		private var deltaRotation: Quaternion = new Quaternion();

		// Buffers, allocated once.
		private var rotated: Vector.<Vec3> = new Vector.<Vec3>(VERTEX_COUNT, true);
		private var screenXY: Vector.<Number> = new Vector.<Number>(VERTEX_COUNT * 2, true);
		private var viewXYZ: Vector.<Number> = new Vector.<Number>(VERTEX_COUNT * 3, true);
		private var visible: Vector.<Boolean> = new Vector.<Boolean>(VERTEX_COUNT, true);
		private var dotData: Vector.<Number> = new Vector.<Number>(VERTEX_COUNT * 10, true);
		private var edgeCommands: Vector.<int> = new Vector.<int>(EDGE_COUNT * 2, true);
		private var edgeData: Vector.<Number> = new Vector.<Number>(EDGE_COUNT * 4, true);
		private var worldVertex: Vec3 = new Vec3();
		private var viewVertex: Vec3 = new Vec3();
		private var screenPoint: Point = new Point();

		public function Projectile() {
			for (var i: int = 0; i < VERTEX_COUNT; i++) rotated[i] = new Vec3();
		}

		/** Fresh flight from (x, y, z) with velocity (vx, vy, vz). No allocation. */
		public function reset(x: Number, y: Number, z: Number, vx: Number, vy: Number, vz: Number,
				color: uint, motion: int): void {
			position.set(x, y, z);
			velocity.set(vx, vy, vz);
			baseY = y;
			this.color = color;
			this.motion = motion;
			isGreen = false;
			isHit = false;
			age = 0;
			hitTime = 0;
			hitRatio = 1;
			scale = MODEL_SCALE;
			wavePhase = Math.random() * Math.PI * 2;
			spinAngle = 0;
			orientation.setIdentity();
			spinAxis.set(Math.random() * 2 - 1, Math.random() * 2 - 1, Math.random() * 2 - 1);
			spinAxis.normalize();
		}

		public function makeGreen(): void {
			isGreen = true;
			color = GREEN;
		}

		/** Touched the player: starts the grow (green) or shrink-and-redden (hurt) reaction; no more collisions. */
		public function hit(): void {
			isHit = true;
			hitTime = 0;
			velocity.set(velocity.x / HIT_SLOWDOWN, velocity.y / HIT_SLOWDOWN, velocity.z / HIT_SLOWDOWN);
			if (isGreen) {
				hitRatio = HIT_GROW_RATIO;
			} else {
				hitRatio = HIT_SHRINK_RATIO;
				color = HURT_COLOR;
			}
		}

		/** The hit reaction has played out: back to the pool. */
		public function get finished(): Boolean {
			return isHit && hitTime >= HIT_LINGER;
		}

		public function update(dt: Number): void {
			var s: Number = dt / 1000;
			age += dt;
			position.x += velocity.x * s;
			position.z += velocity.z * s;
			baseY += velocity.y * s;
			position.y = baseY;
			if (motion != MOTION_PLAIN) {
				wavePhase += WAVE_SPEED * s;
				position.y = baseY + Math.sin(wavePhase) * WAVE_AMPLITUDE;
			}
			if (motion == MOTION_SPIN) spinAngle += SPIN_SPEED * s;
			if (motion == MOTION_TUMBLE) {
				deltaRotation.setAxisAngle(spinAxis, SPIN_SPEED * s);
				orientation.multiply(deltaRotation);
			}
			if (isHit) {
				hitTime += dt;
				scale = MODEL_SCALE * Math.pow(hitRatio, Math.min(1, hitTime / HIT_LINGER));
			}
		}

		/** Draws into g for the camera: dots, edges, then the floor shadow. Colour fades into the fog with depth. */
		public function draw(g: Graphics, camera: Camera): void {
			depth = camera.depthOfXYZ(position.x, position.y, position.z);
			if (depth < camera.near - scale * 2) return; // entirely behind the camera

			var alpha: Number = Math.min(1, age / FADE_IN);
			if (isHit) alpha *= 1 - Math.min(1, hitTime / HIT_LINGER);
			if (alpha <= 0) return;
			var c: uint = GridRenderer.fog(color, depth);

			rotateVertices();
			projectVertices(camera, position.y, false);
			drawDots(g, GridRenderer.fog(0x000000, depth), alpha);
			g.lineStyle(EDGE_THICKNESS, c, alpha);
			drawEdges(g, camera);

			projectVertices(camera, 0, true); // shadow: the mesh flattened onto the floor
			g.lineStyle(SHADOW_THICKNESS, c, SHADOW_ALPHA * alpha);
			drawEdges(g, camera);
			g.lineStyle();
		}

		private function rotateVertices(): void {
			var cosA: Number = Math.cos(spinAngle);
			var sinA: Number = Math.sin(spinAngle);
			for (var i: int = 0; i < VERTEX_COUNT; i++) {
				var v: Vec3 = MODEL_VERTICES[i];
				var r: Vec3 = rotated[i];
				if (motion == MOTION_TUMBLE) orientation.rotateVec3(v, r);
				else if (motion == MOTION_SPIN) r.set(v.x * cosA - v.z * sinA, v.y, v.x * sinA + v.z * cosA);
				else r.set(v.x, v.y, v.z);
			}
		}

		/** Vertices placed around (position.x, cy, position.z) into view space and screen; flat puts them all at y = cy. */
		private function projectVertices(camera: Camera, cy: Number, flat: Boolean): void {
			for (var i: int = 0; i < VERTEX_COUNT; i++) {
				var r: Vec3 = rotated[i];
				worldVertex.set(position.x + r.x * scale, flat ? cy : cy + r.y * scale, position.z + r.z * scale);
				camera.toView(worldVertex, viewVertex);
				viewXYZ[i * 3] = viewVertex.x;
				viewXYZ[i * 3 + 1] = viewVertex.y;
				viewXYZ[i * 3 + 2] = viewVertex.z;
				visible[i] = viewVertex.z > camera.near;
				if (visible[i]) {
					camera.viewToScreen(viewVertex.x, viewVertex.y, viewVertex.z, screenPoint);
					screenXY[i * 2] = screenPoint.x;
					screenXY[i * 2 + 1] = screenPoint.y;
				}
			}
		}

		/** All vertex dots in one fill; NON_ZERO so overlapping squares merge. A hidden vertex is a zero-size square. */
		private function drawDots(g: Graphics, dotColor: uint, alpha: Number): void {
			var h: Number = VERTEX_SIZE / 2;
			for (var i: int = 0; i < VERTEX_COUNT; i++) {
				var x: Number = screenXY[i * 2];
				var y: Number = screenXY[i * 2 + 1];
				var s: Number = visible[i] ? h : 0;
				var k: int = i * 10;
				dotData[k]     = x - s; dotData[k + 1] = y - s;
				dotData[k + 2] = x + s; dotData[k + 3] = y - s;
				dotData[k + 4] = x + s; dotData[k + 5] = y + s;
				dotData[k + 6] = x - s; dotData[k + 7] = y + s;
				dotData[k + 8] = x - s; dotData[k + 9] = y - s;
			}
			g.lineStyle();
			g.beginFill(dotColor, alpha);
			g.drawPath(DOT_COMMANDS, dotData, GraphicsPathWinding.NON_ZERO);
			g.endFill();
		}

		/** All edges in one drawPath; an edge crossing the near plane is cut there, one fully behind is skipped. */
		private function drawEdges(g: Graphics, camera: Camera): void {
			for (var j: int = 0; j < EDGE_COUNT; j++) {
				var a: int = EDGES[j * 2];
				var b: int = EDGES[j * 2 + 1];
				var va: Boolean = visible[a];
				var vb: Boolean = visible[b];
				edgeCommands[j * 2] = GraphicsPathCommand.MOVE_TO;
				edgeCommands[j * 2 + 1] = (va || vb) ? GraphicsPathCommand.LINE_TO : GraphicsPathCommand.MOVE_TO;
				if (va && vb) {
					setEnd(j * 4, a);
					setEnd(j * 4 + 2, b);
				} else if (va) {
					setEnd(j * 4, a);
					setClippedEnd(j * 4 + 2, a, b, camera);
				} else if (vb) {
					setClippedEnd(j * 4, b, a, camera);
					setEnd(j * 4 + 2, b);
				}
			}
			g.drawPath(edgeCommands, edgeData);
		}

		private function setEnd(k: int, vertex: int): void {
			edgeData[k] = screenXY[vertex * 2];
			edgeData[k + 1] = screenXY[vertex * 2 + 1];
		}

		/** Where the edge from `inside` (in front of the near plane) to `outside` crosses the plane, on screen. */
		private function setClippedEnd(k: int, inside: int, outside: int, camera: Camera): void {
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
				c.push(GraphicsPathCommand.MOVE_TO, GraphicsPathCommand.LINE_TO, GraphicsPathCommand.LINE_TO,
					GraphicsPathCommand.LINE_TO, GraphicsPathCommand.LINE_TO);
			}
			c.fixed = true;
			return c;
		}
	}
}
