package tools.snapshot {

	import engine.Camera;
	import engine.Vec3;

	import flash.desktop.NativeApplication;
	import flash.display.BitmapData;
	import flash.display.PNGEncoderOptions;
	import flash.display.Shape;
	import flash.display.Sprite;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.geom.Rectangle;
	import flash.utils.ByteArray;
	import flash.utils.getTimer;

	import game.Player;

	import world.GridMap;
	import world.GridRenderer;

	/**
	 * Development tool, not part of the game: renders the level from fixed camera poses into PNG files, so the
	 * renderer can be checked without playing. Run by tools/snapshot.sh; writes to the folder it is given.
	 */
	public class Snapshot extends Sprite {

		// col, row (cell centre), yaw (deg), pitch (deg); col/row may be fractional
		private static const POSES: Array = [
			[18.5, 27.5, 0, 0],      // start, looking north
			[18.5, 15.5, 0, 0],      // hub, looking north at the gate
			[18.5, 14.5, -90, 0],    // hub, looking west
			[11.5, 14.5, -90, 0],    // west door, looking into the pillar room
			[5.5, 24.5, 45, 0],      // shutter room
			[30.5, 12.5, 200, -20],  // crossfire room, looking back and down
			[9.62, 14.5, -45, 0],    // camera right at a wall corner (near-plane clipping)
		];

		public function Snapshot() {
			NativeApplication.nativeApplication.addEventListener("invoke", run);
		}

		private function run(e: Object): void {
			var outDir: File = new File(e.arguments[1]);
			var level: File = new File(e.arguments[0]);
			var fs: FileStream = new FileStream();
			fs.open(level, FileMode.READ);
			var map: GridMap = new GridMap(JSON.parse(fs.readUTFBytes(fs.bytesAvailable)));
			fs.close();

			var w: int = 1280, h: int = 720;
			var camera: Camera = new Camera(new Vec3(), Camera.focalFromFov(90, w), 10, w, h);
			var renderer: GridRenderer = new GridRenderer(map);
			var view: Shape = new Shape();
			var log: String = "";
			for (var i: int = 0; i < POSES.length; i++) {
				var p: Array = POSES[i];
				camera.position.set(p[0] * map.cellSize, Player.EYE_HEIGHT, (map.rows - p[1]) * map.cellSize);
				camera.setRotation(p[2] * Math.PI / 180, p[3] * Math.PI / 180);
				var t0: int = getTimer();
				for (var rep: int = 0; rep < 20; rep++) renderer.draw(view.graphics, camera);
				var ms: Number = (getTimer() - t0) / 20;
				var bmp: BitmapData = new BitmapData(w, h, false, GridRenderer.FOG_COLOR);
				bmp.draw(view);
				var png: ByteArray = bmp.encode(new Rectangle(0, 0, w, h), new PNGEncoderOptions(true));
				fs.open(outDir.resolvePath("pose" + i + ".png"), FileMode.WRITE);
				fs.writeBytes(png);
				fs.close();
				log += "pose" + i + " faces " + renderer.facesDrawn + " draw " + ms.toFixed(2) + " ms\n";
			}
			fs.open(outDir.resolvePath("log.txt"), FileMode.WRITE);
			fs.writeUTFBytes(log);
			fs.close();
			NativeApplication.nativeApplication.exit();
		}
	}
}
