package world {

	import engine.Vec3;

	/**
	 * A level on a square grid, read from the level file: which cells are solid, where things stand, and
	 * circle-vs-grid collision.
	 *
	 * Text row 0 is the north edge. World axes: x = east (columns), z = north (rows, counted up from the bottom row),
	 * y = up, floor at y = 0. Cell (col, row) covers x in [col, col + 1) * cellSize and z in
	 * [rows - 1 - row, rows - row) * cellSize. Anything outside the grid counts as solid.
	 */
	public class GridMap {

		public static const KIND_FLOOR: String = "floor";
		public static const KIND_WALL: String = "wall";
		public static const KIND_GATE: String = "gate";
		public static const KIND_START: String = "start";

		public var name: String;
		public var cols: int;
		public var rows: int;
		public var cellSize: Number;
		public var wallHeight: Number;
		/** Every cell that is not plain floor or wall, in reading order. */
		public var markers: Vector.<MapMarker> = new Vector.<MapMarker>();
		public var start: MapMarker;

		private var solid: Vector.<Boolean>;
		private var kinds: Vector.<String>;

		/**
		 * data: the parsed level file, { name, cellSize, wallHeight, legend: { char: kind }, rows: [string] }.
		 * Throws an Error that names the problem if the file is malformed.
		 */
		public function GridMap(data: Object) {
			name = data.name;
			cellSize = data.cellSize;
			wallHeight = data.wallHeight;
			var lines: Array = data.rows;
			if (!lines || lines.length == 0) throw new Error("level: no rows");
			rows = lines.length;
			cols = String(lines[0]).length;
			solid = new Vector.<Boolean>(cols * rows, true);
			kinds = new Vector.<String>(cols * rows, true);

			for (var r: int = 0; r < rows; r++) {
				var line: String = lines[r];
				if (line.length != cols) throw new Error("level: row " + r + " has " + line.length + " cells, expected " + cols);
				for (var c: int = 0; c < cols; c++) {
					var kind: String = data.legend[line.charAt(c)];
					if (!kind) throw new Error("level: unknown cell '" + line.charAt(c) + "' at column " + c + ", row " + r);
					kinds[r * cols + c] = kind;
					solid[r * cols + c] = kind == KIND_WALL || kind == KIND_GATE;
					if (kind != KIND_FLOOR && kind != KIND_WALL) {
						var m: MapMarker = new MapMarker(kind, c, r, (c + 0.5) * cellSize, (rows - r - 0.5) * cellSize);
						markers.push(m);
						if (kind == KIND_START) start = m;
					}
				}
			}
			if (!start) throw new Error("level: no start cell");
		}

		public function colAt(x: Number): int { return Math.floor(x / cellSize); }
		public function rowAt(z: Number): int { return rows - 1 - Math.floor(z / cellSize); }
		public function cellMinX(col: int): Number { return col * cellSize; }
		public function cellMinZ(row: int): Number { return (rows - 1 - row) * cellSize; }

		public function isSolid(col: int, row: int): Boolean {
			return col < 0 || row < 0 || col >= cols || row >= rows || solid[row * cols + col];
		}

		/** Kind of a cell; outside the grid is a wall. */
		public function kindAt(col: int, row: int): String {
			return (col < 0 || row < 0 || col >= cols || row >= rows) ? KIND_WALL : kinds[row * cols + col];
		}

		/**
		 * Pushes a vertical cylinder (centre p.x/p.z, radius) out of every solid cell it overlaps, in place, which makes
		 * movement slide along walls. Correct as long as one step is shorter than the radius (no tunnelling).
		 */
		public function collideCircle(p: Vec3, radius: Number): void {
			for (var pass: int = 0; pass < 2; pass++) { // a second pass settles inner corners
				var c0: int = colAt(p.x - radius), c1: int = colAt(p.x + radius);
				var r0: int = rowAt(p.z + radius), r1: int = rowAt(p.z - radius);
				for (var r: int = r0; r <= r1; r++) {
					for (var c: int = c0; c <= c1; c++) {
						if (isSolid(c, r)) pushOutOfCell(p, radius, c, r);
					}
				}
			}
		}

		private function pushOutOfCell(p: Vec3, radius: Number, col: int, row: int): void {
			var minX: Number = cellMinX(col), minZ: Number = cellMinZ(row);
			// Closest point of the cell's square to the centre.
			var qx: Number = Math.max(minX, Math.min(p.x, minX + cellSize));
			var qz: Number = Math.max(minZ, Math.min(p.z, minZ + cellSize));
			var dx: Number = p.x - qx, dz: Number = p.z - qz;
			var d2: Number = dx * dx + dz * dz;
			if (d2 >= radius * radius) return;
			if (d2 > 1e-12) {
				var d: Number = Math.sqrt(d2);
				p.x += dx / d * (radius - d);
				p.z += dz / d * (radius - d);
				return;
			}
			// Centre inside the cell (should not happen with short steps): leave through the nearest side.
			var toW: Number = p.x - minX, toE: Number = minX + cellSize - p.x;
			var toS: Number = p.z - minZ, toN: Number = minZ + cellSize - p.z;
			var least: Number = Math.min(toW, toE, toS, toN);
			if (least == toW) p.x = minX - radius;
			else if (least == toE) p.x = minX + cellSize + radius;
			else if (least == toS) p.z = minZ - radius;
			else p.z = minZ + cellSize + radius;
		}
	}
}
