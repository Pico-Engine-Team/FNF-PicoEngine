package funkin.data.objects;

import funkin.play.Song;
import funkin.states.stages.components.objects.levels.week7.TankmenBG;
import funkin.utils.engines.psych.PsychAnimationController;

import flixel.util.FlxSort;
import flixel.util.FlxDestroyUtil;

import openfl.utils.AssetType;
import openfl.utils.Assets;
import haxe.Json;

typedef CharacterFile = {
	var animations:Array<AnimArray>;
	@:optional var assetPath:String;
	@:optional var image:String;
	var scale:Float;
	var sing_duration:Float;
	var healthicon:String;

	@:optional var positionOffsets:Array<Float>;
	@:optional var position:Array<Float>;
	@:optional var offsets:Array<Float>;
	@:optional var cameraOffsets:Array<Float>;
	@:optional var camera_position:Array<Float>;
	@:optional var player_position:Array<Float>;
	@:optional var playerposition:Array<Float>;
	@:optional var player_camera_position:Array<Float>;
	@:optional var is_player_char:Bool;
	@:optional var isPlayerChar:Bool;

	var flip_x:Bool;
	@:optional var isPixel:Bool;
	@:optional var no_antialiasing:Bool;
	var healthbar_colors:Array<Int>;
	@:optional var healthBar:Array<Int>;
	@:optional var Type:String;
	@:optional var characterType:String;
	@:optional var gameOverChar:String;
	@:optional var gameOverSound:String;
	@:optional var gameOverLoop:String;
	@:optional var gameOverEnd:String;
	@:optional var noteStyle:String;
	@:optional var renderType:String;
	@:optional var _editor_isPlayer:Null<Bool>;
	// New Pico character format (normalized on load)
	@:optional var character_animations_data:Array<Dynamic>;
	@:optional var characterNoteStyle:String;
	@:optional var characterPositionOffsets:Array<Float>;
	@:optional var cameraPosition:Array<Float>;
	@:optional var characterIcon:String;
	@:optional var characterHealthBarColor:Array<Int>;
	@:optional var characterSingDuration:Float;
	@:optional var characterScale:Float;
	@:optional var character_animation:Array<Dynamic>;
	@:optional var characterPosition:Array<Float>;
	@:optional var icon:String;
	@:optional var healthIcon:String;
	@:optional var color:Dynamic;
	@:optional var singDuration:Float;
	@:optional var flipX:Bool;
	@:optional var singTime:Float;
}

typedef AnimArray = {
	@:optional var name:String;
	@:optional var prefix:String;
	@:optional var anim:String;
	@:optional var assetPath:String;
	/**
	 * Optional per-animation render type.
	 * Values: sparrow | multisparrow | packer | animateatlas | multianimateatlas
	 * When null/empty, the character-level `renderType` is used.
	 */
	@:optional var renderAnimType:String;
	var fps:Int;
	/** Runtime loop flag (Psych). Prefer JSON field `looped`. */
	var loop:Bool;
	/**
	 * Per-animation loop from character JSON.
	 * true  = animation repeats
	 * false = plays once then stops
	 * Accepted aliases on load: looped | loop | loopd | loopd?
	 */
	@:optional var looped:Bool;
	var indices:Array<Int>;
	var offsets:Array<Int>;
	/** Offsets quando o personagem está no lado do player (BETADCIU-style) */
	@:optional var playerOffsets:Array<Float>;
	// New format aliases
	@:optional var Framerate:Int;
	@:optional var loopd:Bool;
}

/**
 * Pico Engine character — Psych API, V-Slice-inspired render pipeline.
 *
 * Base-game FNF splits this into SparrowCharacter / MultiSparrowCharacter /
 * PackerCharacter / AnimateAtlasCharacter / MultiAnimateAtlasCharacter + BaseCharacter.
 * Porting those as separate classes would break PlayState, editors and mods.
 * Instead this single class implements the same render types:
 *   sparrow | multisparrow | packer | animateatlas | multianimateatlas
 *
 * Gameplay API stays Psych-compatible: playAnim, dance, animationsArray, offsets, etc.
 */
class CharactersData extends FlxSprite
{
	public static final DEFAULT_CHARACTER:String = 'bf-opponent';

	/** Default anim names (editor / auto-list). Psych miss + V-Slice -Miss. */
	public static final DEFAULT_ANIMATIONS_LIST:Array<String> = [
		'idle',
		'danceLeft', 'danceRight',
		'singLEFT', 'singDOWN', 'singUP', 'singRIGHT',
		'singLEFTmiss', 'singDOWNmiss', 'singUPmiss', 'singRIGHTmiss',
		'singLEFT-Miss', 'singDOWN-Miss', 'singUP-Miss', 'singRIGHT-Miss',
		'hey', 'cheer', 'scared', 'hurt',
		'firstDeath', 'deathLoop', 'deathConfirm'
	];

	public var animOffsets:Map<String, Array<Dynamic>>;
	/** Offsets por animação quando isPlayer (BETADCIU playerOffsets) */
	public var animPlayerOffsets:Map<String, Array<Float>> = new Map();
	public var debugMode:Bool = false;
	public var extraData:Map<String, Dynamic> = new Map<String, Dynamic>();

	public var isPlayer:Bool = false;
	public var curCharacter:String = DEFAULT_CHARACTER;

	public var holdTimer:Float = 0;
	public var heyTimer:Float = 0;
	public var specialAnim:Bool = false;
	public var animationNotes:Array<Dynamic> = [];
	public var stunned:Bool = false;
	public var singDuration:Float = 4; //Multiplier of how long a character holds the sing pose
	public var idleSuffix:String = '';
	public var danceIdle:Bool = false; //Character use "danceLeft" and "danceRight" instead of "idle"
	public var skipDance:Bool = false;

	public var healthIcon:String = 'face';
	public var animationsArray:Array<AnimArray> = [];

	public var positionArray:Array<Float> = [0, 0];
	public var cameraPosition:Array<Float> = [0, 0];
	public var healthColorArray:Array<Int> = [255, 0, 0];

	public var missingCharacter:Bool = false;
	public var missingText:FlxText;
	public var hasMissAnimations:Bool = false;

	//Used on Character Editor
	public var imageFile:String = '';
	public var jsonScale:Float = 1;
	public var noAntialiasing:Bool = false;
	public var originalFlipX:Bool = false;
	public var editorIsPlayer:Null<Bool> = null;
	public var editorCharacterType:String = null;
	public var characterType:String = null; // player | opponent | additional (Type no JSON)
	public var isAdditional:Bool = false; // additional = lado GF: danca no beat, sem sing de notas
	public var gameOverChar:String = null;
	public var gameOverSound:String = null;
	public var gameOverLoop:String = null;
	public var gameOverEnd:String = null;
	public var noteStyle:String = null;
	public var renderType:String = null;
	/** True when the chosen renderType had no matching file and the preview fell back to sparrow frames. The chosen renderType itself is kept, so the editor dropdown/save do not snap back. */
	public var renderTypeFallback:Bool = false;

	public function new(x:Float, y:Float, ?character:String = 'bf', ?isPlayer:Bool = false)
	{
		super(x, y);
		animation = new PsychAnimationController(this);

		animOffsets = new Map<String, Array<Dynamic>>();
		animPlayerOffsets = new Map<String, Array<Float>>();
		this.isPlayer = isPlayer;
		changeCharacter(character);
		
		switch(curCharacter)
		{
			case 'pico-speaker':
				skipDance = true;
				loadMappedAnims();
				playAnim("shoot1");
			case 'pico-blazin', 'darnell-blazin':
				skipDance = true;
		}
	}

	public function changeCharacter(character:String)
	{
		animationsArray = [];
		animOffsets = new Map<String, Array<Dynamic>>();
		animPlayerOffsets = new Map<String, Array<Float>>();
		missingCharacter = false;
		if(missingText != null)
		{
			try { missingText.destroy(); } catch(e:Dynamic) {}
			missingText = null;
		}
		curCharacter = character;
		var characterPath:String = 'data/characters/$character.json';

		var path:String = Paths.getPath(characterPath, TEXT);
		#if MODS_ALLOWED
		if (!FileSystem.exists(path))
		#else
		if (!Assets.exists(path))
		#end
		{
			path = Paths.getSharedPath('data/characters/' + DEFAULT_CHARACTER + '.json'); //If a character couldn't be found, change him to BF just to prevent a crash
			missingCharacter = true;
			missingText = new FlxText(0, 0, 300, 'ERROR:\n$character.json', 16);
			missingText.alignment = CENTER;
		}

		try
		{
			#if MODS_ALLOWED
			loadCharacterFile(Json.parse(File.getContent(path)));
			#else
			loadCharacterFile(Json.parse(Assets.getText(path)));
			#end
		}
		catch(e:Dynamic)
		{
			trace('Error loading character file of "$character": $e');
		}

		skipDance = false;
		hasMissAnimations = hasAnimation('singLEFTmiss') || hasAnimation('singDOWNmiss') || hasAnimation('singUPmiss') || hasAnimation('singRIGHTmiss')
			|| hasAnimation('singLEFT-Miss') || hasAnimation('singDOWN-Miss') || hasAnimation('singUP-Miss') || hasAnimation('singRIGHT-Miss');
		recalculateDanceIdle();
		dance();
	}

	public function loadCharacterFile(json:Dynamic)
	{
		isAnimateAtlas = false;
		// Normalize new Pico character JSON → Psych-compatible fields
		normalizeCharacterJson(json);

		var assetPath:String = getCharacterString(json, ['assetPath', 'image'], DEFAULT_CHARACTER);
		// Clean double slashes (e.g. characters/bf//Boyfriend)
		while(assetPath.indexOf('//') >= 0)
			assetPath = assetPath.replace('//', '/');

		var animsField:Dynamic = Reflect.field(json, 'animations');
		if(animsField == null) animsField = Reflect.field(json, 'character_animation');
		if(animsField == null) animsField = Reflect.field(json, 'character_animations_data');
		var animationAssetPaths:String = collectAnimationAssetPaths(assetPath, cast animsField);

		// renderType: sparrow | multisparrow | animateatlas (V-Slice / Psych-compatible)
		renderType = normalizeRenderType(getCharacterString(json, ['renderType'], null));
		if(renderType == null || renderType.length < 1)
			renderType = detectRenderType(assetPath, animationAssetPaths);
		// Promote when individual anims request animate/packer/multi
		try
		{
			var animList:Array<AnimArray> = cast animsField;
			renderType = promoteRenderTypeFromAnims(renderType, animList);
		}
		catch(e:Dynamic) {}

		scale.set(1, 1);
		updateHitbox();

		loadCharacterFrames(assetPath, animationAssetPaths, renderType);

		imageFile = assetPath;
		jsonScale = json.scale != null ? json.scale : 1;
		if(jsonScale != 1) {
			scale.set(jsonScale, jsonScale);
			updateHitbox();
		}

		// positioning
		// position: se isPlayer e tem player_position, usa ele (BETADCIU)
		if(isPlayer)
		{
			var playerPos = getCharacterFloatArray(json, ['player_position', 'playerposition'], null);
			if(playerPos != null)
				positionArray = playerPos;
			else
				positionArray = getCharacterFloatArray(json, ['positionOffsets', 'position', 'offsets'], [0, 0]);

			var playerCam = getCharacterFloatArray(json, ['player_camera_position'], null);
			if(playerCam != null)
				cameraPosition = playerCam;
			else
				cameraPosition = getCharacterFloatArray(json, ['cameraOffsets', 'camera_position'], [0, 0]);
		}
		else
		{
			positionArray = getCharacterFloatArray(json, ['positionOffsets', 'position', 'offsets'], [0, 0]);
			cameraPosition = getCharacterFloatArray(json, ['cameraOffsets', 'camera_position'], [0, 0]);
		}

		// data
		healthIcon = getCharacterString(json, ['healthIcon', 'healthicon', 'icon', 'characterIcon'], null);
		if(healthIcon == null || healthIcon.trim().length < 1)
			healthIcon = (curCharacter != null && curCharacter.length > 0) ? curCharacter : 'face';
		singDuration = json.sing_duration != null ? json.sing_duration : 4;
		var jsonFlipX:Bool = json.flip_x == true;
		// Type: player | opponent | additional (additiobal aceito), equivalente ao _editor_isPlayer da Psych
		characterType = normalizeCharacterType(getCharacterString(json, ['Type', 'characterType'], null));
		editorCharacterType = characterType;
		isAdditional = (characterType == 'additional');
		editorIsPlayer = characterTypeToIsPlayer(characterType);
		if(editorIsPlayer == null && !isAdditional)
			editorIsPlayer = json._editor_isPlayer;
		// additional (GF): flip direto do JSON, sem inverter pelo lado
		flipX = isAdditional ? jsonFlipX : (jsonFlipX != isPlayer);
		healthColorArray = (json.healthbar_colors != null && json.healthbar_colors.length > 2) ? json.healthbar_colors : [161, 161, 161];
		originalFlipX = jsonFlipX;
		gameOverChar = getCharacterString(json, ['gameOverChar', 'game-over', 'gameOver'], null);
		gameOverSound = getCharacterString(json, ['gameOverSound'], null);
		gameOverLoop = getCharacterString(json, ['gameOverLoop'], null);
		gameOverEnd = getCharacterString(json, ['gameOverEnd'], null);
		// noteStyle only — enable/disable is Preferences.useCharacterNoteStyle (Gameplay Settings)
		noteStyle = getCharacterString(json, ['noteStyle'], null);
		if(noteStyle != null && noteStyle.trim().length < 1)
			noteStyle = null;
		// renderType already resolved in loadCharacterFrames above

		// Pixel characters keep antialiasing disabled.
		noAntialiasing = (json.isPixel == true || json.no_antialiasing == true);
		antialiasing = Preferences.data.antialiasing ? !noAntialiasing : false;

		// animations (renderType decides sparrow/packer/animate registration)
		animationsArray = cast Reflect.field(json, 'animations');
		if(animationsArray == null) animationsArray = [];
		applyCharacterAnimations(animationsArray, true);
		//trace('Loaded file to character ' + curCharacter);
	}


	/**
	 * Map new Pico character JSON fields onto Psych-compatible ones.
	 * New format uses character_animations_data, characterIcon, characterScale, etc.
	 */
	public static function normalizeCharacterJson(json:Dynamic):Void
	{
		if(json == null) return;

		// Flatten nested character_data / character_dataAssets once
		var nestedData:Dynamic = Reflect.field(json, 'character_dataAssets');
		if(nestedData == null) nestedData = Reflect.field(json, 'character_data');
		if(nestedData != null && Type.typeof(nestedData) == TObject)
		{
			for (k in Reflect.fields(nestedData))
			{
				if(!Reflect.hasField(json, k) || Reflect.field(json, k) == null)
					Reflect.setField(json, k, Reflect.field(nestedData, k));
			}
		}

		// --- New format field aliases → Psych runtime fields ---
		// healthIcon
		if(Reflect.field(json, 'healthicon') == null)
		{
			var hi:Dynamic = Reflect.field(json, 'healthIcon');
			if(hi == null) hi = Reflect.field(json, 'icon');
			if(hi == null) hi = Reflect.field(json, 'characterIcon');
			if(hi != null) Reflect.setField(json, 'healthicon', hi);
		}

		// healthBar / healthbar_colors (RGB or hex) -> healthbar_colors RGB
		{
			var colorRaw:Dynamic = Reflect.field(json, 'healthbar_colors');
			if(colorRaw == null) colorRaw = Reflect.field(json, 'healthBar');
			if(colorRaw == null) colorRaw = Reflect.field(json, 'characterHealthBarColor');
			if(colorRaw == null) colorRaw = Reflect.field(json, 'color');
			if(colorRaw != null)
			{
				// RGB [r,g,b], hex "#AF66CE"/"AF66CE" or hex in array ["AF66CE"]
				var rgb:Array<Int> = parseColorToRgb(colorRaw);
				if(rgb != null) Reflect.setField(json, 'healthbar_colors', rgb);
			}
		}

		// offsets / characterPosition → positionOffsets
		if(Reflect.field(json, 'positionOffsets') == null)
		{
			if(Reflect.hasField(json, 'offsets'))
				Reflect.setField(json, 'positionOffsets', Reflect.field(json, 'offsets'));
			else if(Reflect.hasField(json, 'characterPositionOffsets'))
				Reflect.setField(json, 'positionOffsets', Reflect.field(json, 'characterPositionOffsets'));
			else if(Reflect.hasField(json, 'characterPosition'))
				Reflect.setField(json, 'positionOffsets', Reflect.field(json, 'characterPosition'));
			else if(Reflect.hasField(json, 'position'))
				Reflect.setField(json, 'positionOffsets', Reflect.field(json, 'position'));
		}

		// cameraOffsets already correct name; also accept cameraPosition
		if(Reflect.field(json, 'cameraOffsets') == null)
		{
			if(Reflect.hasField(json, 'cameraPosition'))
				Reflect.setField(json, 'cameraOffsets', Reflect.field(json, 'cameraPosition'));
			else if(Reflect.hasField(json, 'camera_position'))
				Reflect.setField(json, 'cameraOffsets', Reflect.field(json, 'camera_position'));
		}

		// sing_duration
		if(Reflect.field(json, 'sing_duration') == null)
		{
			if(Reflect.hasField(json, 'singDuration'))
				Reflect.setField(json, 'sing_duration', Reflect.field(json, 'singDuration'));
			else if(Reflect.hasField(json, 'characterSingDuration'))
				Reflect.setField(json, 'sing_duration', Reflect.field(json, 'characterSingDuration'));
		}

		if(Reflect.field(json, 'sing_duration') == null && Reflect.hasField(json, 'singTime'))
			Reflect.setField(json, 'sing_duration', Reflect.field(json, 'singTime'));

		// flipX -> flip_x | game-over -> gameOverChar
		if(Reflect.field(json, 'flip_x') == null && Reflect.hasField(json, 'flipX'))
			Reflect.setField(json, 'flip_x', Reflect.field(json, 'flipX') == true);
		if(Reflect.field(json, 'gameOverChar') == null)
		{
			var go:Dynamic = Reflect.field(json, 'game-over');
			if(go == null) go = Reflect.field(json, 'gameOver');
			if(go != null) Reflect.setField(json, 'gameOverChar', go);
		}

		// Type canonico (player/opponent/additional; additiobal = additional)
		var typeRaw:Dynamic = Reflect.field(json, 'Type');
		if(typeRaw == null) typeRaw = Reflect.field(json, 'characterType');
		if(typeRaw != null)
		{
			var canon:String = normalizeCharacterType(Std.string(typeRaw));
			if(canon != null) Reflect.setField(json, 'Type', canon);
		}

		// scale
		if(Reflect.field(json, 'scale') == null && Reflect.hasField(json, 'characterScale'))
			Reflect.setField(json, 'scale', Reflect.field(json, 'characterScale'));

		// noteStyle
		if(Reflect.field(json, 'noteStyle') == null && Reflect.hasField(json, 'characterNoteStyle'))
			Reflect.setField(json, 'noteStyle', Reflect.field(json, 'characterNoteStyle'));

		// assetPath / image
		if(Reflect.field(json, 'assetPath') == null && Reflect.hasField(json, 'image'))
			Reflect.setField(json, 'assetPath', Reflect.field(json, 'image'));

		// --- Animations (new format: name + prefix + frameRate + frameIndices + assetPath) ---
		var animsRaw:Dynamic = Reflect.field(json, 'animations');
		if(animsRaw == null) animsRaw = Reflect.field(json, 'character_animation');
		if(animsRaw == null) animsRaw = Reflect.field(json, 'character_animations_data');
		if(animsRaw != null && Std.isOfType(animsRaw, Array))
		{
			var out:Array<Dynamic> = [];
			for (entry in (cast animsRaw:Array<Dynamic>))
			{
				if(entry == null) continue;

				// New format: name = anim id (idle, singUP), prefix = atlas prefix
				var animId:String = '';
				var prefix:String = '';
				if(Reflect.hasField(entry, 'anim') && Reflect.field(entry, 'anim') != null)
					animId = Std.string(Reflect.field(entry, 'anim'));
				else if(Reflect.hasField(entry, 'name') && Reflect.field(entry, 'name') != null)
					animId = Std.string(Reflect.field(entry, 'name'));

				if(Reflect.hasField(entry, 'prefix') && Reflect.field(entry, 'prefix') != null)
					prefix = Std.string(Reflect.field(entry, 'prefix'));
				else if(Reflect.hasField(entry, 'name') && Reflect.hasField(entry, 'anim'))
					prefix = Std.string(Reflect.field(entry, 'name'));
				else
					prefix = animId;

				// Normalize miss names: singUP-Miss → also usable as singUPmiss internally if needed
				// Keep original id as saved in JSON

				var fps:Int = 24;
				if(Reflect.hasField(entry, 'frameRate'))
				{
					var f = Std.parseFloat(Std.string(Reflect.field(entry, 'frameRate')));
					if(!Math.isNaN(f) && f > 0) fps = Std.int(f);
				}
				else if(Reflect.hasField(entry, 'fps'))
				{
					var f2 = Std.parseFloat(Std.string(Reflect.field(entry, 'fps')));
					if(!Math.isNaN(f2) && f2 > 0) fps = Std.int(f2);
				}
				else if(Reflect.hasField(entry, 'Framerate'))
				{
					var f3 = Std.parseFloat(Std.string(Reflect.field(entry, 'Framerate')));
					if(!Math.isNaN(f3) && f3 > 0) fps = Std.int(f3);
				}

				var loop:Bool = false;
				if(Reflect.hasField(entry, 'looped'))
					loop = Reflect.field(entry, 'looped') == true;
				else if(Reflect.hasField(entry, 'loop'))
					loop = Reflect.field(entry, 'loop') == true;
				else if(Reflect.hasField(entry, 'loopd'))
					loop = Reflect.field(entry, 'loopd') == true;

				var off:Array<Int> = [0, 0];
				var offRaw:Dynamic = Reflect.field(entry, 'offsets');
				if(Std.isOfType(offRaw, Array))
				{
					var oa:Array<Dynamic> = cast offRaw;
					if(oa.length > 0) off[0] = Std.int(Std.parseFloat(Std.string(oa[0])));
					if(oa.length > 1) off[1] = Std.int(Std.parseFloat(Std.string(oa[1])));
				}

				var pOff:Array<Float> = null;
				var poRaw:Dynamic = Reflect.field(entry, 'playerOffsets');
				if(poRaw == null) poRaw = Reflect.field(entry, 'Offsets-Playable');
				if(Std.isOfType(poRaw, Array))
				{
					var pa:Array<Dynamic> = cast poRaw;
					var px:Float = pa.length > 0 ? Std.parseFloat(Std.string(pa[0])) : 0;
					var py:Float = pa.length > 1 ? Std.parseFloat(Std.string(pa[1])) : 0;
					if(Math.isNaN(px)) px = 0;
					if(Math.isNaN(py)) py = 0;
					pOff = [px, py];
				}

				var indices:Array<Int> = [];
				var idxRaw:Dynamic = Reflect.field(entry, 'frameIndices');
				if(idxRaw == null) idxRaw = Reflect.field(entry, 'indices');
				if(Std.isOfType(idxRaw, Array))
				{
					for (ix in (cast idxRaw:Array<Dynamic>))
						indices.push(Std.int(Std.parseFloat(Std.string(ix))));
				}

				var animAsset:String = '';
				if(Reflect.hasField(entry, 'assetPath') && Reflect.field(entry, 'assetPath') != null)
					animAsset = Std.string(Reflect.field(entry, 'assetPath')).trim();

				var normalized:Dynamic = {
					anim: animId,
					name: prefix,
					prefix: prefix,
					fps: fps,
					loop: loop,
					offsets: off,
					indices: indices
				};
				if(pOff != null) Reflect.setField(normalized, 'playerOffsets', pOff);
				if(animAsset.length > 0) Reflect.setField(normalized, 'assetPath', animAsset);

				// Per-animation render type (renderAnimType or renderType on the anim entry)
				var animRT:String = '';
				if(Reflect.hasField(entry, 'renderAnimType') && Reflect.field(entry, 'renderAnimType') != null)
					animRT = Std.string(Reflect.field(entry, 'renderAnimType')).trim();
				else if(Reflect.hasField(entry, 'renderType') && Reflect.field(entry, 'renderType') != null)
					animRT = Std.string(Reflect.field(entry, 'renderType')).trim();
				if(animRT.length > 0)
				{
					var cleanRT:String = normalizeRenderType(animRT);
					Reflect.setField(normalized, 'renderAnimType', cleanRT.length > 0 ? cleanRT : animRT);
				}
				out.push(normalized);
			}
			Reflect.setField(json, 'animations', out);
		}
	}

	static function parseColorToRgb(raw:Dynamic):Array<Int>
	{
		if(raw == null) return null;
		if(Std.isOfType(raw, Array))
		{
			var arr:Array<Dynamic> = cast raw;
			if(arr.length >= 3 && !Std.isOfType(arr[0], String))
			{
				var rf:Float = Std.parseFloat(Std.string(arr[0]));
				var gf:Float = Std.parseFloat(Std.string(arr[1]));
				var bf:Float = Std.parseFloat(Std.string(arr[2]));
				if(Math.isNaN(rf)) rf = 161;
				if(Math.isNaN(gf)) gf = 161;
				if(Math.isNaN(bf)) bf = 161;
				return [Std.int(Math.max(0, Math.min(255, rf))), Std.int(Math.max(0, Math.min(255, gf))), Std.int(Math.max(0, Math.min(255, bf)))];
			}
			if(arr.length >= 1 && Std.isOfType(arr[0], String))
				return hexToRgb(Std.string(arr[0]));
		}
		if(Std.isOfType(raw, String))
			return hexToRgb(Std.string(raw));
		return null;
	}

	static function hexToRgb(hex:String):Array<Int>
	{
		if(hex == null) return null;
		var s:String = hex.trim();
		if(StringTools.startsWith(s, '#')) s = s.substr(1);
		if(StringTools.startsWith(s, '0x') || StringTools.startsWith(s, '0X')) s = s.substr(2);
		if(s.length == 8) s = s.substr(2); // AARRGGBB: drop alpha
		if(s.length < 6) return null;
		try
		{
			// Std.parseInt returns Null<Int> on static targets (HL/C++/etc.)
			var r:Null<Int> = Std.parseInt('0x' + s.substr(0, 2));
			var g:Null<Int> = Std.parseInt('0x' + s.substr(2, 2));
			var b:Null<Int> = Std.parseInt('0x' + s.substr(4, 2));
			if(r == null || g == null || b == null) return null;
			return [r, g, b];
		}
		catch(e:Dynamic) {}
		return null;
	}

	static function normalizeAnimationData(anim:AnimArray):Void
	{
		var hasLegacyAnim:Bool = Reflect.hasField(anim, 'anim') && Reflect.field(anim, 'anim') != null;
		var animName:String = hasLegacyAnim ? getAnimString(anim, ['anim'], '') : getAnimString(anim, ['name'], '');
		var animPrefix:String = getAnimString(anim, ['prefix'], null);
		if(animPrefix == null || animPrefix.length < 1)
			animPrefix = hasLegacyAnim ? getAnimString(anim, ['name'], '') : animName;

		anim.anim = animName;
		anim.name = animPrefix;
		if(anim.indices == null) anim.indices = [];
		if(anim.offsets == null) anim.offsets = [0, 0];

		// New format: Framerate → fps
		if(Reflect.hasField(anim, 'Framerate'))
		{
			var fr = Std.parseFloat(Std.string(Reflect.field(anim, 'Framerate')));
			if(!Math.isNaN(fr) && fr > 0) anim.fps = Std.int(fr);
		}
		if(anim.fps <= 0) anim.fps = 24;

		// Per-anim loop: looped (preferred) | loop | loopd | loopd?
		if(Reflect.hasField(anim, 'looped'))
			anim.loop = Reflect.field(anim, 'looped') == true;
		else if(Reflect.hasField(anim, 'loopd?'))
			anim.loop = Reflect.field(anim, 'loopd?') == true;
		else if(Reflect.hasField(anim, 'loopd'))
			anim.loop = Reflect.field(anim, 'loopd') == true;
		// else keep anim.loop if already set from 'loop' field

		// New format: Offsets-Playable → playerOffsets
		if((anim.playerOffsets == null || anim.playerOffsets.length < 2) && Reflect.hasField(anim, 'Offsets-Playable'))
		{
			var po:Dynamic = Reflect.field(anim, 'Offsets-Playable');
			if(Std.isOfType(po, Array))
			{
				var arr:Array<Dynamic> = cast po;
				var x:Float = arr.length > 0 ? Std.parseFloat(Std.string(arr[0])) : 0;
				var y:Float = arr.length > 1 ? Std.parseFloat(Std.string(arr[1])) : 0;
				if(Math.isNaN(x)) x = 0;
				if(Math.isNaN(y)) y = 0;
				anim.playerOffsets = [x, y];
			}
		}

		// Per-animation render type (same role as character renderType, per anim)
		var rtRaw:String = getAnimString(anim, ['renderAnimType', 'renderType'], null);
		if(rtRaw != null && rtRaw.length > 0)
		{
			var cleanRT:String = normalizeRenderType(rtRaw);
			anim.renderAnimType = cleanRT.length > 0 ? cleanRT : rtRaw.trim().toLowerCase();
		}
		else
			anim.renderAnimType = null;

		// Per-animation assetPath (extra atlas for this anim only)
		if(Reflect.hasField(anim, 'assetPath') && anim.assetPath != null)
		{
			var ap:String = Std.string(anim.assetPath).trim();
			while(ap.indexOf('//') >= 0) ap = ap.replace('//', '/');
			// Ignore empty / folder-only paths like "characters/"
			if(ap.length < 1 || ap == 'characters' || ap == 'characters/')
				anim.assetPath = null;
			else
				anim.assetPath = ap;
		}
	}

	static function getAnimString(anim:Dynamic, names:Array<String>, fallback:String):String
	{
		for(name in names)
		{
			var value:Dynamic = Reflect.field(anim, name);
			if(value != null)
			{
				var text:String = Std.string(value);
				if(text.length > 0)
					return text;
			}
		}
		return fallback;
	}

	static function getCharacterString(json:Dynamic, names:Array<String>, fallback:String):String
	{
		for(name in names)
		{
			var value:Dynamic = Reflect.field(json, name);
			if(value != null)
			{
				var text:String = Std.string(value).trim();
				if(text.length > 0)
					return text;
			}
		}
		return fallback;
	}

	static function getCharacterFloatArray(json:Dynamic, names:Array<String>, fallback:Array<Float>):Array<Float>
	{
		for(name in names)
		{
			var value:Dynamic = Reflect.field(json, name);
			if(value == null) continue;

			var values:Array<Float> = [];
			if(Std.isOfType(value, Array))
			{
				var raw:Array<Dynamic> = cast value;
				for(item in raw)
				{
					var parsed:Float = Std.parseFloat(Std.string(item));
					if(!Math.isNaN(parsed)) values.push(parsed);
				}
			}
			if(values.length > 0)
			{
				while(values.length < 2)
					values.push(0);
				return values;
			}
		}
		if(fallback == null) return null;
		return fallback.copy();
	}

	public static function normalizeCharacterType(type:String):String
	{
		if(type == null) return null;
		var clean:String = type.trim().toLowerCase();
		if(clean == 'player' || clean == 'boyfriend' || clean == 'bf' || clean == 'playable') return 'player';
		if(clean == 'opponent' || clean == 'dad' || clean == 'enemy') return 'opponent';
		if(clean == 'additional' || clean == 'additiobal' || clean == 'addtional' || clean == 'extra' || clean == 'gf' || clean == 'girlfriend') return 'additional';
		return null;
	}

	static function characterTypeToIsPlayer(type:String):Null<Bool>
	{
		var clean:String = normalizeCharacterType(type);
		if(clean == 'player') return true;
		if(clean == 'opponent') return false;
		return null; // additional/GF: nem player nem opponent
	}


	/**
	 * Render types aligned with base-game FNF / V-Slice, loaded through one Psych-compatible Character.
	 * sparrow              → single XML atlas (SparrowCharacter)
	 * multisparrow         → multiple XML atlases concatenated (MultiSparrowCharacter)
	 * packer               → single TXT packer atlas (PackerCharacter)
	 * animateatlas         → single Adobe Animate texture atlas (AnimateAtlasCharacter)
	 * multianimateatlas    → multiple Animate atlases / mix with sparrow (MultiAnimateAtlasCharacter)
	 */
	public static final RENDER_SPARROW:String = 'sparrow';
	public static final RENDER_MULTISPARROW:String = 'multisparrow';
	public static final RENDER_PACKER:String = 'packer';
	public static final RENDER_ANIMATE:String = 'animateatlas';
	public static final RENDER_MULTIANIMATE:String = 'multianimateatlas';

	public static function getSupportedRenderTypes():Array<String>
	{
		#if flxanimate
		return [RENDER_SPARROW, RENDER_MULTISPARROW, RENDER_PACKER, RENDER_ANIMATE, RENDER_MULTIANIMATE];
		#else
		return [RENDER_SPARROW, RENDER_MULTISPARROW, RENDER_PACKER];
		#end
	}

	public static function normalizeRenderType(value:String):String
	{
		if(value == null) return '';
		var clean:String = value.trim().toLowerCase().replace(' ', '').replace('_', '').replace('-', '');
		if(clean.length < 1) return '';

		switch(clean)
		{
			case 'sparrow', 'sparrowatlas', 'spritesheet', 'xml':
				return RENDER_SPARROW;
			case 'multisparrow', 'multi', 'multiatlas', 'multiplesparrow':
				return RENDER_MULTISPARROW;
			case 'packer', 'packeratlas', 'libgdx', 'texturepacker':
				return RENDER_PACKER;
			case 'animateatlas', 'animate', 'atlas', 'textureatlas', 'flxanimate', 'adobeanimate':
				return RENDER_ANIMATE;
			case 'multianimateatlas', 'multianimate', 'multiatlasanimate', 'multiplesanimate':
				return RENDER_MULTIANIMATE;
			default:
				return '';
		}
	}

	/**
	 * Auto-detect when renderType is missing.
	 * Priority: animateatlas folder → multiple paths → packer → sparrow.
	 */

	/**
	 * Resolve the render type for a single animation.
	 * Uses anim.renderAnimType when set; otherwise characterRenderType / sparrow.
	 */
	public static function resolveAnimRenderType(anim:AnimArray, characterRenderType:String):String
	{
		if(anim != null)
		{
			var raw:String = null;
			if(anim.renderAnimType != null && anim.renderAnimType.length > 0)
				raw = anim.renderAnimType;
			else
			{
				try {
					var r:Dynamic = Reflect.field(anim, 'renderType');
					if(r != null) raw = Std.string(r);
				} catch(e:Dynamic) {}
			}
			if(raw != null && raw.trim().length > 0)
			{
				var clean:String = normalizeRenderType(raw);
				if(clean.length > 0) return clean;
			}
		}
		var char:String = normalizeRenderType(characterRenderType);
		return char.length > 0 ? char : RENDER_SPARROW;
	}

	/**
	 * If any animation requests a different render family (e.g. animate vs sparrow),
	 * promote character renderType toward multi* so mixed sheets can load.
	 */
	public static function promoteRenderTypeFromAnims(characterRenderType:String, anims:Array<AnimArray>):String
	{
		var base:String = normalizeRenderType(characterRenderType);
		if(base.length < 1) base = RENDER_SPARROW;
		if(anims == null || anims.length < 1) return base;

		var hasSparrow:Bool = false;
		var hasAnimate:Bool = false;
		var hasPacker:Bool = false;
		for (a in anims)
		{
			if(a == null) continue;
			var t:String = resolveAnimRenderType(a, base);
			if(t == RENDER_ANIMATE || t == RENDER_MULTIANIMATE) hasAnimate = true;
			else if(t == RENDER_PACKER) hasPacker = true;
			else hasSparrow = true;
		}
		// Mixed animate + anything else → multianimateatlas
		if(hasAnimate && (hasSparrow || hasPacker))
			return RENDER_MULTIANIMATE;
		if(hasAnimate) return (base == RENDER_MULTIANIMATE) ? RENDER_MULTIANIMATE : RENDER_ANIMATE;
		if(hasPacker && hasSparrow) return RENDER_MULTISPARROW; // packer+sparrow: load as multi sparrow fallback
		if(hasPacker) return RENDER_PACKER;
		// Multiple sparrow paths are already handled by multisparrow detection
		return base;
	}

	public static function detectRenderType(assetPath:String, animationAssetPaths:String):String
	{
		var primary:String = assetPath != null ? assetPath.trim() : '';
		var paths:String = animationAssetPaths != null ? animationAssetPaths : assetPath;
		var multiPaths:Bool = paths != null && paths.indexOf(',') >= 0;

		#if flxanimate
		var primaryIsAnimate:Bool = false;
		if(primary.length > 0)
		{
			var animToFind:String = Paths.getPath('images/' + primary + '/Animation.json', TEXT);
			if (#if MODS_ALLOWED FileSystem.exists(animToFind) || #end Assets.exists(animToFind))
				primaryIsAnimate = true;
			#if (sys || MODS_ALLOWED)
			try
			{
				if(Reflect.hasField(Paths, 'hasAnimateAtlas') && Reflect.callMethod(Paths, Reflect.field(Paths, 'hasAnimateAtlas'), [primary]) == true)
					primaryIsAnimate = true;
			}
			catch(e:Dynamic) {}
			#end
		}

		// Multiple paths + any animate folder → multianimateatlas
		if(multiPaths)
		{
			for (part in paths.split(','))
			{
				var p:String = part.trim();
				if(p.length < 1) continue;
				var animCheck:String = Paths.getPath('images/' + p + '/Animation.json', TEXT);
				if (#if MODS_ALLOWED FileSystem.exists(animCheck) || #end Assets.exists(animCheck))
					return RENDER_MULTIANIMATE;
			}
			if(primaryIsAnimate)
				return RENDER_MULTIANIMATE;
			return RENDER_MULTISPARROW;
		}

		if(primaryIsAnimate)
			return RENDER_ANIMATE;
		#end

		if(multiPaths)
			return RENDER_MULTISPARROW;

		if(primary.length > 0)
		{
			try
			{
				var packerTxt:String = Paths.getPath('images/' + primary + '.txt', TEXT);
				if (#if MODS_ALLOWED FileSystem.exists(packerTxt) || #end Assets.exists(packerTxt))
					return RENDER_PACKER;
			}
			catch(e:Dynamic) {}
		}

		return RENDER_SPARROW;
	}

	/** Runtime/editor: change type, reload frames, re-bind animations. */
	public function setRenderType(type:String, reapplyAnims:Bool = true):Bool
	{
		var lastAnim:String = getAnimationName();
		var resolved:String = normalizeRenderType(type);
		if(resolved.length < 1)
			resolved = detectRenderType(imageFile, collectAnimationAssetPaths(imageFile, animationsArray));

		#if flxanimate
		atlas = FlxDestroyUtil.destroy(atlas);
		#end
		isAnimateAtlas = false;

		var multi:String = collectAnimationAssetPaths(imageFile, animationsArray);
		loadCharacterFrames(imageFile, multi, resolved);

		if(reapplyAnims)
			applyCharacterAnimations(animationsArray, false);

		if(lastAnim != null && lastAnim.length > 0 && hasAnimation(lastAnim))
			playAnim(lastAnim, true);
		else if(!debugMode)
			dance();
		else if(animationsArray != null && animationsArray.length > 0 && animationsArray[0] != null)
			playAnim(animationsArray[0].anim, true);

		return !renderTypeFallback;
	}

	/**
	 * Register animations according to current renderType / isAnimateAtlas.
	 * clearOffsets=true resets maps (full character load).
	 */
	public function applyCharacterAnimations(?anims:Array<AnimArray>, clearOffsets:Bool = false):Void
	{
		if(clearOffsets)
		{
			animOffsets = new Map<String, Array<Dynamic>>();
			animPlayerOffsets = new Map<String, Array<Float>>();
		}

		if(anims == null)
			anims = animationsArray;
		if(anims == null || anims.length < 1)
		{
			#if flxanimate
			if(isAnimateAtlas) copyAtlasValues();
			#end
			return;
		}

		if(!isAnimateAtlas && animation != null)
		{
			try { animation.destroyAnimations(); } catch(e:Dynamic) {}
		}

		for (anim in anims)
		{
			if(anim == null) continue;
			normalizeAnimationData(anim);
			var animAnim:String = '' + anim.anim;
			var animName:String = '' + anim.name;
			var animFps:Int = anim.fps;
			var animLoop:Bool = !!anim.loop;
			var animIndices:Array<Int> = anim.indices;
			if(animAnim == null || animAnim.length < 1 || animName == null || animName.length < 1)
				continue;

			try
			{
				if(!isAnimateAtlas)
				{
					if(animIndices != null && animIndices.length > 0)
						animation.addByIndices(animAnim, animName, animIndices, "", animFps, animLoop);
					else
						animation.addByPrefix(animAnim, animName, animFps, animLoop);
				}
				#if flxanimate
				else if(atlas != null && atlas.anim != null)
				{
					if(animIndices != null && animIndices.length > 0)
						atlas.anim.addBySymbolIndices(animAnim, animName, animIndices, animFps, animLoop);
					else
						atlas.anim.addBySymbol(animAnim, animName, animFps, animLoop);
				}
				#end
			}
			catch(e:Dynamic)
			{
				FlxG.log.warn('Character ' + curCharacter + ': failed anim "' + animAnim + '": ' + e);
			}

			var baseOffX:Float = 0;
			var baseOffY:Float = 0;
			if(anim.offsets != null && anim.offsets.length > 1)
			{
				baseOffX = anim.offsets[0];
				baseOffY = anim.offsets[1];
			}

			var pOff:Array<Float> = null;
			if(Reflect.hasField(anim, 'playerOffsets') && anim.playerOffsets != null && anim.playerOffsets.length > 1)
				pOff = [anim.playerOffsets[0], anim.playerOffsets[1]];

			if(isPlayer && pOff != null)
				addOffset(anim.anim, pOff[0], pOff[1]);
			else
				addOffset(anim.anim, baseOffX, baseOffY);

			if(pOff != null)
				addPlayerOffset(anim.anim, pOff[0], pOff[1]);
			else
				addPlayerOffset(anim.anim, baseOffX, baseOffY);
		}

		#if flxanimate
		if(isAnimateAtlas) copyAtlasValues();
		#end
	}

	/**
	 * Loads frames from renderType.
	 * sparrow / multisparrow / packer / animateatlas
	 */
	/**
	 * Loads frames by renderType (V-Slice style, single Character class for Psych).
	 * - sparrow / multisparrow → Paths.getSparrowAtlas / getMultiAtlas
	 * - packer → Paths.getPackerAtlas
	 * - animateatlas → Paths.loadAnimateAtlas (FlxAnimate)
	 * - multianimateatlas → primary Animate atlas (extra sparrow paths stay available via anim.assetPath on anims)
	 */
	public function loadCharacterFrames(assetPath:String, animationAssetPaths:String, type:String):Void
	{
		isAnimateAtlas = false;
		renderTypeFallback = false;
		var resolved:String = normalizeRenderType(type);
		if(resolved.length < 1)
			resolved = detectRenderType(assetPath, animationAssetPaths);
		// Keep the chosen type even if its file is missing: only the frames
		// fall back, so editor dropdowns and saving keep the user's choice.
		renderType = resolved;

		var primary:String = assetPath != null ? assetPath.trim() : '';
		var multiSrc:String = (animationAssetPaths != null && animationAssetPaths.trim().length > 0)
			? animationAssetPaths
			: primary;

		#if !flxanimate
		if(resolved == RENDER_ANIMATE || resolved == RENDER_MULTIANIMATE)
		{
			FlxG.log.warn('Character $curCharacter: renderType $resolved needs flxanimate, preview falling back to sparrow/multisparrow');
			renderTypeFallback = true;
		}
		#end
		#if flxanimate
		if(resolved == RENDER_MULTIANIMATE && multiSrc.indexOf(',') >= 0)
			trace('Character $curCharacter: multianimateatlas loads the primary Animate atlas ($primary); extra sparrow/packer anim sheets are not merged');
		#end

		switch(resolved)
		{
			#if flxanimate
			case RENDER_ANIMATE | RENDER_MULTIANIMATE:
				atlas = FlxDestroyUtil.destroy(atlas);
				try
				{
					// loadAnimateAtlas does not throw when the folder is missing,
					// it would leave an empty atlas and an invisible preview
					var animJson:String = Paths.getPath('images/' + primary + '/Animation.json', TEXT);
					var animateExists:Bool = Assets.exists(animJson);
					#if MODS_ALLOWED
					if(FileSystem.exists(animJson)) animateExists = true;
					#end
					if(!animateExists)
					{
						try
						{
							if(Reflect.hasField(Paths, 'hasAnimateAtlas') && Reflect.callMethod(Paths, Reflect.field(Paths, 'hasAnimateAtlas'), [primary]) == true)
								animateExists = true;
						}
						catch(e:Dynamic) {}
					}
					if(!animateExists)
						throw 'missing images/$primary/Animation.json';

					atlas = new FlxAnimate();
					atlas.showPivot = false;
					// Primary Animate atlas (V-Slice AnimateAtlas / MultiAnimate primary)
					Paths.loadAnimateAtlas(atlas, primary);
					isAnimateAtlas = true;
				}
				catch(e:Dynamic)
				{
					FlxG.log.warn('Could not load animateatlas $primary: $e — preview falling back to sparrow, renderType kept as $resolved');
					isAnimateAtlas = false;
					renderTypeFallback = true;
					loadSparrowOrMulti(multiSrc);
				}

			#end
			case RENDER_PACKER:
				try
				{
					// getPackerAtlas returns frames even without the .txt, so check first
					var packerTxt:String = Paths.getPath('images/' + primary + '.txt', TEXT);
					var packerExists:Bool = Assets.exists(packerTxt);
					#if MODS_ALLOWED
					if(FileSystem.exists(packerTxt)) packerExists = true;
					#end
					var packFrames = packerExists ? Paths.getPackerAtlas(primary) : null;
					if(packFrames != null && packFrames.frames != null && packFrames.frames.length > 0)
					{
						// Extra per-anim sheets (packer/sparrow) join the same frames
						if(multiSrc.indexOf(',') >= 0)
						{
							for (part in multiSrc.split(','))
							{
								var extra:String = part.trim();
								if(extra.length < 1 || extra == primary) continue;
								var extraFrames = Paths.getAtlas(extra);
								if(extraFrames != null) packFrames.addAtlas(extraFrames, true);
							}
						}
						frames = packFrames;
					}
					else
					{
						FlxG.log.warn('Packer atlas missing for $primary (images/$primary.txt) — preview falling back to sparrow, renderType kept as packer');
						renderTypeFallback = true;
						loadSparrowOrMulti(multiSrc);
					}
				}
				catch(e:Dynamic)
				{
					FlxG.log.warn('Packer load failed $primary: $e — preview falling back to sparrow, renderType kept as packer');
					renderTypeFallback = true;
					loadSparrowOrMulti(multiSrc);
				}

			case RENDER_MULTISPARROW:
				// Concatenate multiple sparrow sheets (like V-Slice MultiSparrowCharacter)
				loadSparrowOrMulti(multiSrc);

			default: // sparrow (extra per-anim sheets still load, type stays sparrow)
				loadSparrowOrMulti(multiSrc);
		}
	}

	/**
	 * Sparrow / MultiSparrow load.
	 * Splits comma paths, trims empties, prefers Paths.getMultiAtlas when available.
	 */
	function loadSparrowOrMulti(pathList:String):Void
	{
		isAnimateAtlas = false;
		var list:String = pathList != null ? pathList : '';
		try
		{
			if(list.indexOf(',') >= 0)
			{
				var parts:Array<String> = [];
				for (p in list.split(','))
				{
					var c:String = p.trim();
					if(c.length > 0 && !parts.contains(c))
						parts.push(c);
				}
				if(parts.length > 1)
					frames = Paths.getMultiAtlas(parts);
				else if(parts.length == 1)
				{
					var single = Paths.getSparrowAtlas(parts[0]);
					frames = single != null ? single : Paths.getMultiAtlas(parts);
				}
			}
			else if(list.length > 0)
			{
				var single = Paths.getSparrowAtlas(list);
				if(single != null)
					frames = single;
				else
					frames = Paths.getMultiAtlas([list]);
			}
		}
		catch(e:Dynamic)
		{
			FlxG.log.warn('Sparrow/multi load failed ($list): $e');
		}
	}

	public static function collectAnimationAssetPaths(defaultAssetPath:String, animations:Array<AnimArray>):String
	{
		var paths:Array<String> = [];
		addCharacterAssetPath(paths, defaultAssetPath);
		if(animations != null)
		{
			for(anim in animations)
				addAnimationAssetPaths(paths, anim.assetPath);
		}
		return paths.join(',');
	}

	public static function getAnimationAssetPathInput(path:String):String
	{
		if(path == null) return '';

		var paths:Array<String> = [];
		for(part in path.split(','))
		{
			var clean:String = getSingleAnimationAssetPathInput(part);
			if(clean.length > 0)
				paths.push(clean);
		}
		return paths.join(',');
	}

	static function getSingleAnimationAssetPathInput(path:String):String
	{
		var clean:String = path != null ? path.trim() : '';
		if(clean.startsWith('images/characters/'))
			return clean.substr('images/characters/'.length);
		if(clean.startsWith('characters/'))
			return clean.substr('characters/'.length);
		return clean;
	}

	public static function resolveAnimationAssetPath(path:String):String
	{
		var clean:String = getAnimationAssetPathInput(path);
		if(clean.length < 1) return '';

		var characterPath:String = 'characters/$clean';
		if(Paths.image(characterPath) != null)
			return characterPath;
		return clean;
	}

	static function addAnimationAssetPaths(paths:Array<String>, path:String):Void
	{
		if(path == null) return;
		for(part in path.split(','))
			addCharacterAssetPath(paths, resolveAnimationAssetPath(part));
	}

	static function addCharacterAssetPath(paths:Array<String>, path:String):Void
	{
		if(path == null) return;
		for(part in path.split(','))
		{
			var clean:String = part.trim();
			if(clean.length > 0 && !paths.contains(clean))
				paths.push(clean);
		}
	}

	override function update(elapsed:Float)
	{
		if(isAnimateAtlas) atlas.update(elapsed);

		if(debugMode || (!isAnimateAtlas && animation.curAnim == null) || (isAnimateAtlas && (atlas.anim.curInstance == null || atlas.anim.curSymbol == null)))
		{
			super.update(elapsed);
			return;
		}

		if(heyTimer > 0)
		{
			var rate:Float = (PlayState.instance != null ? PlayState.instance.playbackRate : 1.0);
			heyTimer -= elapsed * rate;
			if(heyTimer <= 0)
			{
				var anim:String = getAnimationName();
				if(specialAnim && (anim == 'hey' || anim == 'cheer'))
				{
					specialAnim = false;
					dance();
				}
				heyTimer = 0;
			}
		}
		else if(specialAnim && isAnimationFinished())
		{
			specialAnim = false;
			dance();
		}
		else if (getAnimationName().endsWith('miss') && isAnimationFinished())
		{
			dance();
			finishAnimation();
		}

		switch(curCharacter)
		{
			case 'pico-speaker':
				if(animationNotes.length > 0 && Conductor.songPosition > animationNotes[0][0])
				{
					var noteData:Int = 1;
					if(animationNotes[0][1] > 2) noteData = 3;

					noteData += FlxG.random.int(0, 1);
					playAnim('shoot' + noteData, true);
					animationNotes.shift();
				}
				if(isAnimationFinished()) playAnim(getAnimationName(), false, false, animation.curAnim.frames.length - 3);
		}

		if (getAnimationName().startsWith('sing')) holdTimer += elapsed;
		else if(isPlayer) holdTimer = 0;

		if (!isPlayer && holdTimer >= Conductor.stepCrochet * (0.0011 #if FLX_PITCH / (FlxG.sound.music != null ? FlxG.sound.music.pitch : 1) #end) * singDuration)
		{
			dance();
			holdTimer = 0;
		}

		var name:String = getAnimationName();
		if(isAnimationFinished() && hasAnimation('$name-loop'))
			playAnim('$name-loop');

		super.update(elapsed);
	}

	inline public function isAnimationNull():Bool
	{
		return !isAnimateAtlas ? (animation.curAnim == null) : (atlas.anim.curInstance == null || atlas.anim.curSymbol == null);
	}

	var _lastPlayedAnimation:String;
	inline public function getAnimationName():String
	{
		return _lastPlayedAnimation;
	}

	public function isAnimationFinished():Bool
	{
		if(isAnimationNull()) return false;
		return !isAnimateAtlas ? animation.curAnim.finished : atlas.anim.finished;
	}

	public function finishAnimation():Void
	{
		if(isAnimationNull()) return;

		if(!isAnimateAtlas) animation.curAnim.finish();
		else atlas.anim.curFrame = atlas.anim.length - 1;
	}

	/** Alternate miss name: singUPmiss ↔ singUP-Miss */
	public static function alternateMissName(anim:String):String
	{
		if(anim == null) return null;
		if(StringTools.endsWith(anim, '-Miss'))
			return anim.substr(0, anim.length - 5) + 'miss';
		if(StringTools.endsWith(anim, 'miss') && anim.indexOf('-Miss') < 0 && anim.indexOf('miss') == anim.length - 4)
		{
			var base:String = anim.substr(0, anim.length - 4);
			return base + '-Miss';
		}
		return null;
	}

	public function resolveAnimationName(anim:String):String
	{
		if(anim == null) return anim;
		if(animOffsets != null && animOffsets.exists(anim)) return anim;
		var alt:String = alternateMissName(anim);
		if(alt != null && animOffsets != null && animOffsets.exists(alt)) return alt;
		// Also accept if only registered on the animation controller
		if(!isAnimateAtlas && animation != null)
		{
			try {
				if(animation.getByName(anim) != null) return anim;
				if(alt != null && animation.getByName(alt) != null) return alt;
			} catch(e:Dynamic) {}
		}
		#if flxanimate
		if(isAnimateAtlas && atlas != null && atlas.anim != null)
		{
			try {
				@:privateAccess {
					if(atlas.anim.animsMap != null && atlas.anim.animsMap.exists(anim)) return anim;
					if(alt != null && atlas.anim.animsMap.exists(alt)) return alt;
				}
			} catch(e:Dynamic) {}
		}
		#end
		return anim;
	}

	public function hasAnimation(anim:String):Bool
	{
		if(anim == null || anim.length < 1) return false;
		if(animOffsets != null && animOffsets.exists(anim)) return true;
		var alt:String = alternateMissName(anim);
		if(alt != null && animOffsets != null && animOffsets.exists(alt)) return true;
		if(!isAnimateAtlas && animation != null)
		{
			try {
				if(animation.getByName(anim) != null) return true;
				if(alt != null && animation.getByName(alt) != null) return true;
			} catch(e:Dynamic) {}
		}
		#if flxanimate
		if(isAnimateAtlas && atlas != null && atlas.anim != null)
		{
			try {
				@:privateAccess {
					if(atlas.anim.animsMap != null && atlas.anim.animsMap.exists(anim)) return true;
					if(alt != null && atlas.anim.animsMap.exists(alt)) return true;
				}
			} catch(e:Dynamic) {}
		}
		#end
		return false;
	}

	public var animPaused(get, set):Bool;
	private function get_animPaused():Bool
	{
		if(isAnimationNull()) return false;
		// Atlas: paused when NOT playing
		return !isAnimateAtlas ? animation.curAnim.paused : !atlas.anim.isPlaying;
	}
	private function set_animPaused(value:Bool):Bool
	{
		if(isAnimationNull()) return value;
		if(!isAnimateAtlas) animation.curAnim.paused = value;
		else
		{
			if(value) atlas.pauseAnimation();
			else atlas.resumeAnimation();
		}

		return value;
	}

	public var danced:Bool = false;

	/**
	 * FOR GF DANCING SHIT
	 */
	public function dance()
	{
		if (!debugMode && !skipDance && !specialAnim)
		{
			if(danceIdle)
			{
				danced = !danced;

				if (danced)
					playAnim('danceRight' + idleSuffix);
				else
					playAnim('danceLeft' + idleSuffix);
			}
			else if(hasAnimation('idle' + idleSuffix))
				playAnim('idle' + idleSuffix);
		}
	}

	public function playAnim(AnimName:String, Force:Bool = false, Reversed:Bool = false, Frame:Int = 0):Void
	{
		specialAnim = false;
		var resolved:String = resolveAnimationName(AnimName);
		if(!isAnimateAtlas)
		{
			if(animation != null)
				animation.play(resolved, Force, Reversed, Frame);
		}
		else
		{
			if(atlas != null && atlas.anim != null)
			{
				atlas.anim.play(resolved, Force, Reversed, Frame);
				atlas.update(0);
			}
		}
		_lastPlayedAnimation = resolved;

		if (hasAnimation(resolved) || hasAnimation(AnimName))
		{
			var daOffset:Array<Dynamic> = null;
			var key:String = resolved;
			// BETADCIU: player side prefers playerOffsets
			if(isPlayer && animPlayerOffsets != null && animPlayerOffsets.exists(key))
				daOffset = animPlayerOffsets.get(key);
			else if(animOffsets != null && animOffsets.exists(key))
				daOffset = animOffsets.get(key);
			else if(animOffsets != null && animOffsets.exists(AnimName))
				daOffset = animOffsets.get(AnimName);

			if(daOffset != null && daOffset.length > 1)
				offset.set(daOffset[0], daOffset[1]);
		}

		if (curCharacter != null && (curCharacter.startsWith('gf-') || curCharacter == 'gf'))
		{
			if (resolved == 'singLEFT' || AnimName == 'singLEFT')
				danced = true;
			else if (resolved == 'singRIGHT' || AnimName == 'singRIGHT')
				danced = false;
			if (resolved == 'singUP' || resolved == 'singDOWN' || AnimName == 'singUP' || AnimName == 'singDOWN')
				danced = !danced;
		}
	}

	function loadMappedAnims():Void
	{
		try
		{
			var songData:SwagSong = Song.getChart('picospeaker', Paths.formatToSongPath(Song.loadedSongName));
			if(songData != null)
				for (section in songData.notes)
					for (songNotes in section.sectionNotes)
						animationNotes.push(songNotes);

			TankmenBG.animationNotes = animationNotes;
			animationNotes.sort(sortAnims);
		}
		catch(e:Dynamic) {}
	}

	function sortAnims(Obj1:Array<Dynamic>, Obj2:Array<Dynamic>):Int
	{
		return FlxSort.byValues(FlxSort.ASCENDING, Obj1[0], Obj2[0]);
	}

	public var danceEveryNumBeats:Int = 2;
	private var settingCharacterUp:Bool = true;
	public function recalculateDanceIdle() {
		var lastDanceIdle:Bool = danceIdle;
		danceIdle = (hasAnimation('danceLeft' + idleSuffix) && hasAnimation('danceRight' + idleSuffix));

		if(settingCharacterUp)
		{
			danceEveryNumBeats = (danceIdle ? 1 : 2);
		}
		else if(lastDanceIdle != danceIdle)
		{
			var calc:Float = danceEveryNumBeats;
			if(danceIdle)
				calc /= 2;
			else
				calc *= 2;

			danceEveryNumBeats = Std.int(Math.max(1, Math.round(calc)));
		}
		if(danceEveryNumBeats < 1) danceEveryNumBeats = 1;
		settingCharacterUp = false;
	}

	public function addOffset(name:String, x:Float = 0, y:Float = 0)
	{
		animOffsets[name] = [x, y];
	}

	public function addPlayerOffset(name:String, x:Float = 0, y:Float = 0)
	{
		animPlayerOffsets.set(name, [x, y]);
	}

	public function getAnimPlayerOffset(name:String):Array<Float>
	{
		if(animPlayerOffsets.exists(name))
			return animPlayerOffsets.get(name);
		return [0, 0];
	}

	public function quickAnimAdd(name:String, anim:String)
	{
		animation.addByPrefix(name, anim, 24, false);
	}

	// Atlas support
	// special thanks ne_eo for the references, you're the goat!!
	@:allow(states.editors.CharacterEditorState)
	public var isAnimateAtlas:Bool = false;
	#if flxanimate
	public var atlas:FlxAnimate;
	public override function draw()
	{
		var lastAlpha:Float = alpha;
		var lastColor:FlxColor = color;
		if(missingCharacter)
		{
			alpha *= 0.6;
			color = FlxColor.BLACK;
		}

		if(isAnimateAtlas)
		{
			if(atlas.anim.curInstance != null)
			{
				copyAtlasValues();
				atlas.draw();
				alpha = lastAlpha;
				color = lastColor;
				if(missingCharacter && visible)
				{
					missingText.x = getMidpoint().x - 150;
					missingText.y = getMidpoint().y - 10;
					missingText.draw();
				}
			}
			return;
		}
		super.draw();
		if(missingCharacter && visible)
		{
			alpha = lastAlpha;
			color = lastColor;
			missingText.x = getMidpoint().x - 150;
			missingText.y = getMidpoint().y - 10;
			missingText.draw();
		}
	}

	public function copyAtlasValues()
	{
		@:privateAccess
		{
			atlas.cameras = cameras;
			atlas.scrollFactor = scrollFactor;
			atlas.scale = scale;
			atlas.offset = offset;
			atlas.origin = origin;
			atlas.x = x;
			atlas.y = y;
			atlas.angle = angle;
			atlas.alpha = alpha;
			atlas.visible = visible;
			atlas.flipX = flipX;
			atlas.flipY = flipY;
			atlas.shader = shader;
			atlas.antialiasing = antialiasing;
			atlas.colorTransform = colorTransform;
			atlas.color = color;
		}
	}

	public override function destroy()
	{
		atlas = FlxDestroyUtil.destroy(atlas);
		super.destroy();
	}
	#end
}