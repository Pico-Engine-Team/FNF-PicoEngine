package funkin.states.stages;

import funkin.play.Song;
import funkin.data.objects.CharactersData as Character;
import funkin.modding.scripting.psychlua.ModchartSprite;

import openfl.utils.Assets;
import haxe.Json;

typedef StageFile = {
	var directory:String;
	var defaultZoom:Float;
	@:optional var isPixelStage:Null<Bool>;
	var stageUI:String;
	@:optional var characters:StageCharactersData;

	var boyfriend:Array<Float>;
	var girlfriend:Array<Float>;
	var opponent:Array<Float>;
	var hide_girlfriend:Bool;

	var camera_boyfriend:Array<Float>;
	var camera_opponent:Array<Float>;
	var camera_girlfriend:Array<Float>;
	var camera_speed:Null<Float>;

	@:optional var preload:Dynamic;
	@:optional var objects:Array<Dynamic>;
	@:optional var _editorMeta:Dynamic;
	/** Pico new format aliases (mapped on load) */
	@:optional var stage_directory:String;
	@:optional var default_cameraZoom:Float;
	@:optional var camera_ScrollSpeed:Float;
	@:optional var ratingsOffsets:Array<Dynamic>;
	@:optional var ratingsOffset:Array<Dynamic>;
	/** preload_objects map path → frames (mapped to preload) */
	@:optional var preload_objects:Dynamic;
	/** stage_objects array (or single object) → objects */
	@:optional var stage_objects:Dynamic;
	/**
	 * true  = character drawn IN FRONT of stage_objects
	 * false = character drawn BEHIND stage_objects
	 * Keys: boyfriend / bf / player, gf / girlfriend, dad / opponent
	 */
	@:optional var characters_stage:Dynamic;
}

typedef StageCharactersData = {
	@:optional var bf:StageCharacterData;
	@:optional var dad:StageCharacterData;
	@:optional var gf:StageCharacterData;
}

typedef StageCharacterData = {
	var zIndex:Int;
	var position:Array<Float>;
	var cameraOffsets:Array<Float>;
	/** New format aliases */
	@:optional var positionOffsets:Array<Float>;
	@:optional var cameraPosition:Array<Float>;
	@:optional var Girlfriend_Hide:Bool;
}

enum abstract LoadFilters(Int) from Int from UInt to Int to UInt
{
	var LOW_QUALITY:Int = (1 << 0);
	var HIGH_QUALITY:Int = (1 << 1);

	var STORY_MODE:Int = (1 << 2);
	var FREEPLAY:Int = (1 << 3);
}

class StageData
{
	public static function dummy():StageFile
	{
		return {
			directory: "",
			defaultZoom: 0.9,
			stageUI: "normal",
			characters: {
				bf: {
					zIndex: 300,
					position: [989.5, 885],
					cameraOffsets: [-100, -100]
				},
				dad: {
					zIndex: 200,
					position: [335, 885],
					cameraOffsets: [150, -100]
				},
				gf: {
					zIndex: 100,
					cameraOffsets: [0, 0],
					position: [751.5, 787]
				}
			},

			boyfriend: [989.5, 885],
			opponent: [335, 885],
			girlfriend: [751.5, 787],
			hide_girlfriend: false,

			camera_boyfriend: [-100, -100],
			camera_opponent: [150, -100],
			camera_girlfriend: [0, 0],
			camera_speed: 1,

			_editorMeta: {
				boyfriend: "bf",
				dad: "dad",
				gf: "gf",
			}
		};
	}

	public static var forceNextDirectory:String = null;
	public static function loadDirectory(SONG:SwagSong)
	{
		var stage:String = '';
		if(SONG.stage != null)
			stage = SONG.stage;
		else if(Song.loadedSongName != null)
		{
			stage = vanillaSongStage(Paths.formatToSongPath(Song.loadedSongName));
		}
		else
			stage = 'mainStage';

		var stageFile:StageFile = getStageFile(stage);
		forceNextDirectory = (stageFile != null) ? stageFile.directory : ''; // Preventing crashes
	}
	/**
	 * V-Slice stage names (metadata/vanillaSongStage) vs Psych stage JSON
	 * file names on disk. Without this map, "mainStage" never finds
	 * stage.json and silently falls back to dummy() (no objects, wrong
	 * positions, directory ""), while "stage" loads the JSON but matches
	 * no hardcoded stage class. Exact name is always tried first.
	 */
	public static function stageJsonAlias(stage:String):String
	{
		return switch(stage)
		{
			case 'mainStage': 'stage';
			case 'mainStageErect': 'stage-erect';
			case 'spookyMansion': 'spooky';
			case 'phillyTrain': 'philly';
			case 'limoRide': 'limo';
			case 'mallXmas': 'mall';
			case 'mallXmasEvil': 'mallEvil';
			case 'tankmanBattlefield': 'tank';
			case 'tankReteke': 'tank-retake';
			default: null;
		}
	}

	public static function getStageFile(stage:String):StageFile
	{
		if(stage == null || stage.trim().length < 1)
			stage = 'mainStage';

		var candidates:Array<String> = [stage];
		var alias:String = stageJsonAlias(stage);
		if(alias != null && alias != stage)
			candidates.push(alias);

		var tried:Array<String> = [];
		for(candidate in candidates)
		{
			try
			{
				var path:String = Paths.getPath('data/stages/' + candidate + '.json', TEXT, null, true);
				tried.push(path);
				// Disk first (mods/loose files), then build assets:
				// base_game is renamed to assets/ in the build, so a stage
				// JSON may exist only inside OpenFL assets, not on disk.
				// list.txt/directory/preload are NOT required to load.
				#if sys
				if(FileSystem.exists(path))
					return normalizeStageFile(cast tjson.TJSON.parse(File.getContent(path)));
				#end
				if(Assets.exists(path, TEXT))
					return normalizeStageFile(cast tjson.TJSON.parse(Assets.getText(path)));
			}
			catch(e:Dynamic)
			{
				trace('[StageData] Failed to load stage "' + candidate + '": ' + e);
			}
		}
		trace('[StageData] Stage "' + stage + '" not found, tried: ' + tried.join(', ')
			+ ' - using dummy stage (no background objects). '
			+ 'Check the stage name in metadata/chart and that data/stages/'
			+ stage + '.json exists in shared, base_game or the mod.');
		return dummy();
	}

	/**
	 * Normalize stage JSON for runtime (PlayState) and editors.
	 * Accepts Psych StageFile + Pico new format:
	 *   stage_directory, default_cameraZoom, camera_ScrollSpeed, ratingsOffsets,
	 *   characters.{bf|gf|dad}.{positionOffsets, cameraPosition, Girlfriend_Hide},
	 *   preload / preload_objects, stage_objects, characters_stage (inFront true/false)
	 */
	static function normalizeStageFile(stage:StageFile):StageFile
	{
		if(stage == null) return dummy();

		mapNewStageFormat(stage);

		// directory is optional: missing/null means shared assets
		if(stage.directory == null)
			stage.directory = '';
		stage.defaultZoom = floatField(stage.defaultZoom, 0.9);
		stage.camera_speed = stage.camera_speed != null ? floatField(stage.camera_speed, 1) : 1;
		if(stage.stageUI == null || Std.string(stage.stageUI).trim().length < 1)
			stage.stageUI = 'normal';
		normalizeStageCharacters(stage);

		stage.boyfriend = normalizePoint(stage.boyfriend, [770, 100]);
		stage.girlfriend = normalizePoint(stage.girlfriend, [400, 130]);
		stage.opponent = normalizePoint(stage.opponent, [100, 100]);
		stage.camera_boyfriend = normalizePoint(stage.camera_boyfriend, [0, 0]);
		stage.camera_opponent = normalizePoint(stage.camera_opponent, [0, 0]);
		stage.camera_girlfriend = normalizePoint(stage.camera_girlfriend, [0, 0]);

		if(stage.objects != null)
		{
			for(object in stage.objects)
				normalizeStageObject(object);
		}
		return stage;
	}

	/**
	 * Map Pico new stage JSON keys onto Psych StageFile fields (in-place).
	 * Safe to call on already-Psych stages (no-op when fields already set).
	 */
	public static function mapNewStageFormat(json:Dynamic):Void
	{
		if(json == null) return;

		// stage_directory → directory
		var dir:Dynamic = Reflect.field(json, 'directory');
		if((dir == null || Std.string(dir).trim().length < 1) && Reflect.hasField(json, 'stage_directory'))
			Reflect.setField(json, 'directory', Reflect.field(json, 'stage_directory'));

		// default_cameraZoom → defaultZoom
		if(Reflect.field(json, 'defaultZoom') == null && Reflect.hasField(json, 'default_cameraZoom'))
			Reflect.setField(json, 'defaultZoom', Reflect.field(json, 'default_cameraZoom'));

		// camera_ScrollSpeed → camera_speed
		if(Reflect.field(json, 'camera_speed') == null && Reflect.hasField(json, 'camera_ScrollSpeed'))
			Reflect.setField(json, 'camera_speed', Reflect.field(json, 'camera_ScrollSpeed'));

		// ratingsOffsets → ratingsOffset
		if(Reflect.field(json, 'ratingsOffset') == null && Reflect.hasField(json, 'ratingsOffsets'))
			Reflect.setField(json, 'ratingsOffset', Reflect.field(json, 'ratingsOffsets'));

		// preload_objects → preload  (map of asset path → frames / count)
		if(Reflect.field(json, 'preload') == null && Reflect.hasField(json, 'preload_objects'))
			Reflect.setField(json, 'preload', Reflect.field(json, 'preload_objects'));

		// stage_objects → objects (Psych-compatible sprite list)
		if(Reflect.field(json, 'objects') == null && Reflect.hasField(json, 'stage_objects'))
		{
			var mapped:Array<Dynamic> = mapStageObjectsToPsych(Reflect.field(json, 'stage_objects'));
			// Layer characters via characters_stage (true = in front of objects, false = behind)
			mapped = applyCharactersStageLayering(mapped, Reflect.field(json, 'characters_stage'));
			Reflect.setField(json, 'objects', mapped);
		}
		else if(Reflect.field(json, 'objects') != null && Reflect.hasField(json, 'characters_stage'))
		{
			// Already has objects: still apply layering markers if none present
			var objs:Array<Dynamic> = cast Reflect.field(json, 'objects');
			if(objs != null && !objectsListHasCharacterMarkers(objs))
			{
				objs = applyCharactersStageLayering(objs, Reflect.field(json, 'characters_stage'));
				Reflect.setField(json, 'objects', objs);
			}
		}

		// characters block (new format)
		var chars:Dynamic = Reflect.field(json, 'characters');
		if(chars != null && Type.typeof(chars) == TObject)
		{
			// Detect Pico-style characters (has positionOffsets / cameraPosition) vs V-Slice StageCharactersData (has position / zIndex)
			function isPicoChar(c:Dynamic):Bool
			{
				if(c == null) return false;
				return Reflect.hasField(c, 'positionOffsets') || Reflect.hasField(c, 'cameraPosition')
					|| Reflect.hasField(c, 'Girlfriend_Hide') || Reflect.hasField(c, 'hide');
			}

			var bf:Dynamic = Reflect.field(chars, 'bf');
			if(bf == null) bf = Reflect.field(chars, 'boyfriend');
			if(bf == null) bf = Reflect.field(chars, 'player');

			var gf:Dynamic = Reflect.field(chars, 'gf');
			if(gf == null) gf = Reflect.field(chars, 'girlfriend');

			var dad:Dynamic = Reflect.field(chars, 'dad');
			if(dad == null) dad = Reflect.field(chars, 'opponent');

			// Only remap when Pico keys present (avoid breaking V-Slice characters.position)
			if(isPicoChar(bf) || isPicoChar(gf) || isPicoChar(dad))
			{
				if(bf != null)
				{
					var pos:Dynamic = Reflect.field(bf, 'positionOffsets');
					if(pos == null) pos = Reflect.field(bf, 'position');
					if(pos != null && Reflect.field(json, 'boyfriend') == null)
						Reflect.setField(json, 'boyfriend', pos);
					var cam:Dynamic = Reflect.field(bf, 'cameraPosition');
					if(cam == null) cam = Reflect.field(bf, 'cameraOffsets');
					if(cam == null) cam = Reflect.field(bf, 'camera');
					if(cam != null && Reflect.field(json, 'camera_boyfriend') == null)
						Reflect.setField(json, 'camera_boyfriend', cam);
					// Also write into characters.bf.position for normalizeStageCharacters
					if(pos != null) Reflect.setField(bf, 'position', pos);
					if(cam != null) Reflect.setField(bf, 'cameraOffsets', cam);
				}
				if(gf != null)
				{
					var posG:Dynamic = Reflect.field(gf, 'positionOffsets');
					if(posG == null) posG = Reflect.field(gf, 'position');
					if(posG != null && Reflect.field(json, 'girlfriend') == null)
						Reflect.setField(json, 'girlfriend', posG);
					var camG:Dynamic = Reflect.field(gf, 'cameraPosition');
					if(camG == null) camG = Reflect.field(gf, 'cameraOffsets');
					if(camG == null) camG = Reflect.field(gf, 'camera');
					if(camG != null && Reflect.field(json, 'camera_girlfriend') == null)
						Reflect.setField(json, 'camera_girlfriend', camG);
					if(posG != null) Reflect.setField(gf, 'position', posG);
					if(camG != null) Reflect.setField(gf, 'cameraOffsets', camG);

					if(Reflect.field(json, 'hide_girlfriend') == null || Reflect.field(json, 'hide_girlfriend') == false)
					{
						if(Reflect.hasField(gf, 'Girlfriend_Hide'))
							Reflect.setField(json, 'hide_girlfriend', Reflect.field(gf, 'Girlfriend_Hide') == true);
						else if(Reflect.hasField(gf, 'hide'))
							Reflect.setField(json, 'hide_girlfriend', Reflect.field(gf, 'hide') == true);
					}
				}
				if(dad != null)
				{
					var posD:Dynamic = Reflect.field(dad, 'positionOffsets');
					if(posD == null) posD = Reflect.field(dad, 'position');
					if(posD != null && Reflect.field(json, 'opponent') == null)
						Reflect.setField(json, 'opponent', posD);
					var camD:Dynamic = Reflect.field(dad, 'cameraPosition');
					if(camD == null) camD = Reflect.field(dad, 'cameraOffsets');
					if(camD == null) camD = Reflect.field(dad, 'camera');
					if(camD != null && Reflect.field(json, 'camera_opponent') == null)
						Reflect.setField(json, 'camera_opponent', camD);
					if(posD != null) Reflect.setField(dad, 'position', posD);
					if(camD != null) Reflect.setField(dad, 'cameraOffsets', camD);
				}
			}

			// preload nested under characters by mistake
			if(Reflect.field(json, 'preload') == null && Reflect.hasField(chars, 'preload'))
				Reflect.setField(json, 'preload', Reflect.field(chars, 'preload'));
		}
	}

	static function normalizeStageCharacters(stage:StageFile):Void
	{
		if(stage.characters == null)
		{
			stage.characters = {
				bf: createStageCharacter(300, stage.boyfriend, stage.camera_boyfriend, [770, 100], [0, 0]),
				dad: createStageCharacter(200, stage.opponent, stage.camera_opponent, [100, 100], [0, 0]),
				gf: createStageCharacter(100, stage.girlfriend, stage.camera_girlfriend, [400, 130], [0, 0])
			};
			return;
		}

		stage.characters.bf = normalizeStageCharacter(stage.characters.bf, 300, [770, 100], [0, 0]);
		stage.characters.dad = normalizeStageCharacter(stage.characters.dad, 200, [100, 100], [0, 0]);
		stage.characters.gf = normalizeStageCharacter(stage.characters.gf, 100, [400, 130], [0, 0]);

		stage.boyfriend = stage.characters.bf.position.copy();
		stage.opponent = stage.characters.dad.position.copy();
		stage.girlfriend = stage.characters.gf.position.copy();
		stage.camera_boyfriend = stage.characters.bf.cameraOffsets.copy();
		stage.camera_opponent = stage.characters.dad.cameraOffsets.copy();
		stage.camera_girlfriend = stage.characters.gf.cameraOffsets.copy();
	}

	static function createStageCharacter(zIndex:Int, position:Dynamic, cameraOffsets:Dynamic, fallbackPosition:Array<Float>, fallbackCamera:Array<Float>):StageCharacterData
	{
		return {
			zIndex: zIndex,
			position: normalizePoint(position, fallbackPosition),
			cameraOffsets: normalizePoint(cameraOffsets, fallbackCamera)
		};
	}

	static function normalizeStageCharacter(character:StageCharacterData, zIndex:Int, fallbackPosition:Array<Float>, fallbackCamera:Array<Float>):StageCharacterData
	{
		if(character == null)
			return createStageCharacter(zIndex, null, null, fallbackPosition, fallbackCamera);

		// Prefer position; fall back to positionOffsets (new Pico format)
		var posRaw:Dynamic = character.position;
		if(posRaw == null && Reflect.hasField(character, 'positionOffsets'))
			posRaw = Reflect.field(character, 'positionOffsets');

		var camRaw:Dynamic = character.cameraOffsets;
		if(camRaw == null && Reflect.hasField(character, 'cameraPosition'))
			camRaw = Reflect.field(character, 'cameraPosition');

		return {
			zIndex: Std.int(floatField(character.zIndex, zIndex)),
			position: normalizePoint(posRaw, fallbackPosition),
			cameraOffsets: normalizePoint(camRaw, fallbackCamera)
		};
	}

	static function normalizeStageObject(object:Dynamic):Void
	{
		if(object == null) return;

		for(field in ['x', 'y', 'alpha', 'angle'])
		{
			var value:Dynamic = Reflect.field(object, field);
			if(value != null)
				Reflect.setField(object, field, floatField(value, field == 'alpha' ? 1 : 0));
		}

		var scale:Dynamic = Reflect.field(object, 'scale');
		Reflect.setField(object, 'scale', normalizePoint(scale, [1, 1]));

		var scroll:Dynamic = Reflect.field(object, 'scroll');
		Reflect.setField(object, 'scroll', normalizePoint(scroll, [1, 1]));

		var filters:Dynamic = Reflect.field(object, 'filters');
		if(filters != null)
		{
			var parsed:Float = floatField(filters, LOW_QUALITY | HIGH_QUALITY);
			Reflect.setField(object, 'filters', Std.int(parsed));
		}
	}

	static function normalizePoint(value:Dynamic, fallback:Array<Float>):Array<Float>
	{
		if(value == null) return fallback.copy();

		if(Std.isOfType(value, Array))
		{
			var array:Array<Dynamic> = cast value;
			return [
				array.length > 0 ? floatField(array[0], fallback[0]) : fallback[0],
				array.length > 1 ? floatField(array[1], fallback[1]) : fallback[1]
			];
		}

		var text:String = Std.string(value).replace(';', ',').replace('|', ',');
		var split:Array<String> = text.contains(',') ? text.split(',') : text.split(' ');
		if(split.length > 1)
			return [floatField(split[0], fallback[0]), floatField(split[1], fallback[1])];

		return fallback.copy();
	}

	static function floatField(value:Dynamic, fallback:Float):Float
	{
		if(value == null) return fallback;
		var parsed:Float = Std.parseFloat(Std.string(value).trim());
		return Math.isNaN(parsed) ? fallback : parsed;
	}


	/**
	 * Convert Pico stage_objects (array or single object) into Psych objects[] entries.
	 * New fields:
	 *   name, assetPath, position [x,y], scale, scroll, animType (sparrow|packer|image|sprite), animations[]
	 * Maps to Psych: type, name, image, x, y, scale, scroll, animations
	 */
	public static function mapStageObjectsToPsych(raw:Dynamic):Array<Dynamic>
	{
		var out:Array<Dynamic> = [];
		if(raw == null) return out;

		var list:Array<Dynamic> = [];
		if(Std.isOfType(raw, Array))
			list = cast raw;
		else
			list = [raw]; // single object allowed

		for (entry in list)
		{
			if(entry == null) continue;
			var psych:Dynamic = convertOneStageObject(entry);
			if(psych != null) out.push(psych);
		}
		return out;
	}

	static function convertOneStageObject(entry:Dynamic):Dynamic
	{
		if(entry == null) return null;

		// Already Psych-style (has type + image)
		var existingType:Dynamic = Reflect.field(entry, 'type');
		if(existingType != null && (Reflect.hasField(entry, 'image') || Reflect.hasField(entry, 'x')))
			return entry;

		var name:String = fieldStr(entry, 'name', 'stage_object');
		var assetPath:String = fieldStr(entry, 'assetPath', fieldStr(entry, 'image', ''));
		var animType:String = fieldStr(entry, 'animType', fieldStr(entry, 'type', 'sprite')).toLowerCase();

		var pos:Array<Float> = normalizePoint(Reflect.field(entry, 'position'), [0, 0]);
		if(Reflect.hasField(entry, 'x') || Reflect.hasField(entry, 'y'))
		{
			pos[0] = floatField(Reflect.field(entry, 'x'), pos[0]);
			pos[1] = floatField(Reflect.field(entry, 'y'), pos[1]);
		}

		var scale:Array<Float> = normalizePoint(Reflect.field(entry, 'scale'), [1, 1]);
		var scroll:Array<Float> = normalizePoint(Reflect.field(entry, 'scroll'), [1, 1]);

		var psychType:String = 'sprite';
		switch(animType)
		{
			case 'sparrow', 'packer', 'atlas', 'animated', 'animatedsprite':
				psychType = 'animatedSprite';
			case 'square':
				psychType = 'square';
			default:
				// image / sprite / static
				var anims:Dynamic = Reflect.field(entry, 'animations');
				if(anims != null && Std.isOfType(anims, Array) && (cast anims:Array<Dynamic>).length > 0)
					psychType = 'animatedSprite';
				else
					psychType = 'sprite';
		}

		var result:Dynamic = {
			type: psychType,
			name: name,
			image: assetPath,
			x: pos[0],
			y: pos[1],
			scale: scale,
			scroll: scroll
		};

		// Optional props
		if(Reflect.hasField(entry, 'alpha')) Reflect.setField(result, 'alpha', floatField(Reflect.field(entry, 'alpha'), 1));
		if(Reflect.hasField(entry, 'angle')) Reflect.setField(result, 'angle', floatField(Reflect.field(entry, 'angle'), 0));
		if(Reflect.hasField(entry, 'color')) Reflect.setField(result, 'color', Reflect.field(entry, 'color'));
		if(Reflect.hasField(entry, 'antialiasing')) Reflect.setField(result, 'antialiasing', Reflect.field(entry, 'antialiasing'));
		if(Reflect.hasField(entry, 'flipX')) Reflect.setField(result, 'flipX', Reflect.field(entry, 'flipX'));
		if(Reflect.hasField(entry, 'flipY')) Reflect.setField(result, 'flipY', Reflect.field(entry, 'flipY'));
		if(Reflect.hasField(entry, 'filters')) Reflect.setField(result, 'filters', Reflect.field(entry, 'filters'));
		if(Reflect.hasField(entry, 'firstAnimation')) Reflect.setField(result, 'firstAnimation', Reflect.field(entry, 'firstAnimation'));

		var animsRaw:Dynamic = Reflect.field(entry, 'animations');
		if(animsRaw != null)
			Reflect.setField(result, 'animations', animsRaw);

		return result;
	}

	static function fieldStr(obj:Dynamic, key:String, fallback:String):String
	{
		if(obj == null || !Reflect.hasField(obj, key)) return fallback;
		var v:Dynamic = Reflect.field(obj, key);
		if(v == null) return fallback;
		var s:String = Std.string(v).trim();
		return s.length > 0 ? s : fallback;
	}

	static function objectsListHasCharacterMarkers(list:Array<Dynamic>):Bool
	{
		if(list == null) return false;
		for (o in list)
		{
			if(o == null) continue;
			var t:String = Std.string(Reflect.field(o, 'type')).toLowerCase();
			if(t == 'gf' || t == 'gfgroup' || t == 'dad' || t == 'dadgroup'
				|| t == 'boyfriend' || t == 'boyfriendgroup')
				return true;
		}
		return false;
	}

	/**
	 * characters_stage:
	 *   true  → character in FRONT of stage objects
	 *   false → character BEHIND stage objects
	 *
	 * Accepted shapes:
	 *   "boyfriend": true
	 *   "boyfriend": { "inFront": true, "character": "bf" }
	 *   "boyfriend": "bf"   (name only → default inFront true)
	 */
	public static function applyCharactersStageLayering(objects:Array<Dynamic>, charactersStage:Dynamic):Array<Dynamic>
	{
		if(objects == null) objects = [];
		if(charactersStage == null) return objects;

		var behind:Array<Dynamic> = [];
		var front:Array<Dynamic> = [];

		function readInFront(key:String, alt:String, defaultFront:Bool):Bool
		{
			var raw:Dynamic = Reflect.field(charactersStage, key);
			if(raw == null) raw = Reflect.field(charactersStage, alt);
			if(raw == null) return defaultFront;
			if(Std.isOfType(raw, Bool)) return raw == true;
			// string "true"/"false"
			if(Std.isOfType(raw, String))
			{
				var s:String = Std.string(raw).trim().toLowerCase();
				if(s == 'true' || s == '1' || s == 'front') return true;
				if(s == 'false' || s == '0' || s == 'behind' || s == 'back') return false;
				// bare character name → default front
				return defaultFront;
			}
			// object { inFront: bool } or { front: bool }
			if(Type.typeof(raw) == TObject)
			{
				if(Reflect.hasField(raw, 'inFront')) return Reflect.field(raw, 'inFront') == true;
				if(Reflect.hasField(raw, 'front')) return Reflect.field(raw, 'front') == true;
				if(Reflect.hasField(raw, 'behind')) return Reflect.field(raw, 'behind') != true;
			}
			return defaultFront;
		}

		// Defaults: gf behind, dad/bf in front (common stage layout)
		var gfFront:Bool = readInFront('gf', 'girlfriend', false);
		var dadFront:Bool = readInFront('dad', 'opponent', true);
		var bfFront:Bool = readInFront('boyfriend', 'bf', true);
		// also accept "player"
		if(Reflect.hasField(charactersStage, 'player'))
			bfFront = readInFront('player', 'boyfriend', bfFront);

		function marker(type:String):Dynamic
			return { type: type, name: type };

		if(!gfFront) behind.push(marker('gf'));
		if(!dadFront) behind.push(marker('dad'));
		if(!bfFront) behind.push(marker('boyfriend'));

		if(gfFront) front.push(marker('gf'));
		if(dadFront) front.push(marker('dad'));
		if(bfFront) front.push(marker('boyfriend'));

		var result:Array<Dynamic> = [];
		for (b in behind) result.push(b);
		for (o in objects) result.push(o);
		for (f in front) result.push(f);
		return result;
	}

	public static function vanillaStage(songName):String
	{
		switch (songName)
		{
			case 'spookeez' | 'south' | 'monster':
				return 'spookyMansion';
			case 'pico' | 'philly-nice' | 'blammed':
				return 'phillyTrain';
			case 'satin-panties' | 'high' | 'milf':
				return 'limoRide';
			case 'cocoa' | 'eggnog':
				return 'mallXmas';
			case 'winter-horrorland':
				return 'mallXmasEvil';
			case 'senpai' | 'roses':
				return 'school';
			case 'thorns':
				return 'schoolEvil';
			case 'ugh' | 'guns' | 'stress':
				return 'tankmanBattlefield';
			case 'darnell' | 'lit-up' | '2hot':
				return 'phillyStreets';
			case 'blazin':
				return 'phillyBlazin';
		}
		return 'mainStage';
	}

	public static function vanillaSongStage(songName:String):String
	{
		if(songName != null && StringTools.endsWith(songName, '-erect'))
			return vanillaErectStage(songName);
		return vanillaStage(songName);
	}

	public static function vanillaErectStage(songName):String
	{
		switch (songName)
		{
			case 'darnell-erect' | 'lit-up-erect' | '2hot-erect':
				return 'phillyStreetsErect';
		}
		return 'mainStageErect';
	}

	public static var reservedNames:Array<String> = ['gf', 'gfGroup', 'dad', 'dadGroup', 'boyfriend', 'boyfriendGroup']; //blocks these names from being used on stage editor's name input text
	public static function addObjectsToState(objectList:Array<Dynamic>, gf:FlxSprite, dad:FlxSprite, boyfriend:FlxSprite, ?group:Dynamic = null, ?ignoreFilters:Bool = false)
	{
		var addedObjects:Map<String, FlxSprite> = [];
		for (num => data in objectList)
		{
			if(data == null) continue;
			// Key by name (string) — exists(data) with object key never worked correctly
			var objName:String = Reflect.hasField(data, 'name') ? Std.string(Reflect.field(data, 'name')) : null;
			if(objName != null && objName.length > 0 && addedObjects.exists(objName)) continue;

			switch(data.type)
			{
				case 'gf', 'gfGroup':
					if(gf != null)
					{
						gf.ID = num; 
						if (group != null) group.add(gf);
						addedObjects.set('gf', gf);
					}
				case 'dad', 'dadGroup':
					if(dad != null)
					{
						dad.ID = num;
						if (group != null) group.add(dad);
						addedObjects.set('dad', dad);
					}
				case 'boyfriend', 'boyfriendGroup':
					if(boyfriend != null)
					{
						boyfriend.ID = num;
						if (group != null) group.add(boyfriend);
						addedObjects.set('boyfriend', boyfriend);
					}

				case 'square', 'sprite', 'animatedSprite':
					if(!ignoreFilters && !validateVisibility(data.filters)) continue;

					var spr:ModchartSprite = new ModchartSprite(data.x, data.y);
					spr.ID = num;
					if(data.type != 'square')
					{
						if(data.type == 'sprite')
							spr.loadGraphic(Paths.image(data.image));
						else
							spr.frames = Paths.getAtlas(data.image);
						
						if(data.type == 'animatedSprite' && data.animations != null)
						{
							var anims:Array<Dynamic> = cast data.animations;
							for (anim in anims)
							{
								if(anim == null) continue;
								var animName:String = anim.anim != null ? Std.string(anim.anim) : null;
								var prefix:String = anim.name != null ? Std.string(anim.name) : animName;
								if(animName == null || animName.length < 1 || prefix == null || prefix.length < 1)
									continue;
								var fps:Int = 24;
								if(anim.fps != null)
								{
									var pf:Null<Int> = Std.parseInt(Std.string(anim.fps));
									if(pf != null && pf > 0) fps = pf;
								}
								var loop:Bool = anim.loop == true;
								if(anim.indices == null || anim.indices.length < 1)
									spr.animation.addByPrefix(animName, prefix, fps, loop);
								else
									spr.animation.addByIndices(animName, prefix, anim.indices, '', fps, loop);

								if(anim.offsets != null && Std.isOfType(anim.offsets, Array))
								{
									var oa:Array<Dynamic> = cast anim.offsets;
									var ox:Float = oa.length > 0 ? Std.parseFloat(Std.string(oa[0])) : 0;
									var oy:Float = oa.length > 1 ? Std.parseFloat(Std.string(oa[1])) : 0;
									if(Math.isNaN(ox)) ox = 0;
									if(Math.isNaN(oy)) oy = 0;
									spr.addOffset(animName, ox, oy);
								}

								if(spr.animation.curAnim == null || data.firstAnimation == animName)
									spr.playAnim(animName, true);
							}
						}
						for (varName in ['antialiasing', 'flipX', 'flipY'])
						{
							var dat:Dynamic = Reflect.getProperty(data, varName);
							if(dat != null) Reflect.setProperty(spr, varName, dat);
						}
						if(!Preferences.data.antialiasing) spr.antialiasing = false;
					}
					else
					{
						spr.makeGraphic(1, 1, FlxColor.WHITE);
						spr.antialiasing = false;
					}

					var scX:Float = 1;
					var scY:Float = 1;
					if(data.scale != null && Std.isOfType(data.scale, Array))
					{
						var sa:Array<Dynamic> = cast data.scale;
						if(sa.length > 0) scX = floatField(sa[0], 1);
						if(sa.length > 1) scY = floatField(sa[1], 1);
					}
					if(scX != 1.0 || scY != 1.0)
					{
						spr.scale.set(scX, scY);
						spr.updateHitbox();
					}
					var scrX:Float = 1;
					var scrY:Float = 1;
					if(data.scroll != null && Std.isOfType(data.scroll, Array))
					{
						var sra:Array<Dynamic> = cast data.scroll;
						if(sra.length > 0) scrX = floatField(sra[0], 1);
						if(sra.length > 1) scrY = floatField(sra[1], 1);
					}
					spr.scrollFactor.set(scrX, scrY);
					spr.color = CoolUtil.colorFromString(data.color != null ? data.color : 'FFFFFF');
					
					for (varName in ['alpha', 'angle'])
					{
						var dat:Dynamic = Reflect.getProperty(data, varName);
						if(dat != null) Reflect.setProperty(spr, varName, dat);
					}

					if (group != null) group.add(spr);
					addedObjects.set(data.name, spr);

				default:
					var err = '[Stage .JSON file] Unknown sprite type detected: ${data.type}';
					trace(err);
					FlxG.log.error(err);
			}
		}
		return addedObjects;
	}

	public static function validateVisibility(filters:LoadFilters)
	{
		// Braces required — without them the else binds to the inner if (dangling else)
		if((filters & STORY_MODE) == STORY_MODE)
		{
			if(!PlayState.isStoryMode) return false;
		}
		else if((filters & FREEPLAY) == FREEPLAY)
		{
			if(PlayState.isStoryMode) return false;
		}

		// filters == 0 → visible in both quality modes
		if(filters == 0)
			return true;

		return ((Preferences.isLowQuality && (filters & LOW_QUALITY) == LOW_QUALITY) ||
			(!Preferences.isLowQuality && (filters & HIGH_QUALITY) == HIGH_QUALITY));
	}
}