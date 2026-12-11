package world {

	import engine.Camera;

	import flash.display.Graphics;
	import flash.geom.Point;

	/**
	 * Draws a GridMap from the camera: floor, floor grid, floor markers, then the walls as filled quads.
	 *
	 * Draw order (painter's algorithm without sorting polygons): open cells are drawn far to near by their grid
	 * (Manhattan) distance from the camera's cell, each with its own wall faces. This is exact on a grid: walking
	 * along any view ray, every next cell is one step further in x or z, so a cell that can hide another always has a
	 * smaller distance and is drawn later. A cell's own faces cannot overlap each other (they are the inside of a
	 * square), and only faces turned towards the camera are drawn.
	 * Later, anything standing inside a cell (sprites, projectiles) is drawn right after that cell's walls.
	 */
	public class GridRenderer {

		private static const FLOOR_COLOR: uint = 0xDDDDDD;
		private static const GRID_COLOR: uint = 0x999999;
		private static const GRID_ALPHA: Number = 0.6;
		private static const WALL_COLOR_X: uint = 0x8C909A;   // faces looking east or west
		private static const WALL_COLOR_Z: uint = 0x6F7480;   // faces looking north or south (darker: reads the corners)
		private static const GATE_COLOR: uint = 0x8A6A2E;
		private static const EDGE_COLOR: uint = 0x222222;
		private static const EDGE_WIDTH: Number = 1.5;
		/** Walls fade into this colour with view depth, fully at FOG_DISTANCE. */
		public static const FOG_COLOR: uint = 0xE8E8E8;
		public static const FOG_DISTANCE: Number = 13500;
		private static const MARKER_COLORS: Object = { start: 0x777777, warden: 0xBB0000, key: 0xE0B000, door: 0x8A6A2E, exit: 0x2060C0 };

		private var map: GridMap;

		// Open cells and their faces, built once. Face f: corners in faceCorners[f * 12 .. f * 12 + 11] (x, y, z) * 4;
		// it lies on the plane {x or z} = facePlane[f] (faceAlongX[f]: plane x = const) and is seen only from the side
		// where (camera coordinate - plane) * faceSide[f] < 0.
		private var openCells: Vector.<int> = new Vector.<int>();      // row * cols + col
		private var cellFaceStart: Vector.<int> = new Vector.<int>();  // per open cell
		private var cellFaceCount: Vector.<int> = new Vector.<int>();
		private var faceCorners: Vector.<Number> = new Vector.<Number>();
		private var facePlane: Vector.<Number> = new Vector.<Number>();
		private var faceSide: Vector.<int> = new Vector.<int>();
		private var faceAlongX: Vector.<Boolean> = new Vector.<Boolean>();
		private var faceColor: Vector.<uint> = new Vector.<uint>();

		private var buckets: Vector.<Vector.<int>>; // open-cell indices by distance from the camera cell
		private var poly: Vector.<Number> = new Vector.<Number>(12, true);
		private var screen: Vector.<Number> = new Vector.<Number>();
		private var pa: Point = new Point();
		private var pb: Point = new Point();

		/** Number of wall faces drawn in the last frame (for the debug overlay). */
		public var facesDrawn: int;

		public function GridRenderer(map: GridMap) {
			this.map = map;
			buildFaces();
			buckets = new Vector.<Vector.<int>>(map.cols + map.rows + 1, true);
			for (var i: int = 0; i < buckets.length; i++) buckets[i] = new Vector.<int>();
		}

		public function draw(g: Graphics, camera: Camera): void {
			g.clear();
			drawFloor(g, camera);
			drawWalls(g, camera);
		}

		private function drawFloor(g: Graphics, camera: Camera): void {
			var w: Number = map.cols * map.cellSize, d: Number = map.rows * map.cellSize;
			setPoly(0, 0, 0, w, 0, 0, w, 0, d, 0, 0, d);
			fillPoly(g, camera, FLOOR_COLOR, false);

			// Grid lines only within FOG_DISTANCE of the camera (a square window, clipped to the map): further out they
			// would be invisible in the fog anyway, but still cost the rasterizer, all converging into a few pixels.
			var s0: Number = map.cellSize;
			var minX: Number = Math.max(0, camera.position.x - FOG_DISTANCE), maxX: Number = Math.min(w, camera.position.x + FOG_DISTANCE);
			var minZ: Number = Math.max(0, camera.position.z - FOG_DISTANCE), maxZ: Number = Math.min(d, camera.position.z + FOG_DISTANCE);
			g.lineStyle(1, GRID_COLOR, GRID_ALPHA);
			var i: int;
			for (i = Math.ceil(minX / s0); i * s0 <= maxX; i++) line(g, camera, i * s0, minZ, i * s0, maxZ);
			for (i = Math.ceil(minZ / s0); i * s0 <= maxZ; i++) line(g, camera, minX, i * s0, maxX, i * s0);
			g.lineStyle();

			var s: Number = map.cellSize * 0.25;
			for each (var m: MapMarker in map.markers) {
				poly[0] = m.x - s; poly[1] = 1; poly[2] = m.z;
				poly[3] = m.x;     poly[4] = 1; poly[5] = m.z + s;
				poly[6] = m.x + s; poly[7] = 1; poly[8] = m.z;
				poly[9] = m.x;     poly[10] = 1; poly[11] = m.z - s;
				fillPoly(g, camera, MARKER_COLORS[m.kind] !== undefined ? MARKER_COLORS[m.kind] : 0xFF00FF, false);
			}
		}

		private function drawWalls(g: Graphics, camera: Camera): void {
			var camX: Number = camera.position.x, camZ: Number = camera.position.z;
			var camCol: int = map.colAt(camX), camRow: int = map.rowAt(camZ);
			var i: int, j: int;
			for (i = 0; i < buckets.length; i++) buckets[i].length = 0;
			for (i = 0; i < openCells.length; i++) {
				var cell: int = openCells[i];
				var col: int = cell % map.cols, row: int = int(cell / map.cols);
				// Skip cells entirely behind the camera (centre further back than half the cell's diagonal), and cells
				// entirely beyond the fog (their walls would be drawn in exactly the background colour).
				var cx: Number = (col + 0.5) * map.cellSize, cz: Number = (map.rows - row - 0.5) * map.cellSize;
				var cellDepth: Number = camera.depthOfXYZ(cx, map.wallHeight / 2, cz);
				if (cellDepth < -map.cellSize || cellDepth > FOG_DISTANCE + map.cellSize) continue;
				var dist: int = Math.abs(col - camCol) + Math.abs(row - camRow);
				buckets[Math.min(dist, buckets.length - 1)].push(i);
			}

			facesDrawn = 0;
			for (var b: int = buckets.length - 1; b >= 0; b--) {
				var list: Vector.<int> = buckets[b];
				for (j = 0; j < list.length; j++) {
					var start: int = cellFaceStart[list[j]];
					var end: int = start + cellFaceCount[list[j]];
					for (var f: int = start; f < end; f++) {
						var camCoord: Number = faceAlongX[f] ? camX : camZ;
						if ((camCoord - facePlane[f]) * faceSide[f] >= 0) continue; // turned away
						for (var k: int = 0; k < 12; k++) poly[k] = faceCorners[f * 12 + k];
						var depth: Number = camera.depthOfXYZ((poly[0] + poly[6]) / 2, map.wallHeight / 2, (poly[2] + poly[8]) / 2);
						// Outlines fade into the fog like the fill: unfogged, distant edges merged into a black band.
						g.lineStyle(EDGE_WIDTH, fog(EDGE_COLOR, depth));
						fillPoly(g, camera, fog(faceColor[f], depth), true);
						facesDrawn++;
					}
				}
			}
			g.lineStyle();
		}

		/** Clips the quad in `poly` against the near plane, projects and fills it (with the current line style if outlined). */
		private function fillPoly(g: Graphics, camera: Camera, color: uint, outlined: Boolean): void {
			var n: int = camera.projectPolygon(poly, 4, screen);
			if (n < 3) return;
			g.beginFill(color);
			g.moveTo(screen[0], screen[1]);
			for (var i: int = 1; i < n; i++) g.lineTo(screen[i * 2], screen[i * 2 + 1]);
			if (outlined) g.lineTo(screen[0], screen[1]);
			g.endFill();
		}

		/** A line on the floor (y = 0), clipped against the near plane. */
		private function line(g: Graphics, camera: Camera, x0: Number, z0: Number, x1: Number, z1: Number): void {
			if (!camera.projectSegment(x0, 0, z0, x1, 0, z1, pa, pb)) return;
			g.moveTo(pa.x, pa.y);
			g.lineTo(pb.x, pb.y);
		}

		/** color moved linearly towards FOG_COLOR with view depth: fully at FOG_DISTANCE. Shared by everything drawn in the world. */
		public static function fog(color: uint, depth: Number): uint {
			var t: Number = Math.max(0, Math.min(1, depth / FOG_DISTANCE));
			return mixChannel(color, 16, t) | mixChannel(color, 8, t) | mixChannel(color, 0, t);
		}

		/** One channel (at bit offset `shift`) of color moved towards FOG_COLOR by t, back at its offset. */
		private static function mixChannel(color: uint, shift: int, t: Number): uint {
			var a: int = (color >> shift) & 0xFF;
			var b: int = (FOG_COLOR >> shift) & 0xFF;
			return uint(Math.round(a + (b - a) * t)) << shift;
		}

		private function setPoly(x0: Number, y0: Number, z0: Number, x1: Number, y1: Number, z1: Number,
				x2: Number, y2: Number, z2: Number, x3: Number, y3: Number, z3: Number): void {
			poly[0] = x0; poly[1] = y0; poly[2] = z0;
			poly[3] = x1; poly[4] = y1; poly[5] = z1;
			poly[6] = x2; poly[7] = y2; poly[8] = z2;
			poly[9] = x3; poly[10] = y3; poly[11] = z3;
		}

		/** One face for every side of an open cell that borders a solid cell (or the edge of the map). */
		private function buildFaces(): void {
			var s: Number = map.cellSize, h: Number = map.wallHeight;
			for (var row: int = 0; row < map.rows; row++) {
				for (var col: int = 0; col < map.cols; col++) {
					if (map.isSolid(col, row)) continue;
					openCells.push(row * map.cols + col);
					cellFaceStart.push(facePlane.length);
					var x0: Number = map.cellMinX(col), x1: Number = x0 + s;
					var z0: Number = map.cellMinZ(row), z1: Number = z0 + s;
					var count: int = 0;
					// north (row - 1): plane z = z1, seen from below it
					if (map.isSolid(col, row - 1)) { addFace(x0, z1, x1, z1, h, z1, false, 1, map.kindAt(col, row - 1)); count++; }
					if (map.isSolid(col, row + 1)) { addFace(x1, z0, x0, z0, h, z0, false, -1, map.kindAt(col, row + 1)); count++; }
					if (map.isSolid(col + 1, row)) { addFace(x1, z1, x1, z0, h, x1, true, 1, map.kindAt(col + 1, row)); count++; }
					if (map.isSolid(col - 1, row)) { addFace(x0, z0, x0, z1, h, x0, true, -1, map.kindAt(col - 1, row)); count++; }
					cellFaceCount.push(count);
				}
			}
		}

		private function addFace(ax: Number, az: Number, bx: Number, bz: Number, h: Number,
				plane: Number, alongX: Boolean, side: int, neighbourKind: String): void {
			faceCorners.push(ax, 0, az, bx, 0, bz, bx, h, bz, ax, h, az);
			facePlane.push(plane);
			faceSide.push(side);
			faceAlongX.push(alongX);
			faceColor.push(neighbourKind == GridMap.KIND_GATE ? GATE_COLOR : (alongX ? WALL_COLOR_X : WALL_COLOR_Z));
		}
	}
}
