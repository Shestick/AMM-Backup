package ui {

	import flash.net.SharedObject;

	/**
	 * Player settings, kept between runs in a local SharedObject.
	 * Volumes and sensitivity are stored as slider positions 0..1; conversions live here, not in the screens.
	 */
	public class Settings {

		private static const SAVE_NAME: String = "ThirdAxisSettings";
		private static const SENSITIVITY_MID: Number = 0.003; // radians per pixel at the slider's middle
		private static const SENSITIVITY_SPAN: Number = 4;    // factor from the middle to either end

		public var music: Number = 0.8;
		public var effects: Number = 0.8;
		public var voice: Number = 0.8;
		public var sensitivity: Number = 0.5; // slider position; 0.5 -> 0.003 rad/px
		public var mute: Boolean = false;
		public var reduceFlashes: Boolean = false;

		/**
		 * Mouse look speed, exponential in the slider: MID * SPAN^(2s - 1), i.e. 0.00075 .. 0.003 .. 0.012 rad/px.
		 * Equal slider steps give equal ratios (we feel speed changes as ratios), and the whole range is 16x.
		 */
		public function get radiansPerPixel(): Number {
			return SENSITIVITY_MID * Math.pow(SENSITIVITY_SPAN, 2 * sensitivity - 1);
		}

		/** Reads saved values; anything missing or broken keeps its default. */
		public function load(): void {
			try {
				var d: Object = SharedObject.getLocal(SAVE_NAME).data;
				music = readUnit(d.music, music);
				effects = readUnit(d.effects, effects);
				voice = readUnit(d.voice, voice);
				sensitivity = readUnit(d.sensitivity, sensitivity);
				if (d.mute is Boolean) mute = d.mute;
				if (d.reduceFlashes is Boolean) reduceFlashes = d.reduceFlashes;
			} catch (err: Error) {
				// no local storage available: defaults stay
			}
		}

		public function save(): void {
			try {
				var so: SharedObject = SharedObject.getLocal(SAVE_NAME);
				so.data.music = music;
				so.data.effects = effects;
				so.data.voice = voice;
				so.data.sensitivity = sensitivity;
				so.data.mute = mute;
				so.data.reduceFlashes = reduceFlashes;
				so.flush();
			} catch (err: Error) {
				// not fatal: settings just will not persist
			}
		}

		private static function readUnit(v: *, fallback: Number): Number {
			if (!(v is Number) || isNaN(v)) return fallback;
			return v < 0 ? 0 : (v > 1 ? 1 : v);
		}
	}
}
