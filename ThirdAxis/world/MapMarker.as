package world {

	/** Something placed in a map cell by the level file (start, warden, key, door, exit...), at the cell centre. */
	public class MapMarker {

		public var kind: String;
		public var col: int;
		public var row: int;
		public var x: Number;
		public var z: Number;

		public function MapMarker(kind: String, col: int, row: int, x: Number, z: Number) {
			this.kind = kind;
			this.col = col;
			this.row = row;
			this.x = x;
			this.z = z;
		}
	}
}
