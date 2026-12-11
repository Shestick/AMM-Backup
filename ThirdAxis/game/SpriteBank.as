package game {

	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.Loader;
	import flash.events.Event;
	import flash.events.IOErrorEvent;
	import flash.net.URLRequest;

	/**
	 * Sprite images loaded at runtime from assets/sprites/<name>.png (external content, not in the FLA library).
	 * Loaded once, one after another, and kept for the whole session.
	 */
	public class SpriteBank {

		private static const FOLDER: String = "assets/sprites/";

		private static var images: Object = {};
		private static var queue: Array;
		private static var doneHandler: Function;
		private static var failHandler: Function;
		private static var loader: Loader;
		private static var loadingName: String;

		/** Image by name, or null if not loaded. */
		public static function get(name: String): BitmapData {
			return images[name] as BitmapData;
		}

		/** Loads every missing name, then calls onDone(); onFail(message) on the first error. */
		public static function load(names: Array, onDone: Function, onFail: Function): void {
			queue = [];
			for each (var name: String in names) if (!images[name]) queue.push(name);
			doneHandler = onDone;
			failHandler = onFail;
			next();
		}

		private static function next(): void {
			if (queue.length == 0) {
				doneHandler();
				return;
			}
			loadingName = queue.shift();
			loader = new Loader();
			loader.contentLoaderInfo.addEventListener(Event.COMPLETE, onLoaded);
			loader.contentLoaderInfo.addEventListener(IOErrorEvent.IO_ERROR, onError);
			loader.load(new URLRequest(FOLDER + loadingName + ".png"));
		}

		private static function onLoaded(e: Event): void {
			images[loadingName] = Bitmap(loader.content).bitmapData;
			next();
		}

		private static function onError(e: IOErrorEvent): void {
			failHandler("Could not load sprite " + FOLDER + loadingName + ".png");
		}
	}
}
