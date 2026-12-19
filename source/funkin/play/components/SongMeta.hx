package funkin.play.components;

import haxe.Json;
import funkin.play.data.Difficulty;

/**
 * Song metadata (metadata.json only, mandatory; MetaDefault fallback).
 * Highscores stay Psych (Highscore) — meta never saves scores.
 *
 * Preferred location (new layout):
 *   assets/songs/<songFileName>/metadata.json
 *
 * Extra freeplay:
 *   assets/data/extra-songs/<song>/metadata.json
 *
 * Legacy still accepted:
 *   data/songs/<song>/metadata.json
 *   data/<song>/metadata.json
 *
 * Nested JSON example (Pico meta v2):
 * {
 *   "characters_data": { "player": "bf", "girlfriend": "gf", "opponent": "bf-opponent" },
 *   "songPath": { "songFile": "test", "displayName": "Test Song" },
 *   "playData": {
 *     "storymode_difficulty": ["easy", "normal", "hard"],
 *     "freeplay_difficulty": ["normal"],
 *     "songSection": ["freeplayExtra"],
 *     "stage": "mainStage",
 *     "noteStyle": "funkin",
 *     "freeplayIcon": "bf",
 *     "freeplayColor": [49, 176, 209],
 *     "playerVocals": "bf",
 *     "opponentVocals": "bf-opponent",
 *     "PauseSongMenu": "pauseSongMenu/default/breakfast",
 *     "useModCharts": false,
 *     "songVariations": ["pico"]
 *   },
 * }
 * freeplayColor: "#AF66CE" or [175, 102, 206].
 * songSection: "freeplay" | "freeplayExtra" (array or string) — where the song appears.
 * BPM (songBPM) and scrollSpeed live on chart.json, not meta.
 * Meta per variation: metadata-erect.json / metadata-pico.json overlays base metadata.json.
 * Flat legacy keys still load.
 */

class SongMeta
{
	public static inline var FORMAT_JSON:String = 'json';

	/**
	 * Folder id under assets/songs/<songFileName>/
	 *   audio/*.ogg | chart/*.json | metadata.json | events.json | events-global.json
	 * Legacy JSON key "songName" is still accepted when reading.
	 */
	public var songFileName:String = null;
	/** @deprecated use songFileName */
	public var songName(get, set):String;
	function get_songName():String return songFileName;
	function set_songName(v:String):String return songFileName = v;

	public var displayName:String = null;
	public var artist:String = null;
	public var charter:String = null;
	public var album:String = null;
	public var stage:String = null;
	public var noteStyle:String = null;
	public var player:String = null;
	public var opponent:String = null;
	public var girlfriend:String = null;
	public var difficulties:Array<String> = null;
	/** Story Mode only (storymode_difficulty) */
	public var storyDifficulties:Array<String> = null;
	/** Freeplay only (freeplay_difficulty) */
	public var freeplayDifficulties:Array<String> = null;
	public var songFreeplayExtraDificuldades:Array<String> = null;
	/**
	 * Where this song is listed: freeplay | freeplayExtra
	 * (like weekSection, but song-only — no storymode here)
	 */
	public var songSection:Array<String> = null;
	public var variations:Array<String> = null;
	/** Active variation id (e.g. "pico") */
	public var songVariation:String = null;
	/** Pause menu music path (JSON key: PauseSongMenu) */
	public var pauseSongMenu:String = null;
	/** @deprecated use pauseSongMenu — still accepted when reading old meta */
	public var pauseSong(get, set):String;
	function get_pauseSong():String return pauseSongMenu;
	function set_pauseSong(v:String):String return pauseSongMenu = v;
	public var useModcharts:Null<Bool> = null;
	public var useMiddlescroll:Null<Bool> = null;
	public var enableCutscene:Null<Bool> = null;
	public var enableDialogues:Null<Bool> = null;
	public var introDialogue:String = null;
	public var endDialogue:String = null;
	public var introCutscene:String = null;
	public var endCutscene:String = null;
	public var freeplayIcon:String = null;
	/**
	 * Freeplay tint as "#RRGGBB" after load.
	 * JSON accepts "#AF66CE" or [175, 102, 206].
	 */
	public var freeplayColor:String = null;
	/** FNF metadata: player vocal character id (e.g. "bf") */
	public var playerVocals:String = null;
	/** FNF metadata: opponent vocal character id (e.g. "dad") */
	public var opponentVocals:String = null;
	/** e.g. "-pico" → Inst-pico.ogg */
	public var instSuffix:String = null;
	/** e.g. "-erect" when single Voices track */
	public var vocalsSuffix:String = null;
	/** e.g. "-bf" → Voices-bf.ogg */
	public var vocalPlayerSuffix:String = null;
	/** e.g. "-pico" → Voices-pico.ogg */
	public var vocalOpponentSuffix:String = null;

	public var loadedFormat:String = null;
	public var loadedPath:String = null;

	public function new() {}

	/**
	 * Load meta for song folder id (e.g. "bopeebo").
	 * @param variation     optional: loads metadata-<variation>.json first (e.g. metadata-pico.json)
	 * @param extraFreeplay also search assets/data/extra-songs/<song>/
	 *
	 * Priority:
	 *   1) metadata-<variation>.json  (if variation set)
	 *   2) metadata.json
	 * Variation fields overlay base meta when both exist.
	 */
	// Session cache: Freeplay/Story/PlayState load the same metadata many
	// times (once per song in the list, again on select, again in gameplay).
	// Key includes folder + variation + extra flag + active mod, so switching
	// mods never serves another mod's metadata. Callers get a clone, so
	// editing a returned meta (Chart Editor) never pollutes the cache.
	static var loadCache:Map<String, SongMeta> = new Map();

	public static function clearLoadCache():Void
	{
		loadCache.clear();
	}

	static function loadCacheKey(folder:String, extraFreeplay:Bool, variationKey:String):String
	{
		var modKey:String = '';
		#if MODS_ALLOWED
		try modKey = Mods.currentModDirectory + '|' + Mods.getGlobalMods().join(',') catch(e:Dynamic) {}
		#end
		return folder + '|' + (extraFreeplay ? 'extra' : 'normal') + '|'
			+ (variationKey != null ? variationKey : '') + '|' + modKey;
	}

	public function clone():SongMeta
	{
		var c:SongMeta = new SongMeta();
		c.songFileName = songFileName;
		c.displayName = displayName;
		c.artist = artist;
		c.charter = charter;
		c.album = album;
		c.stage = stage;
		c.noteStyle = noteStyle;
		c.player = player;
		c.opponent = opponent;
		c.girlfriend = girlfriend;
		c.difficulties = difficulties != null ? difficulties.copy() : null;
		c.storyDifficulties = storyDifficulties != null ? storyDifficulties.copy() : null;
		c.freeplayDifficulties = freeplayDifficulties != null ? freeplayDifficulties.copy() : null;
		c.songFreeplayExtraDificuldades = songFreeplayExtraDificuldades != null ? songFreeplayExtraDificuldades.copy() : null;
		c.songSection = songSection != null ? songSection.copy() : null;
		c.variations = variations != null ? variations.copy() : null;
		c.songVariation = songVariation;
		c.pauseSongMenu = pauseSongMenu;
		c.useModcharts = useModcharts;
		c.useMiddlescroll = useMiddlescroll;
		c.enableCutscene = enableCutscene;
		c.enableDialogues = enableDialogues;
		c.introDialogue = introDialogue;
		c.endDialogue = endDialogue;
		c.introCutscene = introCutscene;
		c.endCutscene = endCutscene;
		c.freeplayIcon = freeplayIcon;
		c.freeplayColor = freeplayColor;
		c.playerVocals = playerVocals;
		c.opponentVocals = opponentVocals;
		c.instSuffix = instSuffix;
		c.vocalsSuffix = vocalsSuffix;
		c.vocalPlayerSuffix = vocalPlayerSuffix;
		c.vocalOpponentSuffix = vocalOpponentSuffix;
		c.loadedFormat = loadedFormat;
		c.loadedPath = loadedPath;
		return c;
	}

	public static function load(songFolder:String, ?formatOverride:String = null, ?extraFreeplay:Bool = false, ?variation:String = null):SongMeta
	{
		// metadata.json is mandatory (FNF / Codename style): JSON only, no .txt.
		// Missing or invalid meta falls back to MetaDefault.
		if(songFolder == null || songFolder.trim().length < 1)
			return MetaDefault(songFolder);
		var folder:String = Paths.formatToSongPath(songFolder);
		if(folder == null || folder.length < 1)
			return MetaDefault(songFolder);

		var variationKey:String = normalizeVariationKey(variation);
		var cacheKey:String = loadCacheKey(folder, extraFreeplay, variationKey);
		var cached:SongMeta = loadCache.get(cacheKey);
		if(cached != null)
			return cached.clone();
		var baseMeta:SongMeta = loadJson(folder, extraFreeplay, null);
		var variationMeta:SongMeta = variationKey != null ? loadJson(folder, extraFreeplay, variationKey) : null;

		if(baseMeta == null)
		{
			trace('[SongMeta] metadata.json missing/invalid for ' + folder + ', using MetaDefault');
			baseMeta = MetaDefault(folder);
		}
		else
			fillMissing(baseMeta, MetaDefault(folder));

		if(variationMeta != null)
		{
			overlayMeta(baseMeta, variationMeta);
			baseMeta.loadedPath = variationMeta.loadedPath;
			baseMeta.loadedFormat = variationMeta.loadedFormat;
		}
		loadCache.set(cacheKey, baseMeta);
		return baseMeta.clone();
	}

	/**
	 * Default metadata used when metadata.json does not exist or is invalid,
	 * and to fill any field missing from an existing metadata.json.
	 * Format follows the Pico metadata layout (characters_data / songPath / playData).
	 */
	public static function MetaDefault(?songFolder:String = null):SongMeta
	{
		var folder:String = (songFolder != null && songFolder.trim().length > 0)
			? Paths.formatToSongPath(songFolder) : 'unknown';
		var meta:SongMeta = new SongMeta();
		meta.player = 'bf';
		meta.girlfriend = 'gf';
		meta.opponent = 'dad';
		meta.songFileName = folder;
		meta.displayName = folder;
		meta.storyDifficulties = ['easy', 'normal', 'hard'];
		meta.freeplayDifficulties = ['normal'];
		meta.difficulties = meta.freeplayDifficulties.copy();
		meta.songSection = ['freeplayExtra'];
		meta.stage = 'mainStage';
		meta.noteStyle = 'funkin';
		meta.freeplayIcon = 'bf';
		meta.freeplayColor = '#31B0D1'; // [49, 176, 209]
		meta.playerVocals = 'bf';
		meta.opponentVocals = 'bf-opponent';
		meta.vocalPlayerSuffix = normalizeVocalToken(meta.playerVocals);
		meta.vocalOpponentSuffix = normalizeVocalToken(meta.opponentVocals);
		meta.pauseSongMenu = 'pauseSongMenu/default/breakfast';
		meta.useModcharts = false;
		meta.useMiddlescroll = false;
		meta.enableCutscene = false;
		meta.enableDialogues = false;
		meta.loadedFormat = FORMAT_JSON;
		meta.loadedPath = 'MetaDefault';
		return meta;
	}

	/** Fill null fields of meta with values from defaults. */
	static function fillMissing(meta:SongMeta, defaults:SongMeta):Void
	{
		var filled:SongMeta = defaults;
		overlayMeta(filled, meta);
		// copy back, keeping loaded path/format of the real file
		var path:String = meta.loadedPath;
		var format:String = meta.loadedFormat;
		var realColor:String = meta.freeplayColor;
		overlayMeta(meta, filled);
		meta.loadedPath = path;
		meta.loadedFormat = format;
		// No freeplayColor in the real file stays null, so Freeplay keeps the
		// week color instead of always showing the MetaDefault BF blue.
		meta.freeplayColor = realColor;
	}

	/** "Pico" / "pico" / "meta-pico" → "pico" */
	public static function normalizeVariationKey(?variation:String):String
	{
		if(variation == null) return null;
		var v:String = Paths.formatToSongPath(variation.trim());
		if(v.length < 1) return null;
		if(v == 'default' || v == 'none') return null;
		if(StringTools.startsWith(v, 'metadata-'))
			v = v.substr(9);
		else if(StringTools.startsWith(v, 'meta-'))
			v = v.substr(5);
		return v.length > 0 ? v : null;
	}

	/** Copy non-null fields from overlay onto base (variation wins). */
	static function overlayMeta(base:SongMeta, overlay:SongMeta):Void
	{
		if(base == null || overlay == null) return;
		if(overlay.songFileName != null) base.songFileName = overlay.songFileName;
		if(overlay.displayName != null) base.displayName = overlay.displayName;
		if(overlay.artist != null) base.artist = overlay.artist;
		if(overlay.charter != null) base.charter = overlay.charter;
		if(overlay.album != null) base.album = overlay.album;
		if(overlay.stage != null) base.stage = overlay.stage;
		if(overlay.noteStyle != null) base.noteStyle = overlay.noteStyle;
		if(overlay.player != null) base.player = overlay.player;
		if(overlay.opponent != null) base.opponent = overlay.opponent;
		if(overlay.girlfriend != null) base.girlfriend = overlay.girlfriend;
		if(overlay.difficulties != null) base.difficulties = overlay.difficulties;
		if(overlay.storyDifficulties != null) base.storyDifficulties = overlay.storyDifficulties;
		if(overlay.freeplayDifficulties != null) base.freeplayDifficulties = overlay.freeplayDifficulties;
		if(overlay.songFreeplayExtraDificuldades != null) base.songFreeplayExtraDificuldades = overlay.songFreeplayExtraDificuldades;
		if(overlay.songSection != null) base.songSection = overlay.songSection;
		// keep base songVariations list unless overlay explicitly sets it
		if(overlay.variations != null) base.variations = overlay.variations;
		if(overlay.songVariation != null) base.songVariation = overlay.songVariation;
		if(overlay.pauseSongMenu != null) base.pauseSongMenu = overlay.pauseSongMenu;
		if(overlay.useModcharts != null) base.useModcharts = overlay.useModcharts;
		if(overlay.useMiddlescroll != null) base.useMiddlescroll = overlay.useMiddlescroll;
		if(overlay.enableCutscene != null) base.enableCutscene = overlay.enableCutscene;
		if(overlay.enableDialogues != null) base.enableDialogues = overlay.enableDialogues;
		if(overlay.introDialogue != null) base.introDialogue = overlay.introDialogue;
		if(overlay.endDialogue != null) base.endDialogue = overlay.endDialogue;
		if(overlay.introCutscene != null) base.introCutscene = overlay.introCutscene;
		if(overlay.endCutscene != null) base.endCutscene = overlay.endCutscene;
		if(overlay.freeplayIcon != null) base.freeplayIcon = overlay.freeplayIcon;
		if(overlay.freeplayColor != null) base.freeplayColor = overlay.freeplayColor;
		if(overlay.playerVocals != null) base.playerVocals = overlay.playerVocals;
		if(overlay.opponentVocals != null) base.opponentVocals = overlay.opponentVocals;
		if(overlay.vocalPlayerSuffix != null) base.vocalPlayerSuffix = overlay.vocalPlayerSuffix;
		if(overlay.vocalOpponentSuffix != null) base.vocalOpponentSuffix = overlay.vocalOpponentSuffix;
		if(overlay.instSuffix != null) base.instSuffix = overlay.instSuffix;
		if(overlay.vocalsSuffix != null) base.vocalsSuffix = overlay.vocalsSuffix;
		if(overlay.vocalPlayerSuffix != null) base.vocalPlayerSuffix = overlay.vocalPlayerSuffix;
		if(overlay.vocalOpponentSuffix != null) base.vocalOpponentSuffix = overlay.vocalOpponentSuffix;
	}

	static function loadJson(folder:String, extraFreeplay:Bool, ?variationKey:String):SongMeta
	{
		for (path in jsonPaths(folder, extraFreeplay, variationKey))
		{
			var raw:String = readText(path);
			if(raw == null || raw.trim().length < 1) continue;
			try
			{
				var meta:SongMeta = fromDynamic(Json.parse(raw));
				if(meta != null)
				{
					meta.loadedFormat = FORMAT_JSON;
					meta.loadedPath = path;
					return meta;
				}
			}
			catch(e:Dynamic)
			{
				trace('[SongMeta] Failed to parse $path: $e');
			}
		}
		return null;
	}

	/**
	 * Search order (variation set):
	 *   assets/songs/<song>/metadata-<variation>.json
	 *   assets/data/extra-songs/<song>/metadata-<variation>.json
	 *   legacy data/.../metadata-<variation>.json
	 * Then base metadata.json in the same roots.
	 */
	static function jsonPaths(folder:String, extraFreeplay:Bool, ?variationKey:String):Array<String>
	{
		var list:Array<String> = [];
		var fileName:String = (variationKey != null && variationKey.length > 0)
			? ('metadata-' + variationKey + '.json')
			: 'metadata.json';

		// Freeplay Extra layout first when extraFreeplay:
		//   assets/data/extra-songs/<song>/metadata.json
		if(extraFreeplay)
		{
			try list.push(Paths.getPath('extra-songs/' + folder + '/' + fileName, TEXT, 'data', true)) catch(e:Dynamic) {}
			list.push('assets/data/extra-songs/' + folder + '/' + fileName);
		}

		// NEW layout
		try list.push(Paths.getPath(folder + '/' + fileName, TEXT, 'songs', true)) catch(e:Dynamic) {}
		list.push('assets/songs/' + folder + '/' + fileName);
		list.push('assets/base_game/songs/' + folder + '/' + fileName);
		list.push('assets/base_game/shared/songs/' + folder + '/' + fileName);

		// Extra freeplay fallback
		try list.push(Paths.getPath('extra-songs/' + folder + '/' + fileName, TEXT, 'data', true)) catch(e:Dynamic) {}
		list.push('assets/data/extra-songs/' + folder + '/' + fileName);

		// Legacy
		list.push('data/songs/' + folder + '/' + fileName);
		list.push('data/' + folder + '/' + fileName);
		if(variationKey == null)
		{
			list.push('data/songs/' + folder + '/' + folder + '-metadata.json');
			list.push('data/' + folder + '/' + folder + '-metadata.json');
		}

		return uniquePaths(list);
	}

	static function uniquePaths(list:Array<String>):Array<String>
	{
		var out:Array<String> = [];
		for (p in list)
		{
			if(p == null || p.length < 1) continue;
			if(!out.contains(p)) out.push(p);
		}
		return out;
	}

	static function readText(path:String):String
	{
		if(path == null) return null;
		#if MODS_ALLOWED
		try
		{
			var full:String = Paths.modFolders(path);
			if(full != null && sys.FileSystem.exists(full))
				return sys.io.File.getContent(full);
		}
		catch(e:Dynamic) {}
		#end
		// Build asset first: base_game/songs is renamed to assets/songs in the
		// build, so an old disk copy in assets/songs must not shadow the
		// updated metadata (freeplayColor) that came from base_game.
		try
		{
			if(openfl.utils.Assets.exists(path))
				return openfl.utils.Assets.getText(path);
		}
		catch(e:Dynamic) {}
		#if MODS_ALLOWED
		try
		{
			if(sys.FileSystem.exists(path))
				return sys.io.File.getContent(path);
		}
		catch(e:Dynamic) {}
		#end
		return null;
	}

	static function readCutsceneDialogues(meta:SongMeta, data:Dynamic):Void
	{
		if(data == null) return;
		if(meta.useMiddlescroll == null) meta.useMiddlescroll = boolField(data, ['useMiddlescroll', 'useMiddleScroll']);
		var cd:Dynamic = Reflect.field(data, 'cutscene_dialogues');
		if(cd == null) cd = Reflect.field(data, 'cutsceneDialogues');
		if(cd != null)
		{
			if(meta.enableCutscene == null) meta.enableCutscene = boolField(cd, ['enable-cutscene', 'enableCutscene']);
			if(meta.enableDialogues == null) meta.enableDialogues = boolField(cd, ['enable-dialogues', 'enableDialogues']);
			if(meta.introDialogue == null) meta.introDialogue = strField(cd, ['introDialogue', 'intro']);
			if(meta.endDialogue == null) meta.endDialogue = strField(cd, ['endDialogue', 'end']);
			if(meta.introCutscene == null) meta.introCutscene = strField(cd, ['introCutscene', 'cutscene', 'introVideo']);
			if(meta.endCutscene == null) meta.endCutscene = strField(cd, ['endCutscene', 'endVideo']);
		}
	}

	/** Parse flat Pico metadata.json or V-Slice-like nested JSON. */
	public static function fromDynamic(data:Dynamic):SongMeta
	{
		if(data == null) return null;
		var meta:SongMeta = new SongMeta();

		meta.songFileName = strField(data, ['songFileName', 'songName', 'song', 'name']);
		meta.displayName = strField(data, ['displayName', 'display', 'title']);
		meta.artist = joinStringOrArray(data, ['artist', 'composer', 'composers']);
		meta.charter = joinStringOrArray(data, ['charter', 'chartAuthor', 'author']);
		meta.album = strField(data, ['album']);
		meta.pauseSongMenu = strField(data, ['PauseSongMenu', 'pauseSongMenu', 'pauseSong', 'pauseMusic']);
		meta.useModcharts = boolField(data, ['useModcharts', 'useModCharts']);
		readCutsceneDialogues(meta, data);
		meta.freeplayIcon = strField(data, ['freeplayIcon', 'icon']);
		meta.freeplayColor = freeplayColorField(data, ['freeplayColor', 'color']);
		meta.instSuffix = strField(data, ['instSuffix', 'instrumentalSuffix']);
		meta.vocalsSuffix = strField(data, ['vocalsSuffix', 'voicesSuffix']);
		meta.vocalPlayerSuffix = strField(data, ['vocalPlayerSuffix', 'playerVocalsSuffix']);
		meta.vocalOpponentSuffix = strField(data, ['vocalOpponentSuffix', 'opponentVocalsSuffix']);
		meta.playerVocals = strField(data, ['playerVocals', 'playerVocal']);
		meta.opponentVocals = strField(data, ['opponentVocals', 'opponentVocal']);

		// New format: meta_dataAssts.meta_characters { player, girlfriend, opponent }
		var metaAssets:Dynamic = Reflect.field(data, 'meta_dataAssts');
		if(metaAssets == null) metaAssets = Reflect.field(data, 'meta_dataAssets');
		if(metaAssets == null) metaAssets = Reflect.field(data, 'metaDataAssets');
		if(metaAssets != null)
		{
			var mc:Dynamic = Reflect.field(metaAssets, 'meta_characters');
			if(mc == null) mc = Reflect.field(metaAssets, 'meta_characters_data');
			if(mc == null) mc = Reflect.field(metaAssets, 'characters');
			if(mc != null)
			{
				if(meta.player == null) meta.player = strField(mc, ['player', 'bf', 'player1']);
				if(meta.opponent == null) meta.opponent = strField(mc, ['opponent', 'dad', 'player2']);
				if(meta.girlfriend == null) meta.girlfriend = strField(mc, ['girlfriend', 'gf', 'gfVersion']);
			}
			// song_Path may also live under meta_dataAssts
			var spNested:Dynamic = Reflect.field(metaAssets, 'song_Path');
			if(spNested == null) spNested = Reflect.field(metaAssets, 'songPath');
			if(spNested != null)
			{
				if(meta.songFileName == null)
					meta.songFileName = strField(spNested, ['songName', 'songFile', 'songFileName', 'song', 'file']);
				if(meta.displayName == null)
					meta.displayName = strField(spNested, ['DisplayName', 'displayName', 'display', 'title', 'name']);
			}
		}

		// characters_data { player, girlfriend, opponent } (legacy / flat)
		var charsData:Dynamic = Reflect.field(data, 'characters_data');
		if(charsData == null) charsData = Reflect.field(data, 'charactersData');
		if(charsData == null) charsData = Reflect.field(data, 'characters');
		if(charsData != null)
		{
			if(meta.player == null) meta.player = strField(charsData, ['player', 'bf', 'player1']);
			if(meta.opponent == null) meta.opponent = strField(charsData, ['opponent', 'dad', 'player2']);
			if(meta.girlfriend == null) meta.girlfriend = strField(charsData, ['girlfriend', 'gf', 'gfVersion']);
		}

		// songPath / song_Path { songFile, songName, DisplayName }
		var songPath:Dynamic = Reflect.field(data, 'songPath');
		if(songPath == null) songPath = Reflect.field(data, 'song_Path');
		if(songPath == null) songPath = Reflect.field(data, 'song_path');
		if(songPath != null)
		{
			if(meta.songFileName == null)
				meta.songFileName = strField(songPath, ['songName', 'songFile', 'songFileName', 'song', 'file']);
			if(meta.displayName == null)
				meta.displayName = strField(songPath, ['DisplayName', 'displayName', 'display', 'title', 'name']);
		}

		// Nested playData (V-Slice + new Pico metadata)
		var playData:Dynamic = Reflect.field(data, 'playData');
		if(playData != null)
		{
			if(meta.stage == null) meta.stage = strField(playData, ['stage']);
			if(meta.noteStyle == null) meta.noteStyle = strField(playData, ['noteStyle', 'noteSkin']);
			// Difficulties: songDifficulties (new) + split legacy lists
			if(meta.difficulties == null)
				meta.difficulties = stringArrayField(playData, ['songDifficulties', 'chart_Difficulties', 'difficulties']);
			if(meta.storyDifficulties == null)
				meta.storyDifficulties = stringArrayField(playData, ['songStoryDifficulties', 'storymode_difficulty', 'storyDifficulties', 'story_difficulty']);
			if(meta.freeplayDifficulties == null)
				meta.freeplayDifficulties = stringArrayField(playData, ['songFreeplayDifficulties', 'freeplay_difficulty', 'freeplayDifficulties', 'freeplay_diffs']);
			if(meta.songFreeplayExtraDificuldades == null)
				meta.songFreeplayExtraDificuldades = stringArrayField(playData, ['songFreeplayExtraDificuldades', 'songFreeplayExtraDifficulties']);
			if(meta.difficulties == null && meta.freeplayDifficulties != null)
				meta.difficulties = meta.freeplayDifficulties.copy();
			else if(meta.difficulties == null && meta.storyDifficulties != null)
				meta.difficulties = meta.storyDifficulties.copy();
			if(meta.songSection == null)
				meta.songSection = stringArrayField(playData, ['songSection', 'song_section', 'section']);
			if(meta.variations == null) meta.variations = stringArrayField(playData, ['songVariations', 'chart_Variations', 'variations']);
			if(meta.album == null) meta.album = strField(playData, ['album']);
			if(meta.songFileName == null) meta.songFileName = strField(playData, ['songFileName', 'songFile', 'songName', 'song']);
			if(meta.displayName == null) meta.displayName = strField(playData, ['DisplayName', 'displayName', 'display', 'title']);
			if(meta.freeplayIcon == null) meta.freeplayIcon = strField(playData, ['freeplayIcon', 'icon']);
			if(meta.freeplayColor == null) meta.freeplayColor = freeplayColorField(playData, ['freeplayColor', 'color']);
			if(meta.useModcharts == null) meta.useModcharts = boolField(playData, ['useModcharts', 'useModCharts']);
			readCutsceneDialogues(meta, playData);
			if(meta.pauseSongMenu == null) meta.pauseSongMenu = strField(playData, ['PauseSongMenu', 'pauseSongMenu', 'pauseSong', 'pauseMusic']);
			// Vocals character ids (Player-Vocals / Opponent-Vocals arrays or strings)
			if(meta.playerVocals == null)
				meta.playerVocals = firstStringOrArray(playData, ['Player-Vocals', 'playerVocals', 'playerVocal', 'PlayerVocals']);
			if(meta.opponentVocals == null)
				meta.opponentVocals = firstStringOrArray(playData, ['Opponent-Vocals', 'opponentVocals', 'opponentVocal', 'OpponentVocals']);
			// Suffixes: when no separate Player/Opponent-VocalsSuffix, instSuffix + vocalsSuffix apply
			if(meta.instSuffix == null) meta.instSuffix = strField(playData, ['instSuffix', 'instrumentalSuffix']);
			if(meta.vocalsSuffix == null) meta.vocalsSuffix = strField(playData, ['vocalsSuffix', 'voicesSuffix']);
			if(meta.vocalPlayerSuffix == null)
				meta.vocalPlayerSuffix = firstStringOrArray(playData, ['Player-VocalsSuffix', 'vocalPlayerSuffix', 'playerVocalsSuffix', 'PlayerVocalsSuffix']);
			if(meta.vocalOpponentSuffix == null)
				meta.vocalOpponentSuffix = firstStringOrArray(playData, ['Opponent-VocalsSuffix', 'vocalOpponentSuffix', 'opponentVocalsSuffix', 'OpponentVocalsSuffix']);
			// Flat playerVocals strings still accepted
			if(meta.playerVocals == null) meta.playerVocals = strField(playData, ['playerVocals', 'playerVocal']);
			if(meta.opponentVocals == null) meta.opponentVocals = strField(playData, ['opponentVocals', 'opponentVocal']);
			if(meta.vocalPlayerSuffix == null) meta.vocalPlayerSuffix = strField(playData, ['vocalPlayerSuffix', 'playerVocalsSuffix']);
			if(meta.vocalOpponentSuffix == null) meta.vocalOpponentSuffix = strField(playData, ['vocalOpponentSuffix', 'opponentVocalsSuffix']);

			var chars:Dynamic = Reflect.field(playData, 'characters');
			if(chars == null) chars = Reflect.field(playData, 'characters_data');
			if(chars != null)
			{
				if(meta.player == null) meta.player = strField(chars, ['player', 'bf', 'player1']);
				if(meta.opponent == null) meta.opponent = strField(chars, ['opponent', 'dad', 'player2']);
				if(meta.girlfriend == null) meta.girlfriend = strField(chars, ['girlfriend', 'gf', 'gfVersion']);
			}
		}

		// Flat keys
		if(meta.stage == null) meta.stage = strField(data, ['stage']);
		if(meta.noteStyle == null) meta.noteStyle = strField(data, ['noteStyle', 'noteSkin']);
		if(meta.player == null) meta.player = strField(data, ['player', 'player1', 'bf']);
		if(meta.opponent == null) meta.opponent = strField(data, ['opponent', 'player2', 'dad']);
		if(meta.girlfriend == null) meta.girlfriend = strField(data, ['girlfriend', 'gfVersion', 'gf']);
		if(meta.storyDifficulties == null)
			meta.storyDifficulties = stringArrayField(data, ['songStoryDifficulties', 'storymode_difficulty', 'storyDifficulties']);
		if(meta.freeplayDifficulties == null)
			meta.freeplayDifficulties = stringArrayField(data, ['songFreeplayDifficulties', 'freeplay_difficulty', 'freeplayDifficulties']);
		if(meta.songSection == null)
			meta.songSection = stringArrayField(data, ['songSection', 'song_section', 'section']);
		if(meta.difficulties == null) meta.difficulties = stringArrayField(data, ['chart_Difficulties', 'difficulties']);
		if(meta.difficulties == null && meta.freeplayDifficulties != null)
			meta.difficulties = meta.freeplayDifficulties.copy();
		else if(meta.difficulties == null && meta.storyDifficulties != null)
			meta.difficulties = meta.storyDifficulties.copy();
		if(meta.variations == null) meta.variations = stringArrayField(data, ['chart_Variations', 'songVariations', 'variations']);
		if(meta.songVariation == null) meta.songVariation = strField(data, ['songVariation', 'variation']);

		// playerVocals / opponentVocals → vocal*Suffix for Paths.voices
		if(meta.vocalPlayerSuffix == null && meta.playerVocals != null && meta.playerVocals.length > 0)
			meta.vocalPlayerSuffix = normalizeVocalToken(meta.playerVocals);
		if(meta.vocalOpponentSuffix == null && meta.opponentVocals != null && meta.opponentVocals.length > 0)
			meta.vocalOpponentSuffix = normalizeVocalToken(meta.opponentVocals);

		return meta;
	}

	public static function fromSong(song:Dynamic):SongMeta
	{
		if(song == null) return new SongMeta();
		var meta:SongMeta = new SongMeta();
		meta.songFileName = strVal(Reflect.field(song, 'songFileName'));
		if(meta.songFileName == null) meta.songFileName = strVal(Reflect.field(song, 'song'));
		meta.displayName = strVal(Reflect.field(song, 'displayName'));
		meta.artist = strVal(Reflect.field(song, 'artist'));
		meta.charter = strVal(Reflect.field(song, 'charter'));
		meta.stage = strVal(Reflect.field(song, 'stage'));
		meta.noteStyle = strVal(Reflect.field(song, 'noteStyle'));
		meta.player = strVal(Reflect.field(song, 'player'));
		if(meta.player == null) meta.player = strVal(Reflect.field(song, 'player1'));
		meta.opponent = strVal(Reflect.field(song, 'opponent'));
		if(meta.opponent == null) meta.opponent = strVal(Reflect.field(song, 'player2'));
		meta.girlfriend = strVal(Reflect.field(song, 'girlfriend'));
		if(meta.girlfriend == null) meta.girlfriend = strVal(Reflect.field(song, 'gfVersion'));
		meta.pauseSongMenu = strVal(Reflect.field(song, 'PauseSongMenu'));
		if(meta.pauseSongMenu == null) meta.pauseSongMenu = strVal(Reflect.field(song, 'pauseSong'));
		meta.useModcharts = boolField(song, ['useModcharts', 'useModCharts']);
		meta.difficulties = stringArrayField(song, ['freeplayDifficulties', 'difficulties']);
		meta.variations = stringArrayField(song, ['songVariations', 'variations']);
		meta.songVariation = strVal(Reflect.field(song, 'songVariation'));
		if(meta.songVariation == null) meta.songVariation = strVal(Reflect.field(song, 'variation'));
		meta.instSuffix = strVal(Reflect.field(song, 'instSuffix'));
		meta.vocalsSuffix = strVal(Reflect.field(song, 'vocalsSuffix'));
		meta.vocalPlayerSuffix = strVal(Reflect.field(song, 'vocalPlayerSuffix'));
		meta.vocalOpponentSuffix = strVal(Reflect.field(song, 'vocalOpponentSuffix'));
		return meta;
	}

	/**
	 * Apply meta onto Psych chart fields.
	 * overwriteExisting = false keeps values already set on the chart.
	 */
	public static function applyToSong(song:Dynamic, meta:SongMeta, overwriteExisting:Bool = false):Void
	{
		if(song == null || meta == null) return;

		// songFileName drives folder paths; mirror onto SONG.song for Psych loaders
		if(meta.songFileName != null && meta.songFileName.length > 0)
		{
			var folderId:String = Paths.formatToSongPath(meta.songFileName);
			if(overwriteExisting || emptyField(Reflect.field(song, 'songFileName')))
				Reflect.setField(song, 'songFileName', folderId);
			if(overwriteExisting || emptyField(Reflect.field(song, 'song')))
				Reflect.setField(song, 'song', folderId);
		}
		setIf(song, 'displayName', meta.displayName, overwriteExisting);
		setIf(song, 'artist', meta.artist, overwriteExisting);
		setIf(song, 'charter', meta.charter, overwriteExisting);
		setIf(song, 'stage', meta.stage, overwriteExisting);
		if(meta.noteStyle != null && meta.noteStyle.length > 0)
		{
			if(overwriteExisting || emptyField(Reflect.field(song, 'noteStyle')))
				Reflect.setField(song, 'noteStyle', Song.cleanNoteStyleName(meta.noteStyle));
		}
		// Pico names + Psych legacy aliases
		setIf(song, 'player', meta.player, overwriteExisting);
		setIf(song, 'opponent', meta.opponent, overwriteExisting);
		setIf(song, 'girlfriend', meta.girlfriend, overwriteExisting);
		setIf(song, 'player1', meta.player, overwriteExisting);
		setIf(song, 'player2', meta.opponent, overwriteExisting);
		setIf(song, 'gfVersion', meta.girlfriend, overwriteExisting);
		setIf(song, 'pauseSong', meta.pauseSongMenu, overwriteExisting);
		setIf(song, 'PauseSongMenu', meta.pauseSongMenu, overwriteExisting);

		// BPM + scrollSpeed live on chart.json (songBPM / scrollSpeed) — meta no longer applies them

		if(meta.useModcharts != null)
		{
			if(overwriteExisting || Reflect.field(song, 'useModcharts') == null)
				Reflect.setField(song, 'useModcharts', meta.useModcharts);
		}
		var fpDiffs:Array<String> = meta.freeplayDifficulties != null && meta.freeplayDifficulties.length > 0
			? meta.freeplayDifficulties
			: meta.difficulties;
		if(fpDiffs != null && fpDiffs.length > 0)
		{
			if(overwriteExisting || Reflect.field(song, 'freeplayDifficulties') == null)
				Reflect.setField(song, 'freeplayDifficulties', fpDiffs.copy());
		}
		if(meta.storyDifficulties != null && meta.storyDifficulties.length > 0)
		{
			if(overwriteExisting || Reflect.field(song, 'storyDifficulties') == null)
				Reflect.setField(song, 'storyDifficulties', meta.storyDifficulties.copy());
		}
		if(meta.songSection != null && meta.songSection.length > 0)
		{
			if(overwriteExisting || Reflect.field(song, 'songSection') == null)
				Reflect.setField(song, 'songSection', meta.songSection.copy());
		}
		if(meta.variations != null && meta.variations.length > 0)
		{
			if(overwriteExisting || Reflect.field(song, 'songVariations') == null)
				Reflect.setField(song, 'songVariations', meta.variations.copy());
			if(overwriteExisting || Reflect.field(song, 'variations') == null)
				Reflect.setField(song, 'variations', meta.variations.copy());
		}
		if(meta.songVariation != null && meta.songVariation.length > 0)
		{
			if(overwriteExisting || emptyField(Reflect.field(song, 'songVariation')))
			{
				Reflect.setField(song, 'songVariation', meta.songVariation);
				Reflect.setField(song, 'variation', meta.songVariation);
			}
		}

		// Audio suffixes (keep leading "-" if provided: "-pico")
		setIf(song, 'instSuffix', meta.instSuffix, overwriteExisting);
		setIf(song, 'vocalsSuffix', meta.vocalsSuffix, overwriteExisting);
		setIf(song, 'vocalPlayerSuffix', meta.vocalPlayerSuffix, overwriteExisting);
		setIf(song, 'vocalOpponentSuffix', meta.vocalOpponentSuffix, overwriteExisting);
		setIf(song, 'playerVocals', meta.playerVocals, overwriteExisting);
		setIf(song, 'opponentVocals', meta.opponentVocals, overwriteExisting);
		// Push vocal tokens into Paths so Paths.voices picks them up
		try
		{
			if(meta.vocalPlayerSuffix != null && meta.vocalPlayerSuffix.length > 0)
				Paths.vocalPlayerSuffix = meta.vocalPlayerSuffix;
			if(meta.vocalOpponentSuffix != null && meta.vocalOpponentSuffix.length > 0)
				Paths.vocalOpponentSuffix = meta.vocalOpponentSuffix;
			if(meta.vocalsSuffix != null && meta.vocalsSuffix.length > 0)
				Paths.vocalsSuffix = meta.vocalsSuffix;
			if(meta.instSuffix != null && meta.instSuffix.length > 0)
				Paths.instSuffix = meta.instSuffix;
		}
		catch(e:Dynamic) {}
		try Paths.applyAudioSuffixesFromMeta(meta) catch(e:Dynamic) {}
	}

	public function getDisplayName(?fallback:String = null):String
	{
		if(displayName != null && displayName.trim().length > 0)
			return displayName.trim();
		if(songFileName != null && songFileName.trim().length > 0)
			return songFileName.trim();
		if(fallback != null) return fallback;
		return '';
	}

	public function getDifficulties(?fallback:Array<String> = null):Array<String>
	{
		if(difficulties != null && difficulties.length > 0)
			return difficulties.copy();
		return fallback != null ? fallback.copy() : [];
	}

	public function getVariations():Array<String>
	{
		if(variations != null && variations.length > 0)
			return variations.copy();
		return [];
	}

	/** Pico flat metadata.json matching your format */
	public function toJsonString():String
	{
		// Characters and songName live on the chart root now, not metadata.
		// song_Path is written ONCE (root only) and without songName.
		var songPathObj:Dynamic = {};
		if(displayName != null) Reflect.setField(songPathObj, 'DisplayName', displayName);

		var play:Dynamic = {};
		var diffs:Array<String> = difficulties != null ? difficulties : (freeplayDifficulties != null ? freeplayDifficulties : storyDifficulties);
		if(diffs != null && diffs.length > 0) Reflect.setField(play, 'songDifficulties', diffs);
		if(storyDifficulties != null && storyDifficulties.length > 0) Reflect.setField(play, 'songStoryDifficulties', storyDifficulties);
		if(freeplayDifficulties != null && freeplayDifficulties.length > 0) Reflect.setField(play, 'songFreeplayDifficulties', freeplayDifficulties);
		if(songFreeplayExtraDificuldades != null && songFreeplayExtraDificuldades.length > 0) Reflect.setField(play, 'songFreeplayExtraDificuldades', songFreeplayExtraDificuldades);
		if(variations != null && variations.length > 0) Reflect.setField(play, 'songVariations', variations);
		if(stage != null) Reflect.setField(play, 'stage', stage);
		if(noteStyle != null) Reflect.setField(play, 'noteStyle', noteStyle);
		if(instSuffix != null) Reflect.setField(play, 'instSuffix', instSuffix);
		if(vocalsSuffix != null) Reflect.setField(play, 'vocalsSuffix', vocalsSuffix);
		if(vocalPlayerSuffix != null)
			Reflect.setField(play, 'Player-VocalsSuffix', [vocalPlayerSuffix]);
		if(vocalOpponentSuffix != null)
			Reflect.setField(play, 'Opponent-VocalsSuffix', [vocalOpponentSuffix]);
		if(playerVocals != null)
			Reflect.setField(play, 'Player-Vocals', [playerVocals]);
		if(opponentVocals != null)
			Reflect.setField(play, 'Opponent-Vocals', [opponentVocals]);
		if(pauseSongMenu != null) Reflect.setField(play, 'PauseSongMenu', pauseSongMenu);
		if(useModcharts != null) Reflect.setField(play, 'useModCharts', useModcharts);
		if(useMiddlescroll != null) Reflect.setField(play, 'useMiddlescroll', useMiddlescroll);
		var cd:Dynamic = {};
		Reflect.setField(cd, 'enable-cutscene', enableCutscene == true);
		Reflect.setField(cd, 'enable-dialogues', enableDialogues == true);
		if(introDialogue != null) Reflect.setField(cd, 'introDialogue', introDialogue);
		if(endDialogue != null) Reflect.setField(cd, 'endDialogue', endDialogue);
		if(introCutscene != null) Reflect.setField(cd, 'introCutscene', introCutscene);
		if(endCutscene != null) Reflect.setField(cd, 'endCutscene', endCutscene);
		Reflect.setField(play, 'cutscene_dialogues', cd);
		if(freeplayIcon != null) Reflect.setField(play, 'freeplayIcon', freeplayIcon);
		if(freeplayColor != null) Reflect.setField(play, 'freeplayColor', freeplayColor);
		if(songSection != null) Reflect.setField(play, 'songSection', songSection);

		var root:Dynamic = {};
		Reflect.setField(root, 'song_Path', songPathObj);
		Reflect.setField(root, 'playData', play);
		return Json.stringify(root, null, '\t');
	}

	public function getStoryDifficulties():Array<String>
	{
		if(storyDifficulties != null && storyDifficulties.length > 0)
			return storyDifficulties.copy();
		if(difficulties != null && difficulties.length > 0)
			return difficulties.copy();
		return [];
	}

	/** Difficulties for Freeplay / Extra (falls back to combined list). */
	public function getFreeplayDifficulties():Array<String>
	{
		if(freeplayDifficulties != null && freeplayDifficulties.length > 0)
			return freeplayDifficulties.copy();
		if(difficulties != null && difficulties.length > 0)
			return difficulties.copy();
		return [];
	}

	/**
	 * songSection visibility (song meta only: freeplay | freeplayExtra).
	 * Empty / null → appears in freeplay (default).
	 */
	public function isInSongSection(section:String):Bool
	{
		var want:String = section == null ? '' : section.trim().toLowerCase();
		if(want.length < 1) return true;
		if(songSection == null || songSection.length < 1)
			return want == 'freeplay'; // default songs show in freeplay

		for (sec in songSection)
		{
			if(sec == null) continue;
			var cur:String = sec.trim().toLowerCase();
			if(cur == want) return true;
			if(want == 'freeplay' && (cur == 'freeplay' || cur == 'fp')) return true;
			if(want == 'freeplayextra' && (cur == 'freeplayextra' || cur == 'freeplay-extra' || cur == 'extra' || cur == 'extrasongs'))
				return true;
		}
		return false;
	}

	// ---- helpers ----

	static function setIf(song:Dynamic, field:String, value:String, overwrite:Bool):Void
	{
		if(value == null || value.length < 1) return;
		if(overwrite || emptyField(Reflect.field(song, field)))
			Reflect.setField(song, field, value);
	}

	static function emptyField(current:Dynamic):Bool
	{
		if(current == null) return true;
		return Std.string(current).trim().length < 1;
	}

	static function strVal(v:Dynamic):String
	{
		if(v == null) return null;
		var s:String = Std.string(v).trim();
		return (s.length > 0 && s.toLowerCase() != 'null') ? s : null;
	}

	static function strField(obj:Dynamic, names:Array<String>):String
	{
		if(obj == null) return null;
		for (name in names)
		{
			var v:Dynamic = Reflect.field(obj, name);
			var s:String = strVal(v);
			if(s != null) return s;
		}
		return null;
	}

	/** Accept string or array of strings (charter / composers). */
	static function joinStringOrArray(obj:Dynamic, names:Array<String>):String
	{
		if(obj == null) return null;
		for (name in names)
		{
			var v:Dynamic = Reflect.field(obj, name);
			if(v == null) continue;
			if(Std.isOfType(v, Array))
			{
				var parts:Array<String> = [];
				for (item in (cast v:Array<Dynamic>))
				{
					var s:String = strVal(item);
					if(s != null) parts.push(s);
				}
				if(parts.length > 0) return parts.join(', ');
				continue;
			}
			var s:String = strVal(v);
			if(s != null) return s;
		}
		return null;
	}

	static function firstStringOrArray(obj:Dynamic, names:Array<String>):String
	{
		if(obj == null) return null;
		for (name in names)
		{
			var value:Dynamic = Reflect.field(obj, name);
			if(value == null) continue;
			if(Std.isOfType(value, Array))
			{
				for (item in (cast value:Array<Dynamic>))
				{
					var text:String = strVal(item);
					if(text != null) return text;
				}
				continue;
			}
			var text:String = strVal(value);
			if(text != null) return text;
		}
		return null;
	}

	static function floatField(obj:Dynamic, names:Array<String>):Null<Float>
	{
		if(obj == null) return null;
		for (name in names)
		{
			var v:Dynamic = Reflect.field(obj, name);
			if(v == null) continue;
			var f:Float = Std.parseFloat(Std.string(v));
			if(!Math.isNaN(f)) return f;
		}
		return null;
	}

	static function boolField(obj:Dynamic, names:Array<String>):Null<Bool>
	{
		if(obj == null) return null;
		for (name in names)
		{
			if(!Reflect.hasField(obj, name)) continue;
			var v:Dynamic = Reflect.field(obj, name);
			if(v == true || v == false) return v;
			if(v != null)
			{
				var s:String = Std.string(v).toLowerCase();
				if(s == 'true' || s == '1') return true;
				if(s == 'false' || s == '0') return false;
			}
		}
		return null;
	}

	static function stringArrayField(obj:Dynamic, names:Array<String>):Array<String>
	{
		if(obj == null) return null;
		for (name in names)
		{
			var v:Dynamic = Reflect.field(obj, name);
			if(v == null) continue;
			if(Std.isOfType(v, Array))
			{
				var out:Array<String> = [];
				for (item in (cast v:Array<Dynamic>))
				{
					var s:String = strVal(item);
					if(s != null) out.push(s);
				}
				return out.length > 0 ? out : null;
			}
			var asStr:String = strVal(v);
			if(asStr != null) return splitList(asStr);
		}
		return null;
	}

	public static function normalizeVocalToken(value:String):String
	{
		if(value == null) return null;
		var v:String = value.trim();
		if(v.length < 1) return null;
		if(StringTools.startsWith(v, '-')) return v;
		return '-' + Paths.formatToSongPath(v);
	}

	/**
	 * freeplayColor from JSON:
	 *   "#AF66CE" / "AF66CE" / "0xFFAF66CE"
	 *   [175, 102, 206] (Psych RGB)
	 */

	/** Difficulties for Story Mode (falls back to combined list). */
	static function splitList(value:String):Array<String>
	{
		var out:Array<String> = [];
		for (part in value.split(','))
		{
			var s:String = StringTools.trim(part);
			if(s.length > 0) out.push(s);
		}
		return out.length > 0 ? out : null;
	}

	public function isFreeplaySong():Bool
		return isInSongSection('freeplay');

	public function isFreeplayExtraSong():Bool
		return isInSongSection('freeplayExtra');


		public static function freeplayColorField(data:Dynamic, names:Array<String>):String
	{
		if(data == null) return null;
		for (name in names)
		{
			if(!Reflect.hasField(data, name)) continue;
			var parsed:String = normalizeFreeplayColor(Reflect.field(data, name));
			if(parsed != null) return parsed;
		}
		return null;
	}

	public static function normalizeFreeplayColor(raw:Dynamic):String
	{
		if(raw == null) return null;
		if(Std.isOfType(raw, Array))
		{
			var arr:Array<Dynamic> = cast raw;
			if(arr.length == 1) return normalizeFreeplayColor(arr[0]);
			if(arr.length < 3) return null;
			var rf:Float = Std.parseFloat(Std.string(arr[0]));
			var gf:Float = Std.parseFloat(Std.string(arr[1]));
			var bf:Float = Std.parseFloat(Std.string(arr[2]));
			if(Math.isNaN(rf) || Math.isNaN(gf) || Math.isNaN(bf)) return null;
			var r:Int = Std.int(rf);
			var g:Int = Std.int(gf);
			var b:Int = Std.int(bf);
			r = Std.int(Math.max(0, Math.min(255, r)));
			g = Std.int(Math.max(0, Math.min(255, g)));
			b = Std.int(Math.max(0, Math.min(255, b)));
			return ('#' + StringTools.hex(r, 2) + StringTools.hex(g, 2) + StringTools.hex(b, 2)).toUpperCase();
		}
		var s:String = Std.string(raw).trim();
		if(s.length < 1) return null;
		if(StringTools.startsWith(s, '#'))
		{
			var hex:String = s.substr(1);
			if(hex.length == 8) hex = hex.substr(2);
			if(hex.length == 6 && isHexString(hex)) return ('#' + hex).toUpperCase();
			return null;
		}
		if(StringTools.startsWith(s.toLowerCase(), '0x'))
		{
			var h:String = s.substr(2);
			if(h.length == 8) h = h.substr(2);
			if(h.length == 6 && isHexString(h)) return ('#' + h).toUpperCase();
			return null;
		}
		if(s.length == 6)
		{
			var ok:Bool = true;
			for (i in 0...6)
			{
				var c:Int = s.charCodeAt(i);
				var isHex:Bool = (c >= 48 && c <= 57) || (c >= 65 && c <= 70) || (c >= 97 && c <= 102);
				if(!isHex) { ok = false; break; }
			}
			if(ok) return ('#' + s).toUpperCase();
		}
		if(s.indexOf(',') >= 0)
		{
			var parts:Array<String> = s.split(',');
			if(parts.length >= 3)
			{
				var rrf:Float = Std.parseFloat(parts[0].trim());
				var ggf:Float = Std.parseFloat(parts[1].trim());
				var bbf:Float = Std.parseFloat(parts[2].trim());
				if(Math.isNaN(rrf) || Math.isNaN(ggf) || Math.isNaN(bbf)) return null;
				var rr:Int = Std.int(Math.max(0, Math.min(255, rrf)));
				var gg:Int = Std.int(Math.max(0, Math.min(255, ggf)));
				var bb:Int = Std.int(Math.max(0, Math.min(255, bbf)));
				return ('#' + StringTools.hex(rr, 2) + StringTools.hex(gg, 2) + StringTools.hex(bb, 2)).toUpperCase();
			}
		}
		return null;
	}

	static function isHexString(s:String):Bool
	{
		if(s == null || s.length < 1) return false;
		for (i in 0...s.length)
		{
			var c:Int = s.charCodeAt(i);
			if(!((c >= 48 && c <= 57) || (c >= 65 && c <= 70) || (c >= 97 && c <= 102))) return false;
		}
		return true;
	}

	/** 0xAARRGGBB for Freeplay / UI */
	public static function parseFreeplayColor(value:Dynamic, ?fallback:Int = 0xFF9271FD):Int
	{
		var norm:String = normalizeFreeplayColor(value);
		if(norm == null || norm.length < 1) return fallback;
		var hex:String = StringTools.startsWith(norm, '#') ? norm.substr(1) : norm;
		if(hex.length == 6) hex = 'FF' + hex;
		var n:Null<Int> = Std.parseInt('0x' + hex);
		return n != null ? n : fallback;
	}

	static function floatMapField(obj:Dynamic, names:Array<String>):Map<String, Float>
	{
		if(obj == null) return null;
		for (name in names)
		{
			var v:Dynamic = Reflect.field(obj, name);
			if(v == null) continue;
			if(Std.isOfType(v, Array)) continue; // invalid form in some drafts
			if(Type.typeof(v) != TObject) continue;
			var map:Map<String, Float> = new Map();
			for (k in Reflect.fields(v))
			{
				var n:Float = Std.parseFloat(Std.string(Reflect.field(v, k)));
				if(!Math.isNaN(n) && n > 0)
					map.set(k.toLowerCase(), n);
			}
			if(map.keys().hasNext()) return map;
		}
		return null;
	}

	static function resolveDifficultyKey():String
	{
		try
		{
			var d:String = Difficulty.getString(null, false);
			if(d != null && d.trim().length > 0)
				return Paths.formatToSongPath(d);
		}
		catch(e:Dynamic) {}
		return 'normal';
	}
}