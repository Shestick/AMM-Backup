package {

	import flash.display.*;
	import flash.geom.*;
	import flash.events.Event;


	public class Octahedron extends Sprite {

		private var gameWidth: int;
		private var gameHeight: int;
		private var pointWidth: Number = 3.0;
		private var pointHeight: Number = 3.0;

		private var projectileSpeed: Number = -10;

		public var location: Vec3;
		public var cleanY: Number;
		public var depth: Number; //for sorting ONLY

		private var scaleModifier: int = 60;
		private var scaleGrowModifier: int;
		private var widthModifier: Number = 2.0;

		public var isBreakable: Boolean = false;
		public var Collided: Boolean = false;
		private var edgeColor: uint;
		private var settings: GameSettings;
		private var difficulty: DifficultyManager;

		private var isWaving: Boolean;
		private var wavePhase: Number = Math.random() * Math.PI * 2; // phase
		private var waveAmplitude: Number = 25; // Y amplitude
		private var waveSpeed: Number = 3; // speed

		public var isRotating: Boolean = false;
		private var rotationAngle: Number = 0;
		private var rotationSpeed: Number = 2.0;

		private var rotatedVertices: Array = [];
		private var projectedVertices: Array = [];
		private var projectedShadowVertices: Array = [];

		public var isFreeRotating: Boolean = false;
		private var orientation: Quaternion = new Quaternion(1, 0, 0, 0);
		private var rotationAxis: Vec3;
		private var rotSpeed: Number = 2.0;
		private var deltaAngle: Number;
		private var deltaQ: Quaternion

		private var shadowVertex: Vec3 = new Vec3(0, 0, 0);
		private var shadowLocation: Vec3 = new Vec3(0, 0, 0);

		private var modelVertices: Array = [
			new Vec3(0, 1, 2), new Vec3(0, 1, -2), new Vec3(0, -1, 2), new Vec3(0, -1, -2),
			new Vec3(0, 2, 1), new Vec3(0, 2, -1), new Vec3(0, -2, 1), new Vec3(0, -2, -1),
			new Vec3(1, 0, 2), new Vec3(1, 0, -2), new Vec3(-1, 0, 2), new Vec3(-1, 0, -2),
			new Vec3(2, 0, 1), new Vec3(2, 0, -1), new Vec3(-2, 0, 1), new Vec3(-2, 0, -1),
			new Vec3(1, 2, 0), new Vec3(1, -2, 0), new Vec3(-1, 2, 0), new Vec3(-1, -2, 0),
			new Vec3(2, 1, 0), new Vec3(2, -1, 0), new Vec3(-2, 1, 0), new Vec3(-2, -1, 0),
		];

		/*private var modelVertices: Array = [
			new Vec3(0, 1, 2), new Vec3(0, -1, 2),
		]*/

		private var edges: Array = [
			0, 4, 0, 8, 0, 10, 1, 5, 1, 9, 1, 11,
			2, 6, 2, 8, 2, 10, 3, 7, 3, 9, 3, 11,
			4, 16, 4, 18, 5, 16, 5, 18, 6, 17, 6, 19,
			7, 17, 7, 19, 8, 12, 9, 13, 10, 14, 11, 15,
			12, 20, 12, 21, 13, 20, 13, 21, 14, 22, 14, 23,
			15, 22, 15, 23, 16, 20, 17, 21, 18, 22, 19, 23
		];

		/*private var edges: Array = [
			0, 1
		];*/

		public function Octahedron(settings: GameSettings, difficultyManager: DifficultyManager, startXYZ: Vec3, modifiedPrimaryColor : uint) {
			this.edgeColor = modifiedPrimaryColor;
/*			trace(edgeColor);*/
			this.settings = settings;
			this.difficulty = difficultyManager;
			this.location = startXYZ.clone();
			this.depth = location.z;
			this.cleanY = location.y;
			projectileSpeed = difficulty.currentSpeed;
			projectileSpeed = ProjectUtils.randomize(projectileSpeed, 0.05);
			this.isWaving = difficulty.isWaveEnabled;
			this.isRotating = difficulty.isRotating;
			this.isFreeRotating = difficulty.isFreeRotating;
			rotationAxis = new Vec3(
				Math.random() * 2 - 1,
				Math.random() * 2 - 1,
				Math.random() * 2 - 1
			);

			for (var k: int = 0; k < modelVertices.length; k++) {
				rotatedVertices.push(new Vec3(0, 0, 0));
			}

			drawOctahedron();
		}

		public function setBreakable(): void {
			isBreakable = true;
			edgeColor = settings.secondaryColor;
			scaleGrowModifier = 5;
		}

		public function incorrectCollision(): void {
			edgeColor = settings.tertiaryColor;
			scaleGrowModifier = -2;
		}

		private function quatsHandling() {

		}

		public function projectileUpdate(timeDiff: int): void { //To call from parent
			if (Collided) {
				scaleModifier *= (1 + timeDiff * scaleGrowModifier / 1000);
			}

			location.z += timeDiff * projectileSpeed / 1000;
			this.depth = location.z;

			if (isWaving) {
				wavePhase += timeDiff * waveSpeed / 1000;
				location.y = cleanY + Math.sin(wavePhase) * waveAmplitude;
			}

			if (isRotating) {
				rotationAngle += timeDiff * rotationSpeed / 1000;
			}

			if (isFreeRotating) {
				// free rotation angle
				deltaAngle = rotSpeed * timeDiff / 1000;

				// calculating quat for intended rotation
				deltaQ = Quaternion.fromAxisAngle(rotationAxis, deltaAngle);

				// applying this rotation to the base quat to preserve the rotation
				orientation.multiply(deltaQ);
			}

			graphics.clear();
			drawOctahedron();

			if (location.z <= (settings.screenDistance + 1) && location.z >= (settings.screenDistance - 1)) {
				dispatchEvent(new Event("inInteractZone"));
			}
		}

		private function drawOctahedron(): void {

			var cosA: Number = Math.cos(rotationAngle); // single rotation attribute for a whole mesh
			var sinA: Number = Math.sin(rotationAngle);

			for (var i: int = 0; i < modelVertices.length; i += 1) {
				var v: Vec3 = modelVertices[i];
				var rotV: Vec3 = rotatedVertices[i]

				if (isFreeRotating) {
					// Quat rotation
					orientation.rotateVec3(v, rotV);

				} else if (isRotating) {
					rotV.x = v.x * cosA - v.z * sinA;
					rotV.y = v.y;
					rotV.z = v.x * sinA + v.z * cosA;
				} else {
					rotV.x = v.x;
					rotV.y = v.y;
					rotV.z = v.z;
				}

				var tmpP: Point = ProjectUtils.toScreen(rotV, location, scaleModifier, widthModifier, settings);
				/*trace(tmpP.x, tmpP.y);*/
				projectedVertices.push(tmpP);

				this.graphics.beginFill(0x000000);
				this.graphics.drawRect(tmpP.x - pointWidth / 2, tmpP.y - pointWidth / 2, pointWidth, pointHeight);
				this.graphics.endFill();
			}

			this.graphics.lineStyle(2, edgeColor);
			/*trace("!!!", projectedVertices[1], projectedVertices[1].x, projectedVertices[1].y)*/
			for (var j: int = 0; j < edges.length; j += 2) {
				var point1: int = edges[j];
				var point2: int = edges[j + 1];
				/*trace(point1, projectedVertices[point1], point2, projectedVertices[point2]);*/
				drawLine(projectedVertices[point1], projectedVertices[point2]);
			}
			projectedVertices.length = 0;
			drawShadow();
		}

		private function drawShadow(): void {
			/*trace("!");*/
			shadowLocation.x = location.x;
			shadowLocation.y = settings.floorY;
			shadowLocation.z = location.z;

			for (var i: int = 0; i < modelVertices.length; i += 1) {
				shadowVertex.set(rotatedVertices[i].x, 0, rotatedVertices[i].z);
				var tmpPSh: Point = ProjectUtils.toScreen(shadowVertex, shadowLocation, scaleModifier, widthModifier, settings);
				/*trace(tmpP.x, tmpP.y);*/
				projectedShadowVertices.push(tmpPSh);

				/*this.graphics.beginFill(0x000000);
				this.graphics.drawRect(tmpPSh.x - pointWidth / 4, tmpPSh.y - pointWidth / 4, pointWidth / 2, pointHeight / 2);
				this.graphics.endFill();*/
			}

			this.graphics.lineStyle(1, edgeColor, 0.2);
			/*trace("!!!", projectedVertices[1], projectedVertices[1].x, projectedVertices[1].y)*/
			for (var j: int = 0; j < edges.length; j += 2) {
				var point1: int = edges[j];
				var point2: int = edges[j + 1];
				/*trace(point1, projectedVertices[point1], point2, projectedVertices[point2]);*/
				drawLine(projectedShadowVertices[point1], projectedShadowVertices[point2]);
			}
			projectedShadowVertices.length = 0;
		}

		private function drawLine(point1: Point, point2: Point) {
			/*			trace(point1, point2);*/
			graphics.moveTo(point1.x, point1.y);
			graphics.lineTo(point2.x, point2.y);
		}
	}
}