package funkin.data.objects.game.note;

import haxe.Json;
import funkin.data.objects.game.note.data.Note;
import funkin.data.objects.game.note.data.Note.NoteSkinConfig;
import funkin.data.objects.game.note.data.Note.NoteSkinAnim;
import funkin.data.objects.game.note.data.Note.NoteSkinUiAsset;
import funkin.data.objects.game.note.data.Note.HoldNoteCoverConfig;
import funkin.data.objects.game.note.data.NoteSplash;
import funkin.data.objects.CharactersData as Character;
using StringTools;

/**
 * noteStyle controller — Pico Engine v2 format.
 *
 * Files:
 *   data/notestyles/<name>.json
 *   scripts/states/notestyle.lua        (preferred Lua)
 *   scripts/states/notestyle/<name>.lua
 *   data/notestyles/<name>/notestyle.json
 *   data/notestyles/<name>.lua          (legacy)
 * Character styles (pico_assets via Paths.getPicoFunkinFolder):
 *   JSON notes     → data/noteSkins/<name>.json
 *   JSON splashes  → data/noteSplashes/<name>.json
 *   Images notes   → ui/noteSkins/
 *   Images splash  → ui/noteSplashes/
 * Song styles use data/notestyles + Paths.image (noteSkins)
 * Character styles gated by Preferences.useCharacterNoteStyle (Gameplay Settings)
 *
 * Supported JSON formats (all merge into PicoNoteStyleRuntime):
 *   1) Official FNF V-Slice (NoteStyleData 1.1.0)
 *   2) Pico data_Assets
 *   3) Pico v2 assets.noteSkin_assets + Splash_data
 * Paths:
 *   Song styles  → data/notestyles/<name>.json
 *   Char styles  → Paths.getPicoFunkinFolder('data/noteSkins/<name>.json')
 * Lua: scripts/states/notestyle/<name>.lua
 * Splash ONLY from notestyle (no separate noteSplash.json required).
 */
typedef PicoNoteAnim = {
	/** Atlas frame prefix (Sparrow) */
	@:optional var prefix:String;
	/** Optional animation id used when adding/playing the anim (noteSplash_splashAnimations name) */
	@:optional var name:String;
	@:optional var fps:Null<Int>;
	@:optional var loop:Null<Bool>;
	@:optional var indices:Array<Int>;
	/** Official FNF animation fields: flip the frames horizontally/vertically */
	@:optional var flipX:Null<Bool>;
	@:optional var flipY:Null<Bool>;
	/** Official FNF per-animation offsets [x, y] */
	@:optional var offsets:Array<Float>;
}

typedef PicoSplashData = {
	@:optional var splash_sprite:String;
	@:optional var splash_offsets:Array<Float>;
	@:optional var splash_animations:Dynamic;
}

typedef PicoNoteSkinAssets = {
	@:optional var note_sprite:String;
	@:optional var note_position:Array<Float>;
	@:optional var note_animations:Dynamic;
}

typedef PicoNoteStyleFile = {
	@:optional var note_Name:String;
	@:optional var author:String;
	@:optional var fallback:Dynamic;
	@:optional var assets:Dynamic;
}

/** Runtime bag used by Note / NoteSplash / StrumNote / Lua */
typedef PicoNoteStyleRuntime = {
	var name:String;
	var author:String;
	var fallback:String;
	/**
	 * useNoteSkins from noteStyle JSON:
	 *   "Player"   → only player (mustPress)
	 *   "Opponent" → only opponent (!mustPress)
	 *   "Both"     → player + opponent
	 *   "Disabled" → ignore character style, use song/funkin
	 */
	var useNoteSkins:String;
	var noteSprite:String;
	var holdSprite:String;
	var strumSprite:String;
	var notePosition:Array<Float>;
	var noteAnims:Map<String, PicoNoteAnim>;
	var holdAnims:Map<String, PicoNoteAnim>;
	var strumAnims:Map<String, PicoNoteAnim>;
	var splashSprite:String;
	var splashOffsets:Array<Float>;
	/** assets.noteStrumline.offsets from the official format */
	var strumOffsets:Array<Float>;
	var splashAnims:Map<String, Array<PicoNoteAnim>>;
	/** noteSplash_splashEnabled — when false, note splashes are not spawned */
	var splashEnabled:Bool;
	/** noteSplash_Opacity 0-1 (or 0-100) — multiplies Preferences.splashAlpha */
	var splashOpacity:Float;
	var allowRGB:Bool;
	var allowPixel:Bool;
	var noteScale:Float;
	var holdScale:Float;
	var strumScale:Float;
	var splashScale:Float;
	var uiAssets:Map<String, NoteSkinUiAsset>;
	var raw:Dynamic;
	var luaPath:String;
	var jsonPath:String;
	var psychConfig:NoteSkinConfig;
}

class NoteState
{
	public static var noteStyle(default, null):NoteStyleData = new NoteStyleData();
	public static var notestyles(default, null):NoteStyleData = noteStyle;
	public static var noteStyles(default, null):NoteStyleData = noteStyle;

	public static function songStyle(?mustPress:Bool = true):String
		return noteStyle.songStyle(mustPress);

	public static function clearCache():Void
		noteStyle.clearCache();

	/** Active runtime for current song side */
	public static function runtime(?mustPress:Bool = true):PicoNoteStyleRuntime
		return noteStyle.getRuntime(songStyle(mustPress), noteStyle.usesCharacterNoteStyle(mustPress));

	public static function splashEnabled(?mustPress:Bool = true):Bool
		return noteStyle.splashEnabled(null, mustPress);

	public static function splashOpacity(?mustPress:Bool = true):Float
		return noteStyle.splashOpacity(null, mustPress);
}

class NoteStyleData
{
	var runtimeCache:Map<String, PicoNoteStyleRuntime> = new Map();
	/** Styles currently loading, to block fallback loops (A -> B -> A) like Note.hx does */
	var loadingStack:Array<String> = [];
	public function new() {}
	public function clearCache():Void
	{
		runtimeCache = new Map();
		loadingStack = [];
		try
		{
			Note.noteSkinConfigs.clear();
		}
		catch(e:Dynamic) {}
	}

	public function songStyle(?mustPress:Bool = true):String
	{
		var charStyle:String = characterNoteStyleKey(mustPress);
		if(charStyle != null && charStyle.length > 0)
			return charStyle;
		var song:String = songNoteStyle();
		if(song != null && song.length > 0)
			return song;
		return defaultSongNoteStyle();
	}

	public function usesCharacterNoteStyle(mustPress:Bool):Bool
	{
		var key:String = characterNoteStyleKey(mustPress);
		return key != null && key.length > 0;
	}

	public function characterNoteStyleKey(mustPress:Bool):String
	{
		// 1) Global Gameplay option: Preferences.useNoteSkins
		//    Both | Player | Opponent | Disabled
		var prefMode:String = resolveUseNoteSkinsPref();
		if(prefMode == 'Disabled')
			return null;

		// Legacy bool toggle (still respected if present)
		try
		{
			var flag:Dynamic = Reflect.field(Preferences.data, 'useCharacterNoteStyle');
			if(flag == false || flag == 0)
				return null;
			if(flag != null && Std.isOfType(flag, String))
			{
				var s:String = Std.string(flag).trim().toLowerCase();
				if(s == 'false' || s == '0' || s == 'off' || s == 'no')
					return null;
			}
		}
		catch(e:Dynamic) {}

		if(PlayState.instance == null) return null;
		var char:Character = mustPress ? PlayState.instance.boyfriend : PlayState.instance.dad;
		if(char == null) return null;
		var rawStyle:Dynamic = Reflect.field(char, 'noteStyle');
		if(rawStyle == null || Std.string(rawStyle).trim().length < 1)
			return null;
		var raw:String = Std.string(rawStyle).trim();
		var key:String = normalizeCharacterNoteStyleName(raw);
		if(key == null || key.length < 1)
			key = raw;
		if(key == null || key.length < 1)
			return null;

		// 2) Per-character noteStyle JSON: useNoteSkins
		var styleMode:String = peekUseNoteSkins(key, true);

		// Combine pref + JSON (most restrictive wins)
		if(!useNoteSkinsAllows(prefMode, mustPress))
			return null;
		if(!useNoteSkinsAllows(styleMode, mustPress))
			return null;

		return key;
	}

	/** Preferences.useNoteSkins → Player | Opponent | Both | Disabled */
	public function resolveUseNoteSkinsPref():String
	{
		try
		{
			var raw:Dynamic = Reflect.field(Preferences.data, 'useCharactersNoteSkins');
			if(raw == null) raw = Reflect.field(Preferences.data, 'useNoteSkins');
			if(raw == null) raw = Reflect.field(Preferences.data, 'noteskinsCharacters');
			if(raw == null) return 'Both';
			return normalizeUseNoteSkinsMode(Std.string(raw));
		}
		catch(e:Dynamic) {}
		return 'Both';
	}

	public static function normalizeUseNoteSkinsMode(value:String):String
	{
		if(value == null) return 'Both';
		var mode:String = value.trim().toLowerCase();
		if(mode == 'player' || mode == 'bf' || mode == 'boyfriend') return 'Player';
		if(mode == 'opponent' || mode == 'dad' || mode == 'enemy') return 'Opponent';
		if(mode == 'disabled' || mode == 'off' || mode == 'false' || mode == '0' || mode == 'none') return 'Disabled';
		return 'Both';
	}

	/** Whether this side (mustPress) is allowed for the given mode */
	public static function useNoteSkinsAllows(mode:String, mustPress:Bool):Bool
	{
		var m:String = normalizeUseNoteSkinsMode(mode);
		switch(m)
		{
			case 'Disabled': return false;
			case 'Player': return mustPress;
			case 'Opponent': return !mustPress;
			default: return true; // Both
		}
	}

	/**
	 * Read useNoteSkins from character noteStyle JSON without full merge.
	 * Returns: Player | Opponent | Both | Disabled
	 */
	public function peekUseNoteSkins(style:String, fromCharacter:Bool = true):String
	{
		if(style == null || style.length < 1) return 'Both';
		var cacheKey:String = noteStyleKey(style) + (fromCharacter ? '#char' : '#song');
		if(runtimeCache.exists(cacheKey))
		{
			var cached = runtimeCache.get(cacheKey);
			if(cached != null && cached.useNoteSkins != null && cached.useNoteSkins.length > 0)
				return cached.useNoteSkins;
		}
		// Light header parse
		var paths = findJsonPaths(noteStyleKey(style), fromCharacter);
		for (p in paths)
		{
			var rawText:String = readText(p);
			if(rawText == null || rawText.trim().length < 1) continue;
			try
			{
				var data:Dynamic = Json.parse(rawText);
				var uns:Dynamic = Reflect.field(data, 'useCharactersNoteSkins');
				if(uns == null) uns = Reflect.field(data, 'useNoteSkins');
				if(uns == null) uns = Reflect.field(data, 'useNoteSkin');
				if(uns == null) continue;
				var mode:String = Std.string(uns).trim().toLowerCase();
				if(mode == 'player' || mode == 'bf' || mode == 'boyfriend') return 'Player';
				if(mode == 'opponent' || mode == 'dad' || mode == 'enemy') return 'Opponent';
				if(mode == 'disabled' || mode == 'off' || mode == 'false' || mode == '0' || mode == 'none') return 'Disabled';
				return 'Both';
			}
			catch(e:Dynamic) {}
		}
		return 'Both';
	}

	public function songNoteStyle():String
	{
		var skin:String = null;
		if(PlayState.SONG != null) skin = PlayState.SONG.noteStyle;
		var clean:String = normalizeSongNoteStyleName(skin);
		if(clean.length < 1 && PlayState.isPixelStage)
			clean = defaultSongNoteStyle();
		return clean;
	}

	public function defaultSongNoteStyle():String
	{
		if(PlayState.isPixelStage && textExists('data/notestyles/pixel.json'))
			return 'pixel';
		if(textExists('data/notestyles/funkin.json'))
			return 'funkin';
		if(folderStyleExists('funkin')) return 'funkin';
		return Note.defaultNoteSkin;
	}

	public function normalizeSongNoteStyleName(skin:String):String
	{
		if(skin == null) return '';
		var clean:String = skin.trim().replace('\\', '/');
		if(clean.length < 1) return '';
		var lower:String = clean.toLowerCase();
		if(lower == 'default' || lower == 'normal') return '';
		if(clean.startsWith('images/')) clean = clean.substr(7);
		if(clean.startsWith('data/notestyles/')) clean = clean.substr(16);
		if(clean.startsWith('notestyles/')) clean = clean.substr(11);
		for (ext in ['.png', '.xml', '.json', '.lua'])
			if(clean.endsWith(ext)) clean = clean.substr(0, clean.length - ext.length);
		var styleKey:String = noteStyleKey(clean);
		if(styleKey.length > 0 && (textExists('data/notestyles/' + styleKey + '.json') || folderStyleExists(styleKey)))
			return styleKey;
		return styleKey.length > 0 ? styleKey : clean;
	}

	public function normalizeCharacterNoteStyleName(skin:String):String
	{
		if(skin == null) return '';
		var clean:String = skin.trim().replace('\\', '/');
		if(clean.length < 1) return '';
		var lower:String = clean.toLowerCase();
		if(lower == 'default' || lower == 'normal') return '';
		if(clean.startsWith('data/noteSkins/')) clean = clean.substr(15);
		if(clean.startsWith('data/noteSplashes/')) clean = clean.substr(18);
		if(clean.startsWith('ui/noteSkins/')) clean = clean.substr(13);
		if(clean.startsWith('ui/noteSplashes/')) clean = clean.substr(16);
		if(clean.startsWith('game/custom-notes/data/')) clean = clean.substr(23);
		if(clean.startsWith('custom-notes/data/')) clean = clean.substr(18);
		if(clean.startsWith('data/')) clean = clean.substr(5);
		for (ext in ['.png', '.xml', '.json', '.lua'])
			if(clean.endsWith(ext)) clean = clean.substr(0, clean.length - ext.length);
		return noteStyleKey(clean);
	}

	public function noteStyleKey(value:String):String
	{
		if(value == null) return '';
		var clean:String = value.trim().replace('\\', '/');
		if(clean.indexOf('/') >= 0)
			clean = clean.substring(clean.lastIndexOf('/') + 1);
		return clean;
	}

	public function normalizeStyle(?style:String):String
	{
		if(style == null || style.trim().length < 1)
			return defaultSongNoteStyle();
		var song:String = normalizeSongNoteStyleName(style);
		if(song.length > 0) return song;
		var character:String = normalizeCharacterNoteStyleName(style);
		return character.length > 0 ? character : defaultSongNoteStyle();
	}

	// ---------- Load v2 JSON + optional .lua ----------

	public function getRuntime(style:String, fromCharacter:Bool = false):PicoNoteStyleRuntime
	{
		var key:String = normalizeStyle(style);
		var cacheKey:String = key + (fromCharacter ? '#char' : '#song');
		if(runtimeCache.exists(cacheKey))
			return runtimeCache.get(cacheKey);

		var rt:PicoNoteStyleRuntime = loadRuntime(key, fromCharacter);
		ensureDefaultPsychAnims(rt);
		runtimeCache.set(cacheKey, rt);
		return rt;
	}

	function loadRuntime(style:String, fromCharacter:Bool):PicoNoteStyleRuntime
	{
		var rt:PicoNoteStyleRuntime = emptyRuntime(style);
		var paths = findJsonPaths(style, fromCharacter);
		var rawText:String = null;
		for (p in paths)
		{
			rawText = readText(p);
			if(rawText != null && rawText.trim().length > 0)
			{
				rt.jsonPath = p;
				break;
			}
		}

		if(rawText != null)
		{
			try
			{
				var data:Dynamic = Json.parse(rawText);
				applyJsonToRuntime(rt, data);
			}
			catch(e:Dynamic)
			{
				trace('[NoteData] parse failed ' + style + ': ' + e);
			}
		}

		// Recursive fallback, FNF style: anything this style does not define
		// is inherited from the fallback style, then ITS fallback, and so on.
		// A style with no JSON at all inherits from the default style
		// (funkin/pixel) instead of loading empty.
		var fallbackStyle:String = rt.fallback;
		if((fallbackStyle == null || fallbackStyle.length < 1) && rawText == null)
		{
			var def:String = defaultSongNoteStyle();
			if(def != null && def.length > 0 && def != style)
				fallbackStyle = def;
		}
		if(fallbackStyle != null && fallbackStyle.length > 0 && fallbackStyle != style)
		{
			var stackKey:String = style + (fromCharacter ? '#char' : '#song');
			if(loadingStack.indexOf(stackKey) >= 0)
			{
				trace('[NoteData] Fallback loop blocked: ' + stackKey);
			}
			else
			{
				loadingStack.push(stackKey);
				try
				{
					var parent:PicoNoteStyleRuntime = null;
					if(fromCharacter)
					{
						// Character style falls back inside pico_assets first,
						// then to the shared data/notestyles (same as Note.hx)
						parent = getRuntime(fallbackStyle, true);
						if(parent == null || parent.jsonPath == null)
							parent = getRuntime(fallbackStyle, false);
					}
					else
						parent = getRuntime(fallbackStyle, false);
					if(parent != null)
						rt = mergeRuntime(parent, rt);
				}
				catch(e:Dynamic)
				{
					trace('[NoteData] Failed fallback "' + fallbackStyle + '" for ' + style + ': ' + e);
				}
				loadingStack.remove(stackKey);
			}
		}

		rt.luaPath = findLuaPath(style, fromCharacter);
		rt.psychConfig = toPsychConfig(rt);

		// Keep Note cache in sync for legacy callers
		try
		{
			if(rt.psychConfig != null)
				Note.noteSkinConfigs.set(style, rt.psychConfig);
		}
		catch(e:Dynamic) {}

		return rt;
	}

	function emptyRuntime(style:String):PicoNoteStyleRuntime
	{
		return {
			name: style,
			author: '',
			fallback: null,
			useNoteSkins: 'Both',
			noteSprite: Note.defaultNoteSkin,
			holdSprite: null,
			strumSprite: null,
			notePosition: [0, 0],
			noteAnims: new Map(),
			holdAnims: new Map(),
			strumAnims: new Map(),
			splashSprite: null,
			splashOffsets: [0, 0],
			strumOffsets: [0, 0],
			splashAnims: new Map(),
			splashEnabled: true,
			splashOpacity: 1.0,
			allowRGB: true,
			allowPixel: false,
			noteScale: 0.7,
			holdScale: 0.7,
			strumScale: 0.7,
			splashScale: 1.0,
			uiAssets: new Map(),
			raw: null,
			luaPath: null,
			jsonPath: null,
			psychConfig: null
		};
	}

	function applyJsonToRuntime(rt:PicoNoteStyleRuntime, data:Dynamic):Void
	{
		if(data == null) return;
		rt.raw = data;

		// Official format version (FNF is on 1.1.0): warn, but still load,
		// so a newer style degrades gracefully instead of breaking.
		if(Reflect.hasField(data, 'version') && Reflect.field(data, 'version') != null)
		{
			var ver:String = Std.string(Reflect.field(data, 'version')).trim();
			var major:Null<Int> = Std.parseInt(ver.split('.')[0]);
			if(major != null && major > 1)
				trace('[NoteData] noteStyle "' + rt.name + '" uses format version ' + ver + ' (newer than 1.1.0); unknown fields will be ignored.');
		}

		// Shared header (official + Pico)
		if(Reflect.hasField(data, 'name'))
			rt.name = Std.string(Reflect.field(data, 'name'));
		else if(Reflect.hasField(data, 'noteStyle_Name'))
			rt.name = Std.string(Reflect.field(data, 'noteStyle_Name'));
		else if(Reflect.hasField(data, 'note_Name'))
			rt.name = Std.string(Reflect.field(data, 'note_Name'));
		if(Reflect.hasField(data, 'author'))
			rt.author = Std.string(Reflect.field(data, 'author'));
		var fb:Dynamic = Reflect.field(data, 'fallback');
		if(fb != null && Std.string(fb) != 'null' && Std.string(fb).trim().length > 0)
			rt.fallback = Std.string(fb).trim();

		// useNoteSkins: Player | Opponent | Both | Disabled
		var uns:Dynamic = Reflect.field(data, 'useCharactersNoteSkins');
		if(uns == null) uns = Reflect.field(data, 'useNoteSkins');
		if(uns == null) uns = Reflect.field(data, 'useNoteSkin');
		if(uns == null) uns = Reflect.field(data, 'noteSkins');
		if(uns != null)
		{
			var mode:String = Std.string(uns).trim().toLowerCase();
			if(mode == 'player' || mode == 'bf' || mode == 'boyfriend')
				rt.useNoteSkins = 'Player';
			else if(mode == 'opponent' || mode == 'dad' || mode == 'enemy')
				rt.useNoteSkins = 'Opponent';
			else if(mode == 'disabled' || mode == 'off' || mode == 'false' || mode == '0' || mode == 'none')
				rt.useNoteSkins = 'Disabled';
			else
				rt.useNoteSkins = 'Both';
		}

		// 1) Pico format: noteStyle_Assets / data_Assets
		var dataAssets:Dynamic = Reflect.field(data, 'noteStyle_Assets');
		if(dataAssets == null) dataAssets = Reflect.field(data, 'noteStyle_assets');
		if(dataAssets == null) dataAssets = Reflect.field(data, 'data_Assets');
		if(dataAssets == null) dataAssets = Reflect.field(data, 'dataAssets');
		if(dataAssets != null)
		{
			parseNewDataAssets(rt, dataAssets);
			var uiRoot:Dynamic = Reflect.field(data, 'UI_Assets');
			if(uiRoot == null) uiRoot = Reflect.field(data, 'ui_Assets');
			if(uiRoot == null) uiRoot = Reflect.field(dataAssets, 'UI_Assets');
			parseUiBlocks(rt, uiRoot);
			// Root first, UI_Assets last: Pico character styles declare
			// allowRGB/allowPixel inside UI_Assets and that must win.
			applyAllowFlags(rt, data);
			applyAllowFlags(rt, dataAssets);
			applyAllowFlags(rt, uiRoot);
			syncScalesFromStrum(rt);
			return;
		}

		var assets:Dynamic = Reflect.field(data, 'assets');
		if(assets != null)
		{
			// 2) Official FNF V-Slice: assets.note / noteStrumline / holdNote / noteSplash
			if(Reflect.hasField(assets, 'note') || Reflect.hasField(assets, 'noteStrumline'))
			{
				parseOfficialAssets(rt, assets);
				parseUiBlocks(rt, assets); // countdown*, judgement*, combo* live under assets too
				applyAllowFlags(rt, assets);
				// isPixel on note / noteStrumline
				var noteBlk:Dynamic = Reflect.field(assets, 'note');
				if(noteBlk != null && Reflect.field(noteBlk, 'isPixel') == true)
					rt.allowPixel = true;
				var strumBlk:Dynamic = Reflect.field(assets, 'noteStrumline');
				if(strumBlk != null && Reflect.field(strumBlk, 'isPixel') == true)
					rt.allowPixel = true;
				syncScalesFromStrum(rt);
				return;
			}

			// 3) Pico v2: assets.noteSkin_assets + Splash_data
			if(Reflect.hasField(assets, 'noteSkin_assets'))
			{
				parseNoteSkinAssets(rt, Reflect.field(assets, 'noteSkin_assets'));
				parseSplashData(rt, Reflect.field(assets, 'Splash_data'));
				parseUiBlocks(rt, assets);
				applyAllowFlags(rt, assets);
				if(Reflect.hasField(assets, 'strum_scale'))
				{
					var ss:Float = Std.parseFloat(Std.string(Reflect.field(assets, 'strum_scale')));
					if(!Math.isNaN(ss) && ss > 0) rt.strumScale = ss;
				}
				if(Reflect.hasField(assets, 'splash_scale'))
				{
					var sps:Float = Std.parseFloat(Std.string(Reflect.field(assets, 'splash_scale')));
					if(!Math.isNaN(sps) && sps > 0) rt.splashScale = sps;
				}
				syncScalesFromStrum(rt);
				return;
			}
		}

		// 4) Legacy Psych NoteSkinConfig cache
		try
		{
			var legacy:NoteSkinConfig = Note.getNoteSkinConfig(rt.name, false);
			if(legacy != null)
			{
				rt.psychConfig = legacy;
				if(legacy.noteAssetPath != null) rt.noteSprite = legacy.noteAssetPath;
				if(legacy.noteSplashAssetPath != null) rt.splashSprite = legacy.noteSplashAssetPath;
				rt.allowRGB = legacy.allowRGB != false;
				rt.allowPixel = legacy.allowPixel == true;
				if(legacy.noteScale > 0) rt.noteScale = legacy.noteScale;
			}
		}
		catch(e:Dynamic) {}
	}

	inline function syncScalesFromStrum(rt:PicoNoteStyleRuntime):Void
	{
		if(rt == null) return;
		if(rt.strumScale > 0)
		{
			if(rt.noteScale <= 0) rt.noteScale = rt.strumScale;
			if(rt.holdScale <= 0) rt.holdScale = rt.strumScale;
		}
	}

	/**
	 * Official FNF NoteStyleData (v1.1.0) → PicoNoteStyleRuntime
	 * assets.note / noteStrumline / holdNote / noteSplash / countdown* / judgement* / combo*
	 */
	function parseOfficialAssets(rt:PicoNoteStyleRuntime, assets:Dynamic):Void
	{
		if(assets == null) return;

		// ---- note ----
		var note:Dynamic = Reflect.field(assets, 'note');
		if(note != null)
		{
			var path:Dynamic = Reflect.field(note, 'assetPath');
			if(path != null && Std.string(path).trim().length > 0)
				rt.noteSprite = cleanOfficialAssetPath(Std.string(path));

			var sc:Dynamic = Reflect.field(note, 'scale');
			if(sc != null)
			{
				var sf:Float = Std.parseFloat(Std.string(sc));
				if(!Math.isNaN(sf) && sf > 0)
				{
					rt.noteScale = sf;
					if(rt.holdScale <= 0) rt.holdScale = sf;
				}
			}

			var off:Dynamic = Reflect.field(note, 'offsets');
			if(off != null && Std.isOfType(off, Array))
			{
				var arr:Array<Dynamic> = cast off;
				rt.notePosition = [
					arr.length > 0 ? Std.parseFloat(Std.string(arr[0])) : 0,
					arr.length > 1 ? Std.parseFloat(Std.string(arr[1])) : 0
				];
			}

			if(Reflect.field(note, 'isPixel') == true)
				rt.allowPixel = true;

			// data.left/down/up/right → noteAnims
			var ndata:Dynamic = Reflect.field(note, 'data');
			if(ndata != null)
			{
				for (dir in ['left', 'down', 'up', 'right'])
				{
					var entry:Dynamic = Reflect.field(ndata, dir);
					var anim = officialAnimFromEntry(entry);
					if(anim != null)
					{
						rt.noteAnims.set(dir, anim);
						// Psych color aliases
						switch(dir)
						{
							case 'left': rt.noteAnims.set('purple', anim);
							case 'down': rt.noteAnims.set('blue', anim);
							case 'up': rt.noteAnims.set('green', anim);
							case 'right': rt.noteAnims.set('red', anim);
						}
					}
				}
			}
		}

		// ---- holdNote ----
		var hold:Dynamic = Reflect.field(assets, 'holdNote');
		if(hold != null)
		{
			var hpath:Dynamic = Reflect.field(hold, 'assetPath');
			if(hpath != null && Std.string(hpath).trim().length > 0)
				rt.holdSprite = cleanOfficialAssetPath(Std.string(hpath));
			var hsc:Dynamic = Reflect.field(hold, 'scale');
			if(hsc != null)
			{
				var hf:Float = Std.parseFloat(Std.string(hsc));
				if(!Math.isNaN(hf) && hf > 0) rt.holdScale = hf;
			}
			if(Reflect.field(hold, 'isPixel') == true)
				rt.allowPixel = true;
		}

		// ---- noteStrumline ----
		var strum:Dynamic = Reflect.field(assets, 'noteStrumline');
		if(strum != null)
		{
			var spath:Dynamic = Reflect.field(strum, 'assetPath');
			if(spath != null && Std.string(spath).trim().length > 0)
				rt.strumSprite = cleanOfficialAssetPath(Std.string(spath));

			var ssc:Dynamic = Reflect.field(strum, 'scale');
			if(ssc != null)
			{
				var sf2:Float = Std.parseFloat(Std.string(ssc));
				if(!Math.isNaN(sf2) && sf2 > 0) rt.strumScale = sf2;
			}

			var soff:Dynamic = Reflect.field(strum, 'offsets');
			if(soff != null && Std.isOfType(soff, Array))
			{
				var sarr:Array<Dynamic> = cast soff;
				rt.strumOffsets = [
					sarr.length > 0 ? Std.parseFloat(Std.string(sarr[0])) : 0,
					sarr.length > 1 ? Std.parseFloat(Std.string(sarr[1])) : 0
				];
			}

			if(Reflect.field(strum, 'isPixel') == true)
				rt.allowPixel = true;

			var sdata:Dynamic = Reflect.field(strum, 'data');
			if(sdata != null)
			{
				// leftStatic → static0, leftPress → pressed0, leftConfirm → confirm0
				var dirs:Array<String> = ['left', 'down', 'up', 'right'];
				var dirIds:Array<Int> = [0, 1, 2, 3];
				for (i in 0...dirs.length)
				{
					var d:String = dirs[i];
					var id:Int = dirIds[i];
					var st = officialAnimFromEntry(Reflect.field(sdata, d + 'Static'));
					var pr = officialAnimFromEntry(Reflect.field(sdata, d + 'Press'));
					var cf = officialAnimFromEntry(Reflect.field(sdata, d + 'Confirm'));
					var ch = officialAnimFromEntry(Reflect.field(sdata, d + 'ConfirmHold'));
					if(st != null)
					{
						rt.strumAnims.set('static' + id, st);
						rt.strumAnims.set(d + 'static', st);
						rt.strumAnims.set('note' + capitalize(d) + 'Static', st);
					}
					if(pr != null)
					{
						rt.strumAnims.set('pressed' + id, pr);
						rt.strumAnims.set(d + 'press', pr);
						rt.strumAnims.set('note' + capitalize(d) + 'Press', pr);
					}
					if(cf != null)
					{
						rt.strumAnims.set('confirm' + id, cf);
						rt.strumAnims.set(d + 'confirm', cf);
						rt.strumAnims.set('note' + capitalize(d) + 'Confirm', cf);
					}
					if(ch != null)
					{
						rt.strumAnims.set('confirm-hold' + id, ch);
						rt.strumAnims.set(d + 'confirmhold', ch);
						rt.strumAnims.set('note' + capitalize(d) + 'ConfirmHold', ch);
					}
				}
				normalizeStrumAnimKeys(rt);
			}
		}

		// ---- noteSplash ----
		var splash:Dynamic = Reflect.field(assets, 'noteSplash');
		if(splash != null)
		{
			var spath2:Dynamic = Reflect.field(splash, 'assetPath');
			if(spath2 != null && Std.string(spath2).trim().length > 0)
				rt.splashSprite = cleanOfficialAssetPath(Std.string(spath2));

			var spOff:Dynamic = Reflect.field(splash, 'offsets');
			if(spOff != null && Std.isOfType(spOff, Array))
			{
				var sa:Array<Dynamic> = cast spOff;
				rt.splashOffsets = [
					sa.length > 0 ? Std.parseFloat(Std.string(sa[0])) : 0,
					sa.length > 1 ? Std.parseFloat(Std.string(sa[1])) : 0
				];
			}

			var spsc:Dynamic = Reflect.field(splash, 'scale');
			if(spsc != null)
			{
				var spf:Float = Std.parseFloat(Std.string(spsc));
				if(!Math.isNaN(spf) && spf > 0) rt.splashScale = spf;
			}

			var sdata2:Dynamic = Reflect.field(splash, 'data');
			if(sdata2 != null)
			{
				if(Reflect.hasField(sdata2, 'enabled'))
					rt.splashEnabled = Reflect.field(sdata2, 'enabled') != false;

				// leftSplashes / downSplashes / ... arrays of {prefix}
				for (dir in ['left', 'down', 'up', 'right'])
				{
					var listRaw:Dynamic = Reflect.field(sdata2, dir + 'Splashes');
					if(listRaw == null) continue;
					var anims:Array<PicoNoteAnim> = [];
					if(Std.isOfType(listRaw, Array))
					{
						for (entry in (cast listRaw:Array<Dynamic>))
						{
							var a = officialAnimFromEntry(entry);
							if(a != null) anims.push(a);
						}
					}
					else
					{
						var a2 = officialAnimFromEntry(listRaw);
						if(a2 != null) anims.push(a2);
					}
					if(anims.length > 0)
					{
						rt.splashAnims.set(dir, anims);
						rt.splashAnims.set(dir + 'Splashes', anims);
						rt.splashAnims.set(dir.toLowerCase() + 'splashes', anims);
					}
				}
			}
		}

		// UI under assets (countdownThree, judgementSick, combo, comboNumber0...)
		// parseUiBlocks already handles known keys when given the assets root
	}

	/** Official UnnamedAnimationData / AnimationData → PicoNoteAnim */
	function officialAnimFromEntry(entry:Dynamic):PicoNoteAnim
	{
		if(entry == null) return null;
		var prefix:String = null;
		if(Reflect.hasField(entry, 'prefix') && Reflect.field(entry, 'prefix') != null)
			prefix = Std.string(Reflect.field(entry, 'prefix'));
		else if(Reflect.hasField(entry, 'name') && Reflect.field(entry, 'name') != null)
			prefix = Std.string(Reflect.field(entry, 'name'));
		if(prefix == null || prefix.trim().length < 1) return null;

		var anim:PicoNoteAnim = {prefix: prefix};
		if(Reflect.hasField(entry, 'name') && Reflect.field(entry, 'name') != null)
			anim.name = Std.string(Reflect.field(entry, 'name'));
		if(Reflect.hasField(entry, 'frameRate'))
		{
			var fr:Float = Std.parseFloat(Std.string(Reflect.field(entry, 'frameRate')));
			if(!Math.isNaN(fr) && fr > 0) anim.fps = Std.int(fr);
		}
		else if(Reflect.hasField(entry, 'fps'))
		{
			var fr2:Float = Std.parseFloat(Std.string(Reflect.field(entry, 'fps')));
			if(!Math.isNaN(fr2) && fr2 > 0) anim.fps = Std.int(fr2);
		}
		if(Reflect.hasField(entry, 'looped'))
			anim.loop = Reflect.field(entry, 'looped') == true;
		else if(Reflect.hasField(entry, 'loop'))
			anim.loop = Reflect.field(entry, 'loop') == true;
		if(Reflect.hasField(entry, 'frameIndices') && Std.isOfType(Reflect.field(entry, 'frameIndices'), Array))
		{
			var idxs:Array<Int> = [];
			for (ix in (cast Reflect.field(entry, 'frameIndices'):Array<Dynamic>))
				idxs.push(Std.int(Std.parseFloat(Std.string(ix))));
			anim.indices = idxs;
		}
		else if(Reflect.hasField(entry, 'indices') && Std.isOfType(Reflect.field(entry, 'indices'), Array))
		{
			var idxs2:Array<Int> = [];
			for (ix2 in (cast Reflect.field(entry, 'indices'):Array<Dynamic>))
				idxs2.push(Std.int(Std.parseFloat(Std.string(ix2))));
			anim.indices = idxs2;
		}
		if(Reflect.hasField(entry, 'flipX'))
			anim.flipX = Reflect.field(entry, 'flipX') == true;
		if(Reflect.hasField(entry, 'flipY'))
			anim.flipY = Reflect.field(entry, 'flipY') == true;
		if(Reflect.hasField(entry, 'offsets') && Std.isOfType(Reflect.field(entry, 'offsets'), Array))
		{
			var offs:Array<Float> = [];
			for (ov in (cast Reflect.field(entry, 'offsets'):Array<Dynamic>))
				offs.push(Std.parseFloat(Std.string(ov)));
			anim.offsets = offs;
		}
		return anim;
	}

	/** shared:notes → notes  |  library:path → path */
	function cleanOfficialAssetPath(path:String):String
	{
		if(path == null) return '';
		var p:String = path.trim().replace('\\\\', '/');
		// library:path separator used by V-Slice
		var colon:Int = p.indexOf(':');
		if(colon > 0 && p.indexOf('://') < 0)
			p = p.substr(colon + 1);
		return cleanAssetPath(p);
	}

	function capitalize(s:String):String
	{
		if(s == null || s.length < 1) return '';
		return s.charAt(0).toUpperCase() + s.substr(1);
	}

	function applyAllowFlags(rt:PicoNoteStyleRuntime, block:Dynamic):Void
	{
		if(block == null) return;
		if(Reflect.hasField(block, 'allowRGB'))
			rt.allowRGB = Reflect.field(block, 'allowRGB') != false;
		if(Reflect.hasField(block, 'allowPixel'))
			rt.allowPixel = Reflect.field(block, 'allowPixel') == true;
	}

	/**
	 * New noteStyle format (data_Assets):
	 *   noteStyle_data { noteStyle_notePath, noteStyle_noteScale, noteStyle_noteAnimations_Data,
	 *                    holdNote_data, noteStrumline_data }
	 *   noteSplash_data { noteSplash_splashPath, noteSplash_splashAnimations, ... }
	 */
	function parseNewDataAssets(rt:PicoNoteStyleRuntime, dataAssets:Dynamic):Void
	{
		if(dataAssets == null) return;

		var styleData:Dynamic = Reflect.field(dataAssets, 'noteStyle_data');
		if(styleData == null) styleData = Reflect.field(dataAssets, 'noteStyle_Data');
		// hold / strum may live under noteStyle_data OR nested inside noteStyle_noteAnimations_Data
		if(styleData != null)
		{
			var animBlock:Dynamic = Reflect.field(styleData, 'noteStyle_noteAnimations_Data');
			if(animBlock != null)
			{
				if(Reflect.field(styleData, 'holdNote_data') == null && Reflect.field(animBlock, 'holdNote_data') != null)
					Reflect.setField(styleData, 'holdNote_data', Reflect.field(animBlock, 'holdNote_data'));
				if(Reflect.field(styleData, 'noteStrumline_data') == null && Reflect.field(animBlock, 'noteStrumline_data') != null)
					Reflect.setField(styleData, 'noteStrumline_data', Reflect.field(animBlock, 'noteStrumline_data'));
			}
		}
		if(styleData != null)
		{
			// Note sprite / scale / offsets / anims
			var notePath:Dynamic = Reflect.field(styleData, 'noteStyle_notePath');
			if(notePath == null) notePath = Reflect.field(styleData, 'note_sprite');
			if(notePath != null && Std.string(notePath).trim().length > 0)
				rt.noteSprite = cleanAssetPath(Std.string(notePath));

			var nsc:Dynamic = Reflect.field(styleData, 'noteStyle_noteScale');
			if(nsc == null) nsc = Reflect.field(styleData, 'note_scale');
			if(nsc != null)
			{
				var nf:Float = Std.parseFloat(Std.string(nsc));
				if(!Math.isNaN(nf) && nf > 0)
				{
					rt.noteScale = nf;
					if(rt.holdScale <= 0) rt.holdScale = nf;
				}
			}

			var off:Dynamic = Reflect.field(styleData, 'noteStyle_noteOffsets');
			if(off != null && Std.isOfType(off, Array))
			{
				var arr:Array<Dynamic> = cast off;
				rt.notePosition = [
					arr.length > 0 ? Std.parseFloat(Std.string(arr[0])) : 0,
					arr.length > 1 ? Std.parseFloat(Std.string(arr[1])) : 0
				];
			}

			var noteAnims:Dynamic = Reflect.field(styleData, 'noteStyle_noteAnimations_Data');
			if(noteAnims == null) noteAnims = Reflect.field(styleData, 'note_animations');
			parseAnimMap(rt.noteAnims, noteAnims);

			// Hold notes
			var hold:Dynamic = Reflect.field(styleData, 'holdNote_data');
			if(hold != null)
			{
				var holdPath:Dynamic = Reflect.field(hold, 'holdNote_holdNotePath');
				if(holdPath == null) holdPath = Reflect.field(hold, 'holdNote_sprite');
				if(holdPath == null) holdPath = Reflect.field(hold, 'hold_sprite');
				if(holdPath != null && Std.string(holdPath).trim().length > 0)
					rt.holdSprite = cleanAssetPath(Std.string(holdPath));

				var holdOff:Dynamic = Reflect.field(hold, 'holdNote_holdNoteOffsets');
				// offsets optional on runtime bag — ignored if no field

				var holdAnims:Dynamic = Reflect.field(hold, 'holdNote_holdNoteAnimations');
				if(holdAnims == null) holdAnims = Reflect.field(hold, 'holdNote_animations');
				parseAnimMap(rt.holdAnims, holdAnims);
			}

			// Strumline
			var strum:Dynamic = Reflect.field(styleData, 'noteStrumline_data');
			if(strum != null)
			{
				var strumPath:Dynamic = Reflect.field(strum, 'noteStrum_strumPath');
				if(strumPath == null) strumPath = Reflect.field(strum, 'strum_sprite');
				if(strumPath != null && Std.string(strumPath).trim().length > 0)
					rt.strumSprite = cleanAssetPath(Std.string(strumPath));

				var ssc:Dynamic = Reflect.field(strum, 'noteStrum_strumScale');
				if(ssc == null) ssc = Reflect.field(strum, 'strum_scale');
				if(ssc != null)
				{
					var sf:Float = Std.parseFloat(Std.string(ssc));
					if(!Math.isNaN(sf) && sf > 0) rt.strumScale = sf;
				}

				var strumAnims:Dynamic = Reflect.field(strum, 'noteStrum_strumAnimations');
				if(strumAnims == null) strumAnims = Reflect.field(strum, 'strum_animations');
				parseAnimMap(rt.strumAnims, strumAnims);
				normalizeNewStrumAnimKeys(rt);
			}
		}

		// Splash block (sibling of noteStyle_data inside data_Assets)
		var splash:Dynamic = Reflect.field(dataAssets, 'noteSplash_data');
		if(splash == null) splash = Reflect.field(dataAssets, 'Splash_data');
		if(splash != null)
			parseNewSplashData(rt, splash);
	}

	/** Map noteUpStatic / noteUpPress / noteUpConfirm → static2 / pressed2 / confirm2 */
	function normalizeNewStrumAnimKeys(rt:PicoNoteStyleRuntime):Void
	{
		if(rt == null || rt.strumAnims == null) return;
		var dirMap:Map<String, Int> = [
			'up' => 2, 'down' => 1, 'left' => 0, 'right' => 3
		];
		var extra:Map<String, PicoNoteAnim> = new Map();
		for (key => anim in rt.strumAnims)
		{
			var k:String = key.toLowerCase();
			// noteUpStatic, noteLeftPress, noteRightConfirmHold
			if(StringTools.startsWith(k, 'note'))
				k = k.substr(4);
			var dir:Int = -1;
			var kind:String = null;
			for (name => id in dirMap)
			{
				if(StringTools.startsWith(k, name))
				{
					dir = id;
					var rest:String = k.substr(name.length);
					if(rest == 'static' || rest == '') kind = 'static';
					else if(rest == 'press' || rest == 'pressed') kind = 'pressed';
					else if(rest.indexOf('confirm') >= 0) kind = 'confirm';
					break;
				}
			}
			if(dir < 0 || kind == null) continue;
			extra.set(kind + dir, anim);
		}
		for (k => v in extra)
			if(!rt.strumAnims.exists(k))
				rt.strumAnims.set(k, v);
		// Also run legacy normalizer
		normalizeStrumAnimKeys(rt);
	}

	function parseNewSplashData(rt:PicoNoteStyleRuntime, block:Dynamic):Void
	{
		if(block == null) return;

		// noteSplash_splashEnabled — enable/disable splashes for this style
		if(Reflect.hasField(block, 'noteSplash_splashEnabled'))
			rt.splashEnabled = Reflect.field(block, 'noteSplash_splashEnabled') != false;
		else if(Reflect.hasField(block, 'splash_enabled'))
			rt.splashEnabled = Reflect.field(block, 'splash_enabled') != false;
		else if(Reflect.hasField(block, 'splashEnabled'))
			rt.splashEnabled = Reflect.field(block, 'splashEnabled') != false;

		var sprite:Dynamic = Reflect.field(block, 'noteSplash_splashPath');
		if(sprite == null) sprite = Reflect.field(block, 'splash_sprite');
		if(sprite != null && Std.string(sprite).trim().length > 0)
			rt.splashSprite = cleanAssetPath(Std.string(sprite));

		var off:Dynamic = Reflect.field(block, 'noteSplash_splashOffsets');
		if(off == null) off = Reflect.field(block, 'splash_offsets');
		if(off != null && Std.isOfType(off, Array))
		{
			var arr:Array<Dynamic> = cast off;
			rt.splashOffsets = [
				arr.length > 0 ? Std.parseFloat(Std.string(arr[0])) : 0,
				arr.length > 1 ? Std.parseFloat(Std.string(arr[1])) : 0
			];
		}

		var ssc:Dynamic = Reflect.field(block, 'noteSplash_splashScale');
		if(ssc == null) ssc = Reflect.field(block, 'splash_scale');
		if(ssc != null)
		{
			var sf:Float = Std.parseFloat(Std.string(ssc));
			if(!Math.isNaN(sf) && sf > 0) rt.splashScale = sf;
		}

		// noteSplash_Opacity: 0-1 or 0-100 (Psych splashAlpha style)
		var opac:Dynamic = Reflect.field(block, 'noteSplash_Opacity');
		if(opac == null) opac = Reflect.field(block, 'noteSplash_opacity');
		if(opac == null) opac = Reflect.field(block, 'splashOpacity');
		if(opac == null) opac = Reflect.field(block, 'splashAlpha');
		if(opac != null)
		{
			var of:Float = Std.parseFloat(Std.string(opac));
			if(!Math.isNaN(of))
			{
				if(of > 1.0) of = of / 100.0; // 80 → 0.8
				rt.splashOpacity = Math.max(0, Math.min(1, of));
			}
		}

		var anims:Dynamic = Reflect.field(block, 'noteSplash_splashAnimations');
		if(anims == null) anims = Reflect.field(block, 'splash_animations');
		if(anims != null)
		{
			for (k in Reflect.fields(anims))
			{
				var list:Array<PicoNoteAnim> = [];
				var val:Dynamic = Reflect.field(anims, k);
				if(Std.isOfType(val, Array))
				{
					for (item in (cast val:Array<Dynamic>))
					{
						var a:PicoNoteAnim = parseAnim(item);
						if(a != null) list.push(a);
					}
				}
				else
				{
					var a2:PicoNoteAnim = parseAnim(val);
					if(a2 != null) list.push(a2);
				}
				if(list.length > 0)
				{
					var key:String = k;
					// noteSplash_Up → up / upSplashes
					var lower:String = k.toLowerCase();
					if(StringTools.startsWith(lower, 'notesplash_'))
						key = lower.substr('notesplash_'.length);
					// fix typo Righ → right
					if(key == 'righ') key = 'right';
					rt.splashAnims.set(key, list);
					rt.splashAnims.set(key + 'Splashes', list);
					rt.splashAnims.set(key.toLowerCase() + 'splashes', list);
				}
			}
		}
	}

	function parseNoteSkinAssets(rt:PicoNoteStyleRuntime, block:Dynamic):Void
	{
		if(block == null) return;

		// --- note sprite / position / animations ---
		var sprite:Dynamic = Reflect.field(block, 'note_sprite');
		if(sprite != null && Std.string(sprite).trim().length > 0)
			rt.noteSprite = cleanAssetPath(Std.string(sprite));

		var pos:Dynamic = Reflect.field(block, 'note_position');
		if(pos != null && Std.isOfType(pos, Array))
		{
			var arr:Array<Dynamic> = cast pos;
			rt.notePosition = [
				arr.length > 0 ? Std.parseFloat(Std.string(arr[0])) : 0,
				arr.length > 1 ? Std.parseFloat(Std.string(arr[1])) : 0
			];
		}

		// note_scale inside noteSkin_assets
		var nsc:Dynamic = Reflect.field(block, 'note_scale');
		if(nsc != null)
		{
			var nf:Float = Std.parseFloat(Std.string(nsc));
			if(!Math.isNaN(nf) && nf > 0)
			{
				rt.noteScale = nf;
				if(rt.holdScale <= 0) rt.holdScale = nf;
			}
		}

		parseAnimMap(rt.noteAnims, Reflect.field(block, 'note_animations'));
		if(!rt.noteAnims.keys().hasNext())
			parseAnimMap(rt.noteAnims, Reflect.field(block, 'animations'));

		// --- holdNote_assets (nested) OR flat hold_sprite / hold_animations ---
		var holdBlock:Dynamic = Reflect.field(block, 'holdNote_assets');
		if(holdBlock == null) holdBlock = Reflect.field(block, 'hold_assets');
		if(holdBlock != null)
		{
			var holdSp:Dynamic = Reflect.field(holdBlock, 'holdNote_sprite');
			if(holdSp == null) holdSp = Reflect.field(holdBlock, 'hold_sprite');
			if(holdSp != null && Std.string(holdSp).trim().length > 0)
				rt.holdSprite = cleanAssetPath(Std.string(holdSp));

			parseAnimMap(rt.holdAnims, Reflect.field(holdBlock, 'holdNote_animations'));
			if(!rt.holdAnims.keys().hasNext())
				parseAnimMap(rt.holdAnims, Reflect.field(holdBlock, 'hold_animations'));
		}
		else
		{
			var holdSp2:Dynamic = Reflect.field(block, 'hold_sprite');
			if(holdSp2 == null) holdSp2 = Reflect.field(block, 'sustain_sprite');
			if(holdSp2 != null && Std.string(holdSp2).trim().length > 0)
				rt.holdSprite = cleanAssetPath(Std.string(holdSp2));

			parseAnimMap(rt.holdAnims, Reflect.field(block, 'hold_animations'));
			if(!rt.holdAnims.keys().hasNext())
				parseAnimMap(rt.holdAnims, Reflect.field(block, 'holdNote_animations'));
		}

		// --- Strumline_assets (nested) OR flat strum_sprite / strum_animations ---
		var strumBlock:Dynamic = Reflect.field(block, 'Strumline_assets');
		if(strumBlock == null) strumBlock = Reflect.field(block, 'strumline_assets');
		if(strumBlock == null) strumBlock = Reflect.field(block, 'strum_assets');
		if(strumBlock != null)
		{
			var strumSp:Dynamic = Reflect.field(strumBlock, 'strum_sprite');
			if(strumSp == null) strumSp = Reflect.field(strumBlock, 'strumline_sprite');
			if(strumSp != null && Std.string(strumSp).trim().length > 0)
				rt.strumSprite = cleanAssetPath(Std.string(strumSp));

			var ssc:Dynamic = Reflect.field(strumBlock, 'strum_scale');
			if(ssc != null)
			{
				var sf:Float = Std.parseFloat(Std.string(ssc));
				if(!Math.isNaN(sf) && sf > 0) rt.strumScale = sf;
			}

			parseAnimMap(rt.strumAnims, Reflect.field(strumBlock, 'strum_animations'));
		}
		else
		{
			var strumSp2:Dynamic = Reflect.field(block, 'strum_sprite');
			if(strumSp2 == null) strumSp2 = Reflect.field(block, 'strumline_sprite');
			if(strumSp2 != null && Std.string(strumSp2).trim().length > 0)
				rt.strumSprite = cleanAssetPath(Std.string(strumSp2));
			parseAnimMap(rt.strumAnims, Reflect.field(block, 'strum_animations'));
		}

		// Map directional strum keys → static0/pressed0/confirm0 used by StrumNote
		normalizeStrumAnimKeys(rt);
	}

	/** leftStatic → static0, leftPress → pressed0, leftConfirm → confirm0, etc. */
	function normalizeStrumAnimKeys(rt:PicoNoteStyleRuntime):Void
	{
		if(rt == null || rt.strumAnims == null) return;
		var dirMap:Map<String, Int> = [
			'left' => 0, 'down' => 1, 'up' => 2, 'right' => 3,
			'purple' => 0, 'blue' => 1, 'green' => 2, 'red' => 3
		];
		var extra:Map<String, PicoNoteAnim> = new Map();
		for (key => anim in rt.strumAnims)
		{
			var k:String = key.toLowerCase();
			var dir:Int = -1;
			var kind:String = null; // static / pressed / confirm
			for (name => id in dirMap)
			{
				if(StringTools.startsWith(k, name))
				{
					dir = id;
					var rest:String = k.substr(name.length);
					if(rest == 'static' || rest == '') kind = 'static';
					else if(rest == 'press' || rest == 'pressed') kind = 'pressed';
					else if(rest == 'confirm' || rest == 'confirmhold') kind = 'confirm';
					break;
				}
			}
			// also static0 style already present
			if(dir < 0) continue;
			if(kind == null) continue;
			extra.set(kind + dir, anim);
		}
		for (k => v in extra)
			if(!rt.strumAnims.exists(k))
				rt.strumAnims.set(k, v);
	}

	function parseAnimMap(target:Map<String, PicoNoteAnim>, anims:Dynamic):Void
	{
		if(anims == null || target == null) return;
		for (k in Reflect.fields(anims))
		{
			var a:PicoNoteAnim = parseAnim(Reflect.field(anims, k));
			if(a != null)
				target.set(k.toLowerCase(), a);
		}
	}

	function parseSplashData(rt:PicoNoteStyleRuntime, block:Dynamic):Void
	{
		if(block == null) return;
		if(Reflect.hasField(block, 'noteSplash_splashEnabled'))
			rt.splashEnabled = Reflect.field(block, 'noteSplash_splashEnabled') != false;
		else if(Reflect.hasField(block, 'splash_enabled'))
			rt.splashEnabled = Reflect.field(block, 'splash_enabled') != false;
		else if(Reflect.hasField(block, 'splashEnabled'))
			rt.splashEnabled = Reflect.field(block, 'splashEnabled') != false;
		var sprite:Dynamic = Reflect.field(block, 'splash_sprite');
		if(sprite != null && Std.string(sprite).trim().length > 0)
			rt.splashSprite = cleanAssetPath(Std.string(sprite));

		var off:Dynamic = Reflect.field(block, 'splash_offsets');
		if(off != null && Std.isOfType(off, Array))
		{
			var arr:Array<Dynamic> = cast off;
			rt.splashOffsets = [
				arr.length > 0 ? Std.parseFloat(Std.string(arr[0])) : 0,
				arr.length > 1 ? Std.parseFloat(Std.string(arr[1])) : 0
			];
		}

		var ssc:Dynamic = Reflect.field(block, 'splash_scale');
		if(ssc != null)
		{
			var sf:Float = Std.parseFloat(Std.string(ssc));
			if(!Math.isNaN(sf) && sf > 0) rt.splashScale = sf;
		}

		var anims:Dynamic = Reflect.field(block, 'splash_animations');
		if(anims != null)
		{
			for (k in Reflect.fields(anims))
			{
				var list:Array<PicoNoteAnim> = [];
				var val:Dynamic = Reflect.field(anims, k);
				if(Std.isOfType(val, Array))
				{
					for (item in (cast val:Array<Dynamic>))
					{
						var a:PicoNoteAnim = parseAnim(item);
						if(a != null) list.push(a);
					}
				}
				else
				{
					var a2:PicoNoteAnim = parseAnim(val);
					if(a2 != null) list.push(a2);
				}
				rt.splashAnims.set(k, list);
			}
		}
	}

	function parseUiBlocks(rt:PicoNoteStyleRuntime, assets:Dynamic):Void
	{
		if(assets == null) return;
		// If someone accidentally used an array for UI_Assets, ignore
		if(Std.isOfType(assets, Array)) return;

		// countdown (countdownThree / countdownTwo / ...)
		for (name in ['countdownThree', 'countdownTwo', 'countdownOne', 'countdownGo'])
		{
			var block:Dynamic = Reflect.field(assets, name);
			if(block == null) continue;
			var ui:NoteSkinUiAsset = {};
			var sp:Dynamic = Reflect.field(block, 'countdown_sprite');
			if(sp != null && Std.string(sp) != 'null')
				ui.assetPath = cleanAssetPath(Std.string(sp));
			var snd:Dynamic = Reflect.field(block, 'countdown_sound');
			if(snd != null) ui.audioPath = Std.string(snd);
			if(Reflect.hasField(block, 'countdownScale'))
				ui.scale = Std.parseFloat(Std.string(Reflect.field(block, 'countdownScale')));
			else if(Reflect.hasField(block, 'scale'))
				ui.scale = Std.parseFloat(Std.string(Reflect.field(block, 'scale')));
			rt.uiAssets.set(name, ui);
		}

		// ratings — new keys judgementMarvelous / judgementSick OR legacy rating_*
		var ratingPairs:Array<Array<String>> = [
			['judgementMarvelous', 'marvelous'],
			['judgementSick', 'sick'],
			['judgementGood', 'good'],
			['judgementBad', 'bad'],
			['judgementShit', 'shit'],
			['judgementPerfect', 'perfect'],
			['rating_marvelous', 'marvelous'],
			['rating_sick', 'sick'],
			['rating_good', 'good'],
			['rating_bad', 'bad'],
			['rating_shit', 'shit'],
			['rating_perfect', 'perfect']
		];
		for (pair in ratingPairs)
		{
			var block:Dynamic = Reflect.field(assets, pair[0]);
			if(block == null) continue;
			var ui:NoteSkinUiAsset = {};
			var sp:Dynamic = Reflect.field(block, 'judgement_sprite');
			if(sp == null) sp = Reflect.field(block, 'rating_sprite');
			if(sp != null) ui.assetPath = cleanAssetPath(Std.string(sp));
			if(Reflect.hasField(block, 'judgementScale'))
				ui.scale = Std.parseFloat(Std.string(Reflect.field(block, 'judgementScale')));
			else if(Reflect.hasField(block, 'rating_scale'))
				ui.scale = Std.parseFloat(Std.string(Reflect.field(block, 'rating_scale')));
			rt.uiAssets.set(pair[0], ui);
			rt.uiAssets.set(pair[1], ui);
			rt.uiAssets.set('rating_' + pair[1], ui);
		}

		// combo word
		var comboBlock:Dynamic = Reflect.field(assets, 'combo');
		if(comboBlock != null)
		{
			var ui:NoteSkinUiAsset = {};
			var sp:Dynamic = Reflect.field(comboBlock, 'combo_sprite');
			if(sp != null) ui.assetPath = cleanAssetPath(Std.string(sp));
			if(Reflect.hasField(comboBlock, 'comboScale'))
				ui.scale = Std.parseFloat(Std.string(Reflect.field(comboBlock, 'comboScale')));
			else if(Reflect.hasField(comboBlock, 'combo_scale'))
				ui.scale = Std.parseFloat(Std.string(Reflect.field(comboBlock, 'combo_scale')));
			if(Reflect.hasField(comboBlock, 'comboHidden'))
				ui.hidden = Reflect.field(comboBlock, 'comboHidden') == true;
			else if(Reflect.hasField(comboBlock, 'combo_hidden'))
				ui.hidden = Reflect.field(comboBlock, 'combo_hidden') == true;
			rt.uiAssets.set('combo', ui);
		}

		// combo numbers — comboNumber0..9 or number0..9
		for (i in 0...10)
		{
			var block:Dynamic = Reflect.field(assets, 'comboNumber' + i);
			if(block == null) block = Reflect.field(assets, 'number' + i);
			if(block == null) continue;
			var ui:NoteSkinUiAsset = {};
			var sp:Dynamic = Reflect.field(block, 'combo_sprite');
			if(sp != null) ui.assetPath = cleanAssetPath(Std.string(sp));
			if(Reflect.hasField(block, 'comboScale'))
				ui.scale = Std.parseFloat(Std.string(Reflect.field(block, 'comboScale')));
			else if(Reflect.hasField(block, 'combo_scale'))
				ui.scale = Std.parseFloat(Std.string(Reflect.field(block, 'combo_scale')));
			if(Reflect.hasField(block, 'comboHidden'))
				ui.hidden = Reflect.field(block, 'comboHidden') == true;
			else if(Reflect.hasField(block, 'combo_hidden'))
				ui.hidden = Reflect.field(block, 'combo_hidden') == true;
			rt.uiAssets.set('number' + i, ui);
			rt.uiAssets.set('comboNumber' + i, ui);
		}
	}

	function parseAnim(v:Dynamic):PicoNoteAnim
	{
		if(v == null) return null;
		if(Std.isOfType(v, String))
			return {prefix: Std.string(v), name: Std.string(v), fps: 24, loop: false};

		var nameField:Dynamic = Reflect.field(v, 'name');
		var prefix:Dynamic = Reflect.field(v, 'prefix');
		var nameStr:String = (nameField != null) ? Std.string(nameField).trim() : '';
		var prefixStr:String = (prefix != null) ? Std.string(prefix).trim() : '';

		// Allow { "name": "greenSplash" } alone (group label) or with prefix
		// Allow { "prefix": "..." } without name
		if(prefixStr.length < 1 && nameStr.length < 1)
			return null;

		var anim:PicoNoteAnim = {};
		if(prefixStr.length > 0)
			anim.prefix = prefixStr;
		if(nameStr.length > 0)
			anim.name = nameStr;
		// If only name was given, use it as prefix too so Sparrow still works
		if((anim.prefix == null || anim.prefix.length < 1) && nameStr.length > 0)
			anim.prefix = nameStr;

		if(Reflect.hasField(v, 'fps'))
			anim.fps = Std.parseInt(Std.string(Reflect.field(v, 'fps')));
		else if(Reflect.hasField(v, 'frameRate'))
			anim.fps = Std.parseInt(Std.string(Reflect.field(v, 'frameRate')));
		if(Reflect.hasField(v, 'loop'))
			anim.loop = Reflect.field(v, 'loop') == true;
		else if(Reflect.hasField(v, 'looped'))
			anim.loop = Reflect.field(v, 'looped') == true;
		if(Reflect.hasField(v, 'indices') && Std.isOfType(Reflect.field(v, 'indices'), Array))
			anim.indices = cast Reflect.field(v, 'indices');
		else if(Reflect.hasField(v, 'frameIndices') && Std.isOfType(Reflect.field(v, 'frameIndices'), Array))
			anim.indices = cast Reflect.field(v, 'frameIndices');
		if(Reflect.hasField(v, 'flipX'))
			anim.flipX = Reflect.field(v, 'flipX') == true;
		if(Reflect.hasField(v, 'flipY'))
			anim.flipY = Reflect.field(v, 'flipY') == true;
		if(Reflect.hasField(v, 'offsets') && Std.isOfType(Reflect.field(v, 'offsets'), Array))
			anim.offsets = cast Reflect.field(v, 'offsets');
		return anim;
	}

	static function isZeroOffset(off:Array<Float>):Bool
	{
		if(off == null || off.length < 1) return true;
		for (v in off)
			if(v != 0 && !Math.isNaN(v)) return false;
		return true;
	}

	function mergeRuntime(parent:PicoNoteStyleRuntime, child:PicoNoteStyleRuntime):PicoNoteStyleRuntime
	{
		if(parent == null) return child;
		if(child == null) return parent;
		if(child.noteSprite == null || child.noteSprite.length < 1 || child.noteSprite == Note.defaultNoteSkin)
			child.noteSprite = parent.noteSprite;
		if(child.holdSprite == null || child.holdSprite.length < 1)
			child.holdSprite = parent.holdSprite;
		if(child.strumSprite == null || child.strumSprite.length < 1)
			child.strumSprite = parent.strumSprite;
		if(child.splashSprite == null || child.splashSprite.length < 1)
			child.splashSprite = parent.splashSprite;
		for (k => v in parent.noteAnims)
			if(!child.noteAnims.exists(k)) child.noteAnims.set(k, v);
		for (k => v in parent.holdAnims)
			if(!child.holdAnims.exists(k)) child.holdAnims.set(k, v);
		for (k => v in parent.strumAnims)
			if(!child.strumAnims.exists(k)) child.strumAnims.set(k, v);
		for (k => v in parent.splashAnims)
			if(!child.splashAnims.exists(k)) child.splashAnims.set(k, v);
		for (k => v in parent.uiAssets)
		{
			if(!child.uiAssets.exists(k))
				child.uiAssets.set(k, v);
			else
			{
				// Fill only the missing fields of a UI asset the child
				// partially defined (e.g. countdown with only audioPath)
				var c:NoteSkinUiAsset = child.uiAssets.get(k);
				if(c != null && v != null)
				{
					if(c.assetPath == null) c.assetPath = v.assetPath;
					if(c.audioPath == null) c.audioPath = v.audioPath;
					if(c.scale == null) c.scale = v.scale;
					if(c.isPixel == null) c.isPixel = v.isPixel;
					if(c.hidden == null) c.hidden = v.hidden;
				}
			}
		}
		// Scalar fields: inherit when the child kept the engine default,
		// so a partial style really behaves like its fallback (FNF rule).
		if((child.author == null || child.author.length < 1) && parent.author != null)
			child.author = parent.author;
		if(child.noteScale == 0.7 && parent.noteScale > 0 && parent.noteScale != 0.7)
			child.noteScale = parent.noteScale;
		if(child.holdScale == 0.7 && parent.holdScale > 0 && parent.holdScale != 0.7)
			child.holdScale = parent.holdScale;
		if(child.strumScale == 0.7 && parent.strumScale > 0 && parent.strumScale != 0.7)
			child.strumScale = parent.strumScale;
		if(child.splashScale == 1.0 && parent.splashScale > 0 && parent.splashScale != 1.0)
			child.splashScale = parent.splashScale;
		if(child.splashOpacity == 1.0 && parent.splashOpacity >= 0 && parent.splashOpacity != 1.0)
			child.splashOpacity = parent.splashOpacity;
		if(child.splashEnabled && !parent.splashEnabled)
			child.splashEnabled = false;
		if(child.allowRGB && !parent.allowRGB)
			child.allowRGB = false;
		if(!child.allowPixel && parent.allowPixel)
			child.allowPixel = true;
		if(isZeroOffset(child.notePosition) && !isZeroOffset(parent.notePosition))
			child.notePosition = parent.notePosition;
		if(isZeroOffset(child.splashOffsets) && !isZeroOffset(parent.splashOffsets))
			child.splashOffsets = parent.splashOffsets;
		if(isZeroOffset(child.strumOffsets) && !isZeroOffset(parent.strumOffsets))
			child.strumOffsets = parent.strumOffsets;
		return child;
	}

	/** Map v2 runtime → Psych NoteSkinConfig for Note.reloadNote compatibility */
	function toPsychConfig(rt:PicoNoteStyleRuntime):NoteSkinConfig
	{
		var cfg:Dynamic = {};
		cfg.noteAssetPath = rt.noteSprite;
		cfg.holdAssetPath = (rt.holdSprite != null && rt.holdSprite.length > 0) ? rt.holdSprite : rt.noteSprite;
		cfg.strumAssetPath = (rt.strumSprite != null && rt.strumSprite.length > 0) ? rt.strumSprite : rt.noteSprite;
		cfg.noteSplashAssetPath = rt.splashSprite;
		cfg.allowRGB = rt.allowRGB;
		cfg.allowPixel = rt.allowPixel;
		cfg.scale = rt.noteScale;
		cfg.noteScale = rt.noteScale;
		cfg.holdScale = rt.holdScale > 0 ? rt.holdScale : rt.noteScale;
		cfg.strumScale = rt.strumScale > 0 ? rt.strumScale : rt.noteScale;
		cfg.pixelNoteScale = rt.noteScale;
		cfg.pixelHoldScale = rt.holdScale > 0 ? rt.holdScale : rt.noteScale;
		cfg.pixelStrumScale = rt.strumScale > 0 ? rt.strumScale : rt.noteScale;
		cfg.animations = new Map<String, NoteSkinAnim>();
		cfg.uiAssets = rt.uiAssets;

		var mapDir:Map<String, String> = [
			'left' => 'purple', 'down' => 'blue', 'up' => 'green', 'right' => 'red',
			'purple' => 'purple', 'blue' => 'blue', 'green' => 'green', 'red' => 'red'
		];

		for (dir => anim in rt.noteAnims)
		{
			var base:String = mapDir.exists(dir) ? mapDir.get(dir) : dir;
			var na:NoteSkinAnim = {prefix: anim.prefix, fps: anim.fps, loop: anim.loop, indices: anim.indices, flipX: anim.flipX, flipY: anim.flipY, offsets: anim.offsets};
			cfg.animations.set(base + 'Scroll', na);
			cfg.animations.set(dir + 'Scroll', na);
			cfg.animations.set(base, na);
		}

		// hold / sustain anims
		for (dir => anim in rt.holdAnims)
		{
			var base:String = mapDir.exists(dir) ? mapDir.get(dir) : dir;
			var na:NoteSkinAnim = {prefix: anim.prefix, fps: anim.fps, loop: anim.loop == null ? true : anim.loop, indices: anim.indices, flipX: anim.flipX, flipY: anim.flipY, offsets: anim.offsets};
			var key:String = dir.toLowerCase();
			if(key.indexOf('end') >= 0 || key.indexOf('holdend') >= 0)
			{
				cfg.animations.set(base + 'holdend', na);
				cfg.animations.set(dir, na);
			}
			else
			{
				cfg.animations.set(base + 'hold', na);
				cfg.animations.set(dir, na);
			}
		}

		// strum static / pressed / confirm
		for (key => anim in rt.strumAnims)
		{
			var na:NoteSkinAnim = {prefix: anim.prefix, fps: anim.fps, loop: anim.loop, indices: anim.indices, flipX: anim.flipX, flipY: anim.flipY, offsets: anim.offsets};
			cfg.animations.set(key, na);
			cfg.animations.set(key.toLowerCase(), na);
		}

		return cast cfg;
	}

	// ---------- Public API used by Note / NoteSplash / Lua ----------

	public function getNoteSkinConfig(style:String, fromCharacter:Bool = false):NoteSkinConfig
	{
		var rt:PicoNoteStyleRuntime = getRuntime(style, fromCharacter);
		return rt != null ? rt.psychConfig : null;
	}

	public function getSongNoteSkinConfig():NoteSkinConfig
		return getNoteSkinConfig(songNoteStyle().length > 0 ? songNoteStyle() : defaultSongNoteStyle(), false);

	public function config(?style:String, ?fromCharacter:Null<Bool> = null):NoteSkinConfig
		// null = auto (pico_assets character style first, then data/notestyles).
		// Forcing false here made character styles load the default config
		// (allowRGB:true) even when their JSON says allowRGB:false.
		return getNoteSkinConfig(normalizeStyle(style), fromCharacter == null ? true : fromCharacter);

	public function psychTexture(?texture:String, ?mustPress:Bool = true):String
	{
		if(texture != null && texture.trim().length > 0)
			return texture.trim();
		var rt:PicoNoteStyleRuntime = getRuntime(songStyle(mustPress), usesCharacterNoteStyle(mustPress));
		if(rt != null && rt.noteSprite != null && rt.noteSprite.length > 0)
			return rt.noteSprite;
		return songStyle(mustPress);
	}

	public function noteSprite(?style:String, ?mustPress:Bool = true):String
	{
		var rt:PicoNoteStyleRuntime = getRuntime(style != null ? style : songStyle(mustPress),
			style == null && usesCharacterNoteStyle(mustPress));
		return rt != null ? rt.noteSprite : Note.defaultNoteSkin;
	}

	public function noteAnim(direction:String, ?style:String, ?mustPress:Bool = true):PicoNoteAnim
	{
		var rt:PicoNoteStyleRuntime = getRuntime(style != null ? style : songStyle(mustPress),
			style == null && usesCharacterNoteStyle(mustPress));
		if(rt == null) return null;
		var key:String = direction.toLowerCase();
		if(rt.noteAnims.exists(key)) return rt.noteAnims.get(key);
		// Psych color alias
		var aliases:Map<String, String> = [
			'purple' => 'left', 'blue' => 'down', 'green' => 'up', 'red' => 'right',
			'0' => 'left', '1' => 'down', '2' => 'up', '3' => 'right'
		];
		if(aliases.exists(key) && rt.noteAnims.exists(aliases.get(key)))
			return rt.noteAnims.get(aliases.get(key));
		return null;
	}

	public function noteSplash(?style:String, ?mustPress:Bool = true):String
	{
		var rt:PicoNoteStyleRuntime = getRuntime(style != null ? style : songStyle(mustPress),
			style == null && usesCharacterNoteStyle(mustPress));
		if(rt != null && rt.splashSprite != null && rt.splashSprite.length > 0)
			return rt.splashSprite;
		// NO noteSplash.json — fallback default atlas name only
		try
		{
			return NoteSplash.defaultNoteSplash + NoteSplash.getSplashSkinPostfix();
		}
		catch(e:Dynamic)
		{
			return 'noteSplashes';
		}
	}

	public function splashOffsets(?style:String, ?mustPress:Bool = true):Array<Float>
	{
		var rt:PicoNoteStyleRuntime = getRuntime(style != null ? style : songStyle(mustPress),
			style == null && usesCharacterNoteStyle(mustPress));
		return (rt != null && rt.splashOffsets != null) ? rt.splashOffsets : [0, 0];
	}

	/** assets.noteStrumline.offsets of the active style ([0, 0] when unset) */
	public function strumOffsets(?style:String, ?mustPress:Bool = true):Array<Float>
	{
		var rt:PicoNoteStyleRuntime = getRuntime(style != null ? style : songStyle(mustPress),
			style == null && usesCharacterNoteStyle(mustPress));
		if(rt != null && rt.strumOffsets != null && rt.strumOffsets.length >= 2)
			return rt.strumOffsets;
		return [0, 0];
	}

	public function splashAnims(directionKey:String, ?style:String, ?mustPress:Bool = true):Array<PicoNoteAnim>
	{
		var rt:PicoNoteStyleRuntime = getRuntime(style != null ? style : songStyle(mustPress),
			style == null && usesCharacterNoteStyle(mustPress));
		if(rt == null) return [];
		if(rt.splashAnims.exists(directionKey))
			return rt.splashAnims.get(directionKey);
		// try upSplashes from "up"
		var alt:String = directionKey;
		if(!StringTools.endsWith(alt.toLowerCase(), 'splashes'))
			alt = directionKey + 'Splashes';
		if(rt.splashAnims.exists(alt))
			return rt.splashAnims.get(alt);
		return [];
	}

	public function songSplashSkinForMustPress(mustPress:Bool):Null<String>
		return noteSplash(null, mustPress);

	public function allowRGB(?style:String, ?mustPress:Bool = true):Bool
	{
		var rt:PicoNoteStyleRuntime = getRuntime(style != null ? style : songStyle(mustPress),
			style == null && usesCharacterNoteStyle(mustPress));
		return rt == null || rt.allowRGB;
	}

	public function allowPixel(?style:String):Bool
	{
		var rt:PicoNoteStyleRuntime = getRuntime(style != null ? style : songStyle(true));
		return rt != null && rt.allowPixel;
	}

	public function noteStyleUsesPixel(?cfg:NoteSkinConfig = null, ?mustPress:Null<Bool> = null):Bool
	{
		if(cfg != null) return cfg.allowPixel == true;
		return allowPixel(mustPress != null ? songStyle(mustPress) : null);
	}



	/** Map "up end" / "up" → keys Note.hx looks up (greenholdend, up holdend, etc.). */
	function normalizeHoldAnimKeys(rt:PicoNoteStyleRuntime):Void
	{
		if (rt == null || rt.holdAnims == null) return;
		var color:Map<String, String> = [
			'left' => 'purple', 'down' => 'blue', 'up' => 'green', 'right' => 'red',
			'purple' => 'purple', 'blue' => 'blue', 'green' => 'green', 'red' => 'red'
		];
		var extra:Map<String, PicoNoteAnim> = new Map();
		for (key => anim in rt.holdAnims)
		{
			if (anim == null) continue;
			var k:String = key.toLowerCase().trim();
			var isEnd:Bool = k.indexOf('end') >= 0;
			var dir:String = null;
			for (d in color.keys())
			{
				if (k == d || k.startsWith(d + ' ') || k.startsWith(d + 'hold') || k.startsWith(d + 'end'))
				{
					dir = d;
					break;
				}
			}
			if (dir == null) continue;
			var col:String = color.get(dir);
			if (isEnd)
			{
				extra.set(dir + ' holdend', anim);
				extra.set(dir + 'holdend', anim);
				extra.set(col + 'holdend', anim);
				extra.set(dir + ' end', anim);
			}
			else
			{
				extra.set(dir + ' hold', anim);
				extra.set(dir + 'hold', anim);
				extra.set(col + 'hold', anim);
				extra.set(dir, anim);
			}
		}
		for (k => v in extra)
			if (!rt.holdAnims.exists(k))
				rt.holdAnims.set(k, v);
	}

	/** Clamp note/strum/hold scales to a sane Psych-like range. */
	static function clampScale(value:Float, fallback:Float = 0.7):Float
	{
		if (value != value || value <= 0)
			return fallback;
		if (value < 0.25) return 0.25;
		if (value > 1.5) return 1.5;
		return value;
	}

	/**
	 * When a noteStyle JSON omits animations, fill Psych NOTE_assets prefixes
	 * so notes/strums never render as the full uncropped atlas (giant arrows).
	 */
	function ensureDefaultPsychAnims(rt:PicoNoteStyleRuntime):Void
	{
		if (rt == null) return;
		if (rt.noteAnims == null) rt.noteAnims = new Map();
		if (rt.holdAnims == null) rt.holdAnims = new Map();
		if (rt.strumAnims == null) rt.strumAnims = new Map();

		// Expand JSON hold keys (up end → greenholdend) before filling Psych gaps
		normalizeHoldAnimKeys(rt);
		normalizeNewStrumAnimKeys(rt);

		function putNote(key:String, prefix:String, ?fps:Int = 24, ?loop:Bool = true)
		{
			if (!rt.noteAnims.exists(key))
				rt.noteAnims.set(key, { prefix: prefix, fps: fps, loop: loop, name: key });
		}
		function putHold(key:String, prefix:String, ?fps:Int = 24, ?loop:Bool = true)
		{
			if (!rt.holdAnims.exists(key))
				rt.holdAnims.set(key, { prefix: prefix, fps: fps, loop: loop, name: key });
		}
		function putStrum(key:String, prefix:String, ?fps:Int = 24, ?loop:Bool = false)
		{
			if (!rt.strumAnims.exists(key))
				rt.strumAnims.set(key, { prefix: prefix, fps: fps, loop: loop, name: key });
		}

		putNote('left', 'arrowLEFT');
		putNote('down', 'arrowDOWN');
		putNote('up', 'arrowUP');
		putNote('right', 'arrowRIGHT');
		putNote('purple', 'arrowLEFT');
		putNote('blue', 'arrowDOWN');
		putNote('green', 'arrowUP');
		putNote('red', 'arrowRIGHT');
		putNote('purplescroll', 'arrowLEFT');
		putNote('bluescroll', 'arrowDOWN');
		putNote('greenscroll', 'arrowUP');
		putNote('redscroll', 'arrowRIGHT');

		putHold('left hold', 'purple hold piece');
		putHold('down hold', 'blue hold piece');
		putHold('up hold', 'green hold piece');
		putHold('right hold', 'red hold piece');
		putHold('left holdend', 'purple hold end');
		putHold('down holdend', 'blue hold end');
		putHold('up holdend', 'green hold end');
		putHold('right holdend', 'red hold end');
		putHold('lefthold', 'purple hold piece');
		putHold('downhold', 'blue hold piece');
		putHold('uphold', 'green hold piece');
		putHold('righthold', 'red hold piece');
		putHold('purplehold', 'purple hold piece');
		putHold('bluehold', 'blue hold piece');
		putHold('greenhold', 'green hold piece');
		putHold('redhold', 'red hold piece');
		putHold('purpleholdend', 'purple hold end');
		putHold('blueholdend', 'blue hold end');
		putHold('greenholdend', 'green hold end');
		putHold('redholdend', 'red hold end');

		putStrum('static0', 'arrowLEFT');
		putStrum('static1', 'arrowDOWN');
		putStrum('static2', 'arrowUP');
		putStrum('static3', 'arrowRIGHT');
		putStrum('pressed0', 'left press');
		putStrum('pressed1', 'down press');
		putStrum('pressed2', 'up press');
		putStrum('pressed3', 'right press');
		putStrum('confirm0', 'left confirm');
		putStrum('confirm1', 'down confirm');
		putStrum('confirm2', 'up confirm');
		putStrum('confirm3', 'right confirm');
		putStrum('leftstatic', 'arrowLEFT');
		putStrum('downstatic', 'arrowDOWN');
		putStrum('upstatic', 'arrowUP');
		putStrum('rightstatic', 'arrowRIGHT');
		putStrum('leftpress', 'left press');
		putStrum('downpress', 'down press');
		putStrum('uppress', 'up press');
		putStrum('rightpress', 'right press');
		putStrum('leftconfirm', 'left confirm');
		putStrum('downconfirm', 'down confirm');
		putStrum('upconfirm', 'up confirm');
		putStrum('rightconfirm', 'right confirm');

		rt.noteScale = clampScale(rt.noteScale, 0.7);
		rt.holdScale = clampScale(rt.holdScale > 0 ? rt.holdScale : rt.noteScale, rt.noteScale);
		rt.strumScale = clampScale(rt.strumScale > 0 ? rt.strumScale : rt.noteScale, rt.noteScale);
		if (rt.splashScale <= 0) rt.splashScale = 1.0;
	}

	public function noteScale(?style:String, fallback:Float = 0.7, ?mustPress:Bool = true):Float
	{
		var rt = getRuntime(style != null ? style : songStyle(mustPress),
			style == null && usesCharacterNoteStyle(mustPress));
		if(rt == null) return clampScale(fallback, 0.7);
		if(rt.noteScale > 0) return clampScale(rt.noteScale, fallback);
		if(rt.strumScale > 0) return clampScale(rt.strumScale, fallback);
		return clampScale(fallback, 0.7);
	}

	public function ui(assetName:String, fallback:String):String
	{
		var rt:PicoNoteStyleRuntime = getRuntime(songStyle(true));
		if(rt != null && rt.uiAssets.exists(assetName))
		{
			var a:NoteSkinUiAsset = rt.uiAssets.get(assetName);
			// Only override when a real path is set (null/empty keeps Psych fallbacks like ready/num0)
			if(a != null && a.assetPath != null)
			{
				var path:String = Std.string(a.assetPath).trim();
				if(path.length > 0 && path.toLowerCase() != 'null')
					return path;
			}
		}
		return fallback;
	}

	public function uiSound(assetName:String, fallback:String):String
	{
		var rt:PicoNoteStyleRuntime = getRuntime(songStyle(true));
		if(rt != null && rt.uiAssets.exists(assetName))
		{
			var a:NoteSkinUiAsset = rt.uiAssets.get(assetName);
			if(a != null && a.audioPath != null && a.audioPath.length > 0)
				return a.audioPath;
		}
		return fallback;
	}

	public function uiScale(assetName:String, fallback:Float):Float
	{
		var rt:PicoNoteStyleRuntime = getRuntime(songStyle(true));
		if(rt != null && rt.uiAssets.exists(assetName))
		{
			var a:NoteSkinUiAsset = rt.uiAssets.get(assetName);
			if(a != null && a.scale != null) return a.scale;
		}
		return fallback;
	}

	public function uiIsPixel(assetName:String, fallback:Bool):Bool
	{
		var rt:PicoNoteStyleRuntime = getRuntime(songStyle(true));
		if(rt != null && rt.uiAssets.exists(assetName))
		{
			var a:NoteSkinUiAsset = rt.uiAssets.get(assetName);
			if(a != null && a.isPixel != null) return a.isPixel;
		}
		return fallback;
	}

	public function uiHidden(assetName:String):Bool
	{
		var rt:PicoNoteStyleRuntime = getRuntime(songStyle(true));
		if(rt != null && rt.uiAssets.exists(assetName))
		{
			var a:NoteSkinUiAsset = rt.uiAssets.get(assetName);
			return a != null && a.hidden == true;
		}
		return false;
	}

	public function getLuaPath(?style:String, ?mustPress:Bool = true):String
	{
		var name:String = style != null ? normalizeStyle(style) : songStyle(mustPress);
		return findLuaPath(name, style == null && usesCharacterNoteStyle(mustPress));
	}

	public function hasLua(?style:String, ?mustPress:Bool = true):Bool
		return getLuaPath(style, mustPress) != null;

	// ---------- Note / Strum / Hold assets ----------

	public function note(?style:String, ?pixel:Bool = false):String
	{
		var rt = getRuntime(normalizeStyle(style));
		if(rt != null && rt.noteSprite != null && rt.noteSprite.length > 0)
			return rt.noteSprite;
		return asset(style, pixel ? 'notePixel' : 'note');
	}

	public function holdNote(?style:String, ?pixel:Bool = false):String
	{
		var rt = getRuntime(normalizeStyle(style));
		if(rt != null && rt.holdSprite != null && rt.holdSprite.length > 0)
			return rt.holdSprite;
		if(rt != null && rt.noteSprite != null && rt.noteSprite.length > 0)
			return rt.noteSprite;
		return asset(style, pixel ? 'holdNotePixel' : 'holdNote');
	}

	public function noteStrumline(?style:String, ?pixel:Bool = false):String
	{
		var rt = getRuntime(normalizeStyle(style));
		if(rt != null && rt.strumSprite != null && rt.strumSprite.length > 0)
			return rt.strumSprite;
		if(rt != null && rt.noteSprite != null && rt.noteSprite.length > 0)
			return rt.noteSprite;
		return asset(style, pixel ? 'noteStrumlinePixel' : 'noteStrumline');
	}

	public function strumAnim(key:String, ?style:String, ?mustPress:Bool = true):PicoNoteAnim
	{
		var rt = getRuntime(style != null ? style : songStyle(mustPress),
			style == null && usesCharacterNoteStyle(mustPress));
		if(rt == null || key == null) return null;
		var k:String = key.toLowerCase();
		if(rt.strumAnims.exists(k)) return rt.strumAnims.get(k);
		return null;
	}

	public function holdAnim(key:String, ?style:String, ?mustPress:Bool = true):PicoNoteAnim
	{
		var rt = getRuntime(style != null ? style : songStyle(mustPress),
			style == null && usesCharacterNoteStyle(mustPress));
		if(rt == null || key == null) return null;
		var k:String = key.toLowerCase();
		if(rt.holdAnims.exists(k)) return rt.holdAnims.get(k);
		return null;
	}

	public function holdScale(?style:String, fallback:Float = 0.7, ?mustPress:Bool = true):Float
	{
		var rt = getRuntime(style != null ? style : songStyle(mustPress),
			style == null && usesCharacterNoteStyle(mustPress));
		if(rt != null && rt.holdScale > 0) return clampScale(rt.holdScale, fallback);
		return noteScale(style, fallback, mustPress);
	}

	public function strumScale(?style:String, fallback:Float = 0.7, ?mustPress:Bool = true):Float
	{
		var rt = getRuntime(style != null ? style : songStyle(mustPress),
			style == null && usesCharacterNoteStyle(mustPress));
		if(rt != null && rt.strumScale > 0) return clampScale(rt.strumScale, fallback);
		return clampScale(fallback, 0.7);
	}

	public function splashScale(?style:String, fallback:Float = 1.0):Float
	{
		var rt = getRuntime(style != null ? style : songStyle(true));
		return (rt != null && rt.splashScale > 0) ? rt.splashScale : fallback;
	}

	/** noteSplash_splashEnabled from noteStyle (default true) */
	public function splashEnabled(?style:String, ?mustPress:Bool = true):Bool
	{
		var rt = getRuntime(style != null ? style : songStyle(mustPress),
			style == null && usesCharacterNoteStyle(mustPress));
		if(rt == null) return true;
		return rt.splashEnabled != false;
	}

	/**
	 * Effective splash alpha (0-1).
	 * Combines noteStyle noteSplash_Opacity with Preferences.splashAlpha (Psych 0%–100%).
	 */
	public function splashOpacity(?style:String, ?mustPress:Bool = true):Float
	{
		var pref:Float = 1.0;
		try
		{
			var a:Dynamic = Reflect.field(Preferences.data, 'splashAlpha');
			if(a != null)
			{
				pref = Std.parseFloat(Std.string(a));
				if(Math.isNaN(pref)) pref = 1.0;
				if(pref > 1.0) pref = pref / 100.0;
				pref = Math.max(0, Math.min(1, pref));
			}
		}
		catch(e:Dynamic) {}

		var rt = getRuntime(style != null ? style : songStyle(mustPress),
			style == null && usesCharacterNoteStyle(mustPress));
		var styleOp:Float = (rt != null && rt.splashOpacity > 0) ? rt.splashOpacity : 1.0;
		return pref * styleOp;
	}

	/** Force reload a style from disk (editors / hot reload). */
	public function reloadStyle(style:String, fromCharacter:Bool = false):PicoNoteStyleRuntime
	{
		var key:String = normalizeStyle(style);
		var cacheKey:String = key + (fromCharacter ? '#char' : '#song');
		runtimeCache.remove(cacheKey);
		return getRuntime(key, fromCharacter);
	}

	/** Debug helper: summarize loaded style. */
	public function describeStyle(?style:String, ?mustPress:Bool = true):String
	{
		var rt = getRuntime(style != null ? style : songStyle(mustPress),
			style == null && usesCharacterNoteStyle(mustPress));
		if(rt == null) return 'null';
		var animN:Int = 0;
		for (k in rt.noteAnims.keys()) animN++;
		var splashN:Int = 0;
		for (k in rt.splashAnims.keys()) splashN++;
		return '[style=${rt.name} sprite=${rt.noteSprite} hold=${rt.holdSprite} strum=${rt.strumSprite} '
			+ 'splash=${rt.splashSprite} anims=$animN splashDirs=$splashN rgb=${rt.allowRGB} pixel=${rt.allowPixel} '
			+ 'scale=${rt.noteScale} lua=${rt.luaPath} json=${rt.jsonPath}]';
	}

	public function asset(?style:String, assetType:String):String
	{
		var resolvedStyle:String = normalizeStyle(style);
		var cfg:NoteSkinConfig = getNoteSkinConfig(resolvedStyle, false);
		try
		{
			var r:String = Note.resolveNoteSkinAsset(resolvedStyle, cfg, assetType);
			if(r != null && r.length > 0) return r;
		}
		catch(e:Dynamic) {}
		if(assetType != null && assetType.indexOf('Pixel') >= 0)
			return 'noteSkins/pixel/NOTE_assets';
		return Note.defaultNoteSkin;
	}

	public function holdNoteCover(?style:String, noteData:Int = 0):String
	{
		try
		{
			return Note.resolveHoldNoteCoverAsset(config(style), noteData);
		}
		catch(e:Dynamic)
		{
			return null;
		}
	}

	public function holdNoteCoverEnabled(?style:String):Bool
	{
		try
		{
			return Note.holdNoteCoverEnabled(config(style));
		}
		catch(e:Dynamic)
		{
			return false;
		}
	}

	public function holdNoteCoverScale(?style:String):Float
	{
		try
		{
			return Note.holdNoteCoverScale(config(style));
		}
		catch(e:Dynamic)
		{
			return 1;
		}
	}

	public function holdNoteCoverIsPixel(?style:String):Bool
	{
		try
		{
			return Note.holdNoteCoverIsPixel(config(style));
		}
		catch(e:Dynamic)
		{
			return false;
		}
	}

	public function holdNoteCoverColumns(?style:String):Int
	{
		try
		{
			return Note.holdNoteCoverColumns(config(style));
		}
		catch(e:Dynamic)
		{
			return 4;
		}
	}

	public function holdNoteCoverRows(?style:String):Int
	{
		try
		{
			return Note.holdNoteCoverRows(config(style));
		}
		catch(e:Dynamic)
		{
			return 2;
		}
	}

	public function holdNoteCoverOffset(?style:String):Array<Float>
	{
		try
		{
			return Note.holdNoteCoverOffset(config(style));
		}
		catch(e:Dynamic)
		{
			return [0, 0];
		}
	}

	public function holdNoteCoverCenterOnStrum(?style:String):Bool
	{
		try
		{
			return Note.holdNoteCoverCenterOnStrum(config(style));
		}
		catch(e:Dynamic)
		{
			return true;
		}
	}

	// ---------- path helpers ----------

	function findJsonPaths(style:String, fromCharacter:Bool):Array<String>
	{
		var list:Array<String> = [];
		if(fromCharacter)
		{
			// Character noteStyle → pico_assets (new layout)
			//   data/noteSkins/<style>.json
			//   data/noteSplashes/<style>.json
			try
			{
				list.push(Paths.getPicoFunkinFolder('data/noteSkins/' + style + '.json'));
				list.push(Paths.getPicoFunkinFolder('data/noteSplashes/' + style + '.json'));
				list.push(Paths.getPicoFunkinFolder('data/noteSkins/note.json'));
				list.push(Paths.getPicoFunkinFolder('data/noteSplashes/splashes.json'));
			}
			catch(e:Dynamic) {}
			list.push('assets/pico_assets/data/noteSkins/' + style + '.json');
			list.push('pico_assets/data/noteSkins/' + style + '.json');
			list.push('assets/pico_assets/data/noteSplashes/' + style + '.json');
			list.push('pico_assets/data/noteSplashes/' + style + '.json');
			list.push('assets/pico_assets/data/noteSkins/note.json');
			list.push('pico_assets/data/noteSkins/note.json');
			list.push('assets/pico_assets/data/noteSplashes/splashes.json');
			list.push('pico_assets/data/noteSplashes/splashes.json');
			// Legacy fallbacks (old custom-notes / custom-splashes)
			try
			{
				list.push(Paths.getPicoFunkinFolder('game/custom-notes/data/' + style + '.json'));
				list.push(Paths.getPicoFunkinFolder('game/custom-splashes/data/' + style + '.json'));
			}
			catch(e:Dynamic) {}
		}
		// Song / chart noteStyle → shared data/notestyles
		list.push('data/notestyles/' + style + '.json');
		list.push('data/notestyles/' + style + '/notestyle.json');
		list.push('data/notestyles/' + style + '/notes.json');
		list.push('shared/data/notestyles/' + style + '.json');
		return list;
	}

	/**
	 * notestyle.lua load order:
	 *   1) scripts/states/notestyle/<style>.lua   ← Nome_da_nota (principal)
	 *   2) mods/.../scripts/states/notestyle/<style>.lua
	 *   3) data/notestyles/<style>.lua            (legacy)
	 *   4) character custom-notes .lua
	 */
	function findLuaPath(style:String, fromCharacter:Bool):String
	{
		if(style == null || style.length < 1)
			return null;

		var styleKey:String = noteStyleKey(style);
		var ordered:Array<String> = [];

		// 1) Principal: scripts/states/notestyle/Nome_da_nota.lua
		ordered.push('scripts/states/notestyle/' + styleKey + '.lua');

		#if MODS_ALLOWED
		try
		{
			var mod:String = Mods.currentModDirectory;
			if(mod != null && mod.length > 0)
				ordered.push(Paths.mods(mod + '/scripts/states/notestyle/' + styleKey + '.lua'));
			for (m in Mods.parseList().enabled)
				ordered.push(Paths.mods(m + '/scripts/states/notestyle/' + styleKey + '.lua'));
		}
		catch(e:Dynamic) {}
		#end

		// 2) Legacy next to JSON
		ordered.push('data/notestyles/' + styleKey + '.lua');
		ordered.push('data/notestyles/' + styleKey + '/notestyle.lua');
		ordered.push('data/notestyles/' + styleKey + '/script.lua');

		// 3) Character pico noteSkins / noteSplashes
		if(fromCharacter)
		{
			try
			{
				ordered.push(Paths.getPicoFunkinFolder('data/noteSkins/' + styleKey + '.lua'));
				ordered.push(Paths.getPicoFunkinFolder('data/noteSplashes/' + styleKey + '.lua'));
				ordered.push(Paths.getPicoFunkinFolder('game/custom-notes/data/' + styleKey + '.lua'));
				ordered.push(Paths.getPicoFunkinFolder('game/custom-splashes/data/' + styleKey + '.lua'));
			}
			catch(e:Dynamic) {}
			ordered.push('assets/pico_assets/data/noteSkins/' + styleKey + '.lua');
			ordered.push('pico_assets/data/noteSkins/' + styleKey + '.lua');
			ordered.push('assets/pico_assets/data/noteSplashes/' + styleKey + '.lua');
			ordered.push('pico_assets/data/noteSplashes/' + styleKey + '.lua');
		}

		for (p in ordered)
		{
			if(p == null || p.length < 1) continue;
			if(textExists(p)) return p;
		}
		#if sys
		for (p in ordered)
		{
			if(p == null) continue;
			try
			{
				if(sys.FileSystem.exists(p))
					return p;
			}
			catch(e:Dynamic) {}
			try
			{
				var full:String = Paths.getPath(p, TEXT);
				if(full != null && sys.FileSystem.exists(full)) return full;
			}
			catch(e:Dynamic) {}
		}
		#end
		return null;
	}

	function folderStyleExists(style:String):Bool
		return textExists('data/notestyles/' + style + '/notestyle.json');

	function cleanAssetPath(path:String):String
	{
		if(path == null) return '';
		var p:String = path.trim().replace('\\', '/');
		if(p.startsWith('images/')) p = p.substr(7);
		if(p.startsWith('assets/images/')) p = p.substr(14);
		for (ext in ['.png', '.xml'])
			if(p.toLowerCase().endsWith(ext))
				p = p.substr(0, p.length - ext.length);
		return p;
	}

	function textExists(key:String):Bool
	{
		try
		{
			if(Paths.fileExists(key, TEXT))
				return true;
		}
		catch(e:Dynamic) {}
		#if sys
		try
		{
			if(sys.FileSystem.exists(key))
				return true;
		}
		catch(e:Dynamic) {}
		#end
		return false;
	}

	function readText(path:String):String
	{
		if(path == null) return null;
		#if sys
		try
		{
			if(sys.FileSystem.exists(path))
				return sys.io.File.getContent(path);
		}
		catch(e:Dynamic) {}
		#end
		try
		{
			if(Paths.fileExists(path, TEXT))
				return Paths.getTextFromFile(path);
		}
		catch(e:Dynamic) {}
		#if sys
		try
		{
			var full:String = Paths.getPath(path, TEXT);
			if(full != null && sys.FileSystem.exists(full))
				return sys.io.File.getContent(full);
		}
		catch(e:Dynamic) {}
		#end
		return null;
	}
}