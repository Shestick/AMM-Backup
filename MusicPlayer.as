package {

	import flash.events.Event;
	import flash.media.Sound;
	import flash.media.SoundChannel;
	import flash.media.SoundTransform;

	/** Looping background music with pause/resume. */
	public class MusicPlayer {

		private static const LOOPS: int = 9999;

		private var sound: Sound;
		private var volume: Number;
		private var channel: SoundChannel;
		private var pausedAt: Number = 0; // ms, within the current loop

		public function MusicPlayer(sound: Sound, volume: Number) {
			this.sound = sound;
			this.volume = volume;
		}

		/** Starts the loop from the beginning. */
		public function play(): void {
			startAt(0, LOOPS);
		}

		public function pause(): void {
			// position is within the current loop (it resets to 0 at each loop start)
			pausedAt = channel ? channel.position : 0;
			stop();
		}

		/**
		 * Sound.play(start, loops) restarts every loop at `start`, not at 0.
		 * So: play the rest of the track once, then return to the normal loop from the beginning.
		 */
		public function resume(): void {
			startAt(pausedAt, 0);
			if (channel) channel.addEventListener(Event.SOUND_COMPLETE, onResumedTrackComplete);
		}

		public function stop(): void {
			if (channel) {
				channel.removeEventListener(Event.SOUND_COMPLETE, onResumedTrackComplete);
				channel.stop();
				channel = null;
			}
		}

		private function onResumedTrackComplete(e: Event): void {
			play();
		}

		private function startAt(position: Number, loops: int): void {
			stop();
			channel = sound.play(position, loops);
			if (channel) channel.soundTransform = new SoundTransform(volume);
		}
	}
}
