package funkin.play;

import funkin.modding.Mods;
import funkin.play.components.SongMeta;
import funkin.states.stages.StageData;
import funkin.states.menus.MainMenuState;
import funkin.data.objects.game.note.data.Note;
import funkin.utils.engines.pico.AntiPiracy;

import haxe.Json;
import lime.utils.Assets;

#if sys
import sys.FileSystem;
import sys.io.File;
#end
using StringTools;

typedef SwagSong = {
	var song:String;
	@:optional var songFileName:String;
	@:optional var displayName:String;
	@:optional var opponentMode:String;
	@:optional var artist:String;
	@:optional var charter:String;
	var notes:Array<SwagSection>;
	var events:Array<Dynamic>;
	var bpm:Float;
	var needsVoices:Bool;
	var speed:Float;
	var offset:Float;

	var player:String;
	var girlfriend:String;
	var opponent:String;
	var stage:String;
	@:optional var format:String;
	@:optional var formatChart:String;
	@:optional var generatedBy:String;

	@:optional var pauseSong:String;
	@:optional var instSuffix:String;
	@:optional var vocalsSuffix:String;
	@:optional var vocalPlayerSuffix:String;
	@:optional var vocalOpponentSuffix:String;
	@:optional var gameOverChar:String;
	@:optional var gameOverSound:String;
	@:optional var gameOverLoop:String;
	@:optional var gameOverEnd:String;

	@:optional var arrowSkin:String;
	@:optional var splashSkin:String;
	@:optional var variation:String;
	@:optional var songVariation:String;
	@:optional var freeplayDifficulties:Array<String>;
	@:optional var songVariations:Array<String>;
	@:optional var noteStyle:String;
	@:optional var enableSongScripts:Bool;
	@:optional var useModcharts:Bool;
	@:optional var meta:SongMeta;
}

typedef SwagSection = {
	var sectionNotes:Array<Dynamic>;
	var sectionBeats:Float;
	var mustHitSection:Bool;
	@:optional var altAnim:Bool;
	@:optional var gfSection:Bool;
	@:optional var playerCam:Bool;
	@:optional var opponentCam:Bool;
	@:optional var gfCam:Bool;
	@:optional var cameraFocus:String;
	@:optional var bpm:Float;
	@:optional var changeBPM:Bool;
}

class Song 
{
	public var song:String;
	public var notes:Array<SwagSection>;
	public var events:Array<Dynamic>;
	public var bpm:Float;
	public var needsVoices:Bool = true;
	public var arrowSkin:String;
	public var splashSkin:String;
	public var variation:String;
	public var songVariation:String;
	public var enableSongScripts:Bool = true;
	public var useModcharts:Bool = true;
	public var artist:String;
	public var charter:String;
	public var speed:Float = 1;
	public var stage:String;
	public var player:String = 'bf';
	public var girlfriend:String = 'bf-opponent';
	public var opponent:String = 'gf';
	public var noteStyle:String = 'funkin';
	public var pauseSong:String = 'pauseMenu/breakfast';
	public var format:String = 'Pico Engine Chart';
	public var formatChart:String = 'Pico Engine Chart';
	public var generatedBy:String = 'Friday Night Funkin\' Pico Engine - v${MainMenuState.picoEngineVersion}';

	public static inline var FORMAT_PICO_ENGINE:String = 'Pico Engine Chart';
	public static inline var FORMAT_PICO_ENGINE_V2:String = 'Pico Engine Chart v2';
	public static inline var FORMAT_PSYCH_V1:String = 'Psych Engine v1.0';
	public static inline var FORMAT_UNKNOWN:String = 'Unknown';

	public static function convert(songJson:Dynamic) // Convert old charts to Pico Engine v2.0 format
	{
		// Legacy player1/player2/gfVersion → player/opponent/girlfriend
		if((songJson.player == null || songJson.player.length < 1) && Reflect.hasField(songJson, 'player1'))
			songJson.player = Reflect.field(songJson, 'player1');
		if((songJson.opponent == null || songJson.opponent.length < 1) && Reflect.hasField(songJson, 'player2'))
			songJson.opponent = Reflect.field(songJson, 'player2');
		if((songJson.girlfriend == null || songJson.girlfriend.length < 1) && Reflect.hasField(songJson, 'gfVersion'))
			songJson.girlfriend = Reflect.field(songJson, 'gfVersion');
		else if((songJson.girlfriend == null || songJson.girlfriend.length < 1) && Reflect.hasField(songJson, 'player3'))
			songJson.girlfriend = Reflect.field(songJson, 'player3');

		if(songJson.events == null)
		{
			songJson.events = [];
			if(songJson.notes != null)
			for (secNum in 0...songJson.notes.length)
			{
				var sec:SwagSection = songJson.notes[secNum];
				if(sec == null || sec.sectionNotes == null) continue;

				var i:Int = 0;
				var notes:Array<Dynamic> = sec.sectionNotes;
				var len:Int = notes.length;
				while(i < len)
				{
					var note:Array<Dynamic> = notes[i];
					if(note[1] < 0)
					{
						songJson.events.push([note[0], [[note[2], note[3], note[4]]]]);
						notes.remove(note);
						len = notes.length;
					}
					else i++;
				}
			}
		}

		var sectionsData:Array<SwagSection> = songJson.notes;
		if(sectionsData == null) return;

		for (section in sectionsData)
		{
			if(section == null) continue;
			var beats:Null<Float> = cast section.sectionBeats;
			if (beats == null || Math.isNaN(beats))
			{
				section.sectionBeats = 4;
				if(Reflect.hasField(section, 'lengthInSteps')) Reflect.deleteField(section, 'lengthInSteps');
			}

			if(section.sectionNotes != null)
			for (note in section.sectionNotes)
			{
				if(note == null || !Std.isOfType(note, Array)) continue;
				var noteArr:Array<Dynamic> = cast note;
				if(noteArr.length < 2) continue;
				var gottaHitNote:Bool = (noteArr[1] < 4) ? section.mustHitSection : !section.mustHitSection;
				noteArr[1] = (Std.int(noteArr[1]) % 4) + (gottaHitNote ? 0 : 4);

				if(noteArr.length > 3 && noteArr[3] != null && !Std.isOfType(noteArr[3], String))
				{
					try {
						var idx:Int = Std.int(noteArr[3]);
						if(Note.defaultNoteTypes != null && idx >= 0 && idx < Note.defaultNoteTypes.length)
							noteArr[3] = Note.defaultNoteTypes[idx];
					} catch(e:Dynamic) {}
				}
			}
		}
	}

	public static var chartPath:String;
	public static var loadedSongName:String;
	public static var notestyleListPath:String = 'data/notestyles-list.txt';
	public static var picoCustomNotesPath:String = 'game/custom-notes';

	public static function noteStyleList():Array<String>
	{
		var list:Array<String> = [];
		for (style in Mods.mergeAllTextsNamed(notestyleListPath))
			addNoteStyleToList(list, style);
		#if sys
		addPicoCustomNoteStylesToList(list);
		#end
		return list;
	}

	#if sys
	static function addPicoCustomNoteStylesToList(list:Array<String>)
	{
		var picoCustomNotes:String = Paths.getPicoFunkinFolder(picoCustomNotesPath);
		if(sys.FileSystem.exists(picoCustomNotes))
		{
			var listedStyles:Array<String> = [];
			var picoListPath:String = Paths.getPicoFunkinFolder('$picoCustomNotesPath/list.txt');
			if(sys.FileSystem.exists(picoListPath))
			{
				for (style in sys.io.File.getContent(picoListPath).split('\n'))
				{
					style = style.trim();
					if(style.length > 0 && sys.FileSystem.exists(Paths.getPicoFunkinFolder('$picoCustomNotesPath/$style.json')))
					{
						addNoteStyleToList(list, style);
						listedStyles.push(style);
					}
				}
			}

			for (file in sys.FileSystem.readDirectory(picoCustomNotes))
			{
				if(file.endsWith('.json'))
				{
					var style:String = file.substr(0, file.length - '.json'.length);
					if(!listedStyles.contains(style))
						addNoteStyleToList(list, style);
				}
			}
		}
	}
	#end

	static function addNoteStyleToList(list:Array<String>, value:String)
	{
		var style:String = cleanNoteStyleName(value);
		if(style.length > 0 && style != 'psych' && !list.contains(style))
			list.push(style);
	}

	public static function cleanNoteStyleName(value:String):String
	{
		if(value == null) return '';

		// Chart noteStyle always maps to data/notestyles (not pico_assets)
		var skin:String = Note.normalizeSongNoteStyleName(value);
		var styleKey:String = Note.noteStyleKey(skin);
		return styleKey.length > 0 ? styleKey : '';
	}

	public static function resolveSectionCamFocus(section:Dynamic):String
	{
		if(section == null) return 'player';
		if(Reflect.field(section, 'playerCam') == true) return 'player';
		if(Reflect.field(section, 'opponentCam') == true) return 'opponent';
		if(Reflect.field(section, 'gfCam') == true) return 'gf';

		var raw:Dynamic = Reflect.field(section, 'cameraFocus');
		if(raw != null)
		{
			var focus:String = Std.string(raw).trim().toLowerCase();
			if(focus == 'player' || focus == 'bf' || focus == 'boyfriend') return 'player';
			if(focus == 'opponent' || focus == 'dad' || focus == 'enemy') return 'opponent';
			if(focus == 'gf' || focus == 'girlfriend' || focus == 'gfcamera') return 'gf';
		}

		if(Reflect.field(section, 'gfSection') == true) return 'gf';
		return Reflect.field(section, 'mustHitSection') == false ? 'opponent' : 'player';
	}

	static function applySectionCamFields(out:SwagSection, section:Dynamic):Void
	{
		var focus:String = resolveSectionCamFocus(section);
		out.cameraFocus = focus;
		out.playerCam = focus == 'player';
		out.opponentCam = focus == 'opponent';
		out.gfCam = focus == 'gf';
		out.mustHitSection = focus == 'player';
		out.gfSection = focus == 'gf';
	}

	/** Clean song id: strips path, .json and difficulty suffix.
	 *  "/tutorial-hard.json" -> "tutorial", "tutorial-hard" -> "tutorial". */
	public static function cleanSongId(value:String):String
	{
		if(value == null) return '';
		var v:String = value.trim().replace('\\', '/');
		var slash:Int = v.lastIndexOf('/');
		if(slash >= 0) v = v.substr(slash + 1);
		if(v.toLowerCase().endsWith('.json')) v = v.substr(0, v.length - 5);
		v = Paths.formatToSongPath(v);
		for(diff in ['-easy', '-normal', '-hard', '-erect', '-nightmare'])
			if(v.endsWith(diff) && v.length > diff.length)
				v = v.substr(0, v.length - diff.length);
		return v;
	}

	public static function loadFromJson(jsonInput:String, ?folder:String):SwagSong
	{
		if(folder == null) folder = jsonInput;
		PlayState.SONG = getChart(jsonInput, folder);
		loadedSongName = cleanSongId(folder);
		chartPath = _lastPath;
		#if windows
		chartPath = chartPath.replace('/', '\\');
		#end
		StageData.loadDirectory(PlayState.SONG);
		return PlayState.SONG;
	}

	static var _lastPath:String;
	public static function getChart(jsonInput:String, ?folder:String):SwagSong
	{
		if(jsonInput == null || jsonInput.trim().length < 1)
			return null;
		if(folder == null || folder.trim().length < 1) folder = jsonInput;
		var rawData:String = null;

		var formattedFolder:String = Paths.formatToSongPath(folder);
		var formattedSong:String = Paths.formatToSongPath(jsonInput);
		_lastPath = resolveChartPath(formattedFolder, formattedSong);

		#if (MODS_ALLOWED && sys)
		if(FileSystem.exists(_lastPath))
			rawData = File.getContent(_lastPath);
		else
		#end
		{
			try
			{
				rawData = Assets.getText(_lastPath);
			}
			catch (e:Dynamic)
			{
				rawData = null;
			}
		}
		var song:SwagSong = rawData != null ? parseJSON(rawData, formattedFolder) : null;
		if (song != null)
		{
			// Chart file may be tutorial-hard.json; song id is the folder.
			var cleanFolder:String = cleanSongId(formattedFolder);
			if(cleanFolder.length > 0)
			{
				song.songFileName = cleanFolder;
				if(song.song == null || cleanSongId(song.song) == cleanFolder)
					song.song = cleanFolder;
			}
			applySongMeta(song, formattedFolder);
			// Chart root wins; legacy metadata filled gaps above; defaults last
			if(song.player == null || song.player.length < 1) song.player = 'bf';
			if(song.opponent == null || song.opponent.length < 1) song.opponent = 'dad';
			if(song.girlfriend == null || song.girlfriend.length < 1) song.girlfriend = 'gf';
			if(song.stage == null || song.stage.length < 1) song.stage = 'stage';
			if(song.noteStyle == null || song.noteStyle.length < 1) song.noteStyle = 'funkin';
			loadExternalEvents(song, formattedFolder);
		}
		return song;
	}
	public static function applySongMeta(song:SwagSong, songFolder:String, ?extraFreeplay:Bool = false, ?variation:String = null):Void
	{
		if (song == null || songFolder == null) return;
		try
		{
			var isExtra:Bool = extraFreeplay;
			try
			{
				if (!isExtra && Reflect.field(song, 'extraFreeplay') == true)
					isExtra = true;
			}
			catch (e:Dynamic) {}

			var variationKey:String = variation;
			if (variationKey == null || variationKey.trim().length < 1)
			{
				try
				{
					if (song.songVariation != null && Std.string(song.songVariation).trim().length > 0)
						variationKey = Std.string(song.songVariation);
					else if (song.variation != null && Std.string(song.variation).trim().length > 0)
						variationKey = Std.string(song.variation);
				}
				catch (e:Dynamic) {}
			}

			// Chart filename: dad-battle-pico-normal.json → variation "pico"
			// Pattern: <songFileName>-<variation>-<difficulty>.json
			if (variationKey == null || variationKey.trim().length < 1)
			{
				try
				{
					var chartFile:String = Paths.formatToSongPath(Song.chartPath != null ? Song.chartPath : '');
					var base:String = Paths.formatToSongPath(songFolder);
					var slash:Int = chartFile.lastIndexOf('/');
					var name:String = slash >= 0 ? chartFile.substr(slash + 1) : chartFile;
					if (StringTools.endsWith(name, '.json'))
						name = name.substr(0, name.length - 5);
					if (StringTools.startsWith(name, base + '-'))
					{
						var rest:String = name.substr(base.length + 1); // pico-normal | pico-hard | pico
						var parts:Array<String> = rest.split('-');
						if (parts.length >= 2)
						{
							// last token may be difficulty (easy/normal/hard/…)
							var last:String = parts[parts.length - 1];
							var knownDiffs:Array<String> = ['easy', 'normal', 'hard', 'erect', 'nightmare'];
							var lastIsDiff:Bool = knownDiffs.indexOf(last) >= 0;
							if (lastIsDiff)
								variationKey = parts.slice(0, parts.length - 1).join('-');
							else
								variationKey = rest;
						}
						else
							variationKey = rest;
					}
				}
				catch (e:Dynamic) {}
			}

			var meta = SongMeta.load(songFolder, null, isExtra, variationKey);
			if (meta == null) return;
			SongMeta.applyToSong(song, meta, false);
			// Ensure active variation is stored on the chart for suffix lookups
			if (variationKey != null && variationKey.trim().length > 0)
			{
				if (song.songVariation == null || Std.string(song.songVariation).trim().length < 1)
					song.songVariation = variationKey;
				if (song.variation == null || Std.string(song.variation).trim().length < 1)
					song.variation = variationKey;
			}
			// Keep meta on the song so PlayState.SONG.meta.player etc. work
			Reflect.setField(song, 'meta', meta);
			try Paths.applyAudioSuffixesFromSong(song) catch (e:Dynamic) {}
			trace('[SongMeta] Applied ' + meta.loadedFormat + ' from ' + meta.loadedPath);
			try
			{
				var check = AntiPiracy.checkCurrentMod();
				if(!check.ok)
					trace('[Song] AntiPiracy pending: ' + check.reason + ' (mod=' + check.mod + ')');
			}
			catch(e:Dynamic) {}
		}
		catch (e:Dynamic)
		{
			trace('[SongMeta] Failed for ' + songFolder + ': ' + e);
		}
	}

	/** Prefer songs/<folder>/chart/<file>.json, then charts/, then legacy data/songs/... */
	static function resolveChartPath(songFolder:String, chartFile:String):String
	{
		var key:String = songFolder + '/' + chartFile;
		var primary:String = Paths.chartJson(key);
		if (chartFileExists(primary))
			return primary;

		// Older Pico layout: songs/<folder>/chart/<file>.json
		try
		{
			var chartsFolder:String = Paths.chartJsonChartsFolder(key);
			if (chartFileExists(chartsFolder))
				return chartsFolder;
		}
		catch (e:Dynamic) {}

		var legacy:String = Paths.chartJsonLegacy(key);
		if (chartFileExists(legacy))
			return legacy;

		return primary;
	}

	static function chartFileExists(path:String):Bool
	{
		if (path == null || path.length < 1)
			return false;
		#if (MODS_ALLOWED && sys)
		if (FileSystem.exists(path))
			return true;
		#end
		try
		{
			return Assets.exists(path);
		}
		catch (e:Dynamic)
		{
			return false;
		}
	}

	/** UI name: displayName → song → fallback */
	public static function getDisplayName(?songData:SwagSong = null, ?fallback:String = null):String
	{
		if(songData != null)
		{
			if(songData.displayName != null && Std.string(songData.displayName).trim().length > 0)
				return Std.string(songData.displayName).trim();
			if(songData.song != null && Std.string(songData.song).trim().length > 0)
				return Std.string(songData.song).trim();
		}
		if(fallback != null && fallback.trim().length > 0)
			return fallback.trim();
		if(loadedSongName != null && loadedSongName.trim().length > 0)
			return loadedSongName.trim();
		return '';
	}

	public static function parseJSON(rawData:String, ?nameForError:String = null, ?convertTo:String = 'psych_v1'):SwagSong
	{
		if(rawData == null || rawData.trim().length < 1) return null;
		var parsed:Dynamic = null;
		try { parsed = Json.parse(rawData); } catch(e:Dynamic) {
			trace('[Song] JSON parse failed' + (nameForError != null ? ' ($nameForError)' : '') + ': ' + e);
			return null;
		}
		if(parsed == null) return null;

		// Pico chart: new root format (chart_notes) or chartSong_Data/song_Data (legacy)
		if(parsed != null && (Reflect.hasField(parsed, 'chart_notes') || Reflect.hasField(parsed, 'chartSong_Data') || Reflect.hasField(parsed, 'song_Data')))
			parsed = convertSongDataV2ToSwag(parsed, nameForError);

		var songJson:SwagSong = cast parsed;
		if(Reflect.hasField(songJson, 'song'))
		{
			var subSong:Dynamic = Reflect.field(songJson, 'song');
			// Only unwrap if nested object (legacy Psych { "song": { ... } }), not a string song name
			if(subSong != null && Type.typeof(subSong) == TObject)
				songJson = cast subSong;
		}

		normalizeChartInfo(songJson);
		if(convertTo != null && convertTo.length > 0)
		{
			var fmt:String = chartFormatKey(songJson);

			switch(convertTo)
			{
				case 'psych_v1':
					if(!isPsychV1CompatibleFormat(fmt)) //Convert to Psych Engine v1.0 format
					{
						trace('converting chart $nameForError with format ${chartFormatDisplayName(fmt)} to ${FORMAT_PSYCH_V1} format...');
						songJson.format = 'pico_engine_chart';
						songJson.formatChart = FORMAT_PICO_ENGINE;
						songJson.generatedBy = defaultGeneratedBy();
						convert(songJson);
					}
			}
		}
		normalizeChartInfo(songJson);

		// Legacy charts only: arrowSkin → noteStyle (noteStyle owns notes + splashes)
		if(songJson.noteStyle == null || Std.string(songJson.noteStyle).trim().length < 1)
		{
			if(songJson.arrowSkin != null && Std.string(songJson.arrowSkin).trim().length > 0)
				songJson.noteStyle = songJson.arrowSkin;
		}

		if(songJson.noteStyle != null)
			songJson.noteStyle = cleanNoteStyleName(songJson.noteStyle);

		// Deprecated fields cleared — noteStyle controls notes/strums/splashes/UI
		songJson.arrowSkin = null;
		songJson.splashSkin = null;

		if(songJson.songVariation == null && songJson.variation != null)
			songJson.songVariation = songJson.variation;
		if(songJson.variation == null && songJson.songVariation != null)
			songJson.variation = songJson.songVariation;

		if(songJson.enableSongScripts == null)
			songJson.enableSongScripts = true;
		if(songJson.useModcharts == null)
			songJson.useModcharts = true;

		return songJson;
	}

	static function normalizeChartInfo(songJson:SwagSong):Void
	{
		if(songJson == null) return;

		var formatKey:String = chartFormatKey(songJson);
		if(formatKey == 'unknown' || formatKey.length < 1)
			formatKey = 'psych_v1';

		if(songJson.formatChart == null || songJson.formatChart.trim().length < 1)
			songJson.formatChart = chartFormatDisplayName(formatKey);
		else
			songJson.formatChart = chartFormatDisplayName(songJson.formatChart);

		if(songJson.format == null || songJson.format.trim().length < 1)
			songJson.format = chartFormatLegacyKey(songJson.formatChart);

		if(songJson.generatedBy == null || songJson.generatedBy.trim().length < 1)
			songJson.generatedBy = defaultGeneratedBy();
	}

	static function chartFormatKey(songJson:SwagSong):String
	{
		var value:String = null;
		if(songJson != null)
		{
			if(songJson.formatChart != null && songJson.formatChart.trim().length > 0)
				value = songJson.formatChart;
			else value = songJson.format;
		}
		if(value == null) return 'unknown';
		return value.trim().toLowerCase().replace(' ', '_').replace('-', '_');
	}

	static function isPsychV1CompatibleFormat(formatKey:String):Bool
	{
		return formatKey.startsWith('psych_v1')
			|| formatKey == 'psych_engine_v1.0'
			|| formatKey == 'psych_engine_v1'
			|| formatKey == 'pico_engine_chart'
			|| formatKey == 'pico_engine_chart_v2'
			|| formatKey.startsWith('pico_engine_chart_v');
	}

	static function chartFormatDisplayName(formatValue:String):String
	{
		var key:String = formatValue == null ? 'unknown' : formatValue.trim().toLowerCase().replace(' ', '_').replace('-', '_');
		if(key.startsWith('psych_v1') || key == 'psych_engine_v1.0' || key == 'psych_engine_v1')
			return FORMAT_PSYCH_V1;
		if(key == 'pico_engine_chart_v2' || key.startsWith('pico_engine_chart_v2'))
			return FORMAT_PICO_ENGINE_V2;
		if(key == 'pico_engine_chart' || key == 'pico_engine')
			return FORMAT_PICO_ENGINE;
		if(key == 'unknown' || key.length < 1)
			return FORMAT_UNKNOWN;
		return formatValue;
	}

	static function chartFormatLegacyKey(formatValue:String):String
	{
		var display:String = chartFormatDisplayName(formatValue);
		return switch(display)
		{
			case FORMAT_PICO_ENGINE: 'pico_engine_chart';
			case FORMAT_PSYCH_V1: 'psych_v1';
			default: 'unknown';
		}
	}

	public static function defaultGeneratedBy():String
		return 'Friday Night Funkin\' Pico Engine - v${MainMenuState.picoEngineVersion}';

	/** Chart JSON root key: generatedChartBy */
	public static inline function defaultGeneratedChartBy():String
		return defaultGeneratedBy();

	/**
	 * Convert Pico Engine Chart v2 (song_Data) → runtime SwagSong.
	 *
	 * songFileName = folder id (assets/songs/<songFileName>/)
	 *   song/  charts/  metadata.json  events.json  events-global.json
	 * displayName  = label in Story Mode, Freeplay, PauseState
	 * legacy chart key "songName" still accepted
	 *
	 * scrollSpeed / songBPM on chart root (not meta)
	 * song_Data.chart_notes  → notes (sections)
	 * song_Data.chart_events → events (Psych event array format)
	 * song_Data.chart_notetypes → optional list of note-type names used (metadata only)
	 */
	static function strOrNull(v:Dynamic):String
	{
		if(v == null) return null;
		var s:String = Std.string(v).trim();
		return s.length > 0 ? s : null;
	}

	public static function convertSongDataV2ToSwag(root:Dynamic, ?nameForError:String = null):SwagSong
	{
		// Prefer new chartSong_Data; fall back to legacy song_Data
		var data:Dynamic = Reflect.field(root, 'chartSong_Data');
		if(data == null) data = Reflect.field(root, 'song_Data');
		if(data == null) data = root; // new format: everything on chart root

		var song:SwagSong = cast {};
		song.format = 'pico_engine_chart_v2';
		song.formatChart = FORMAT_PICO_ENGINE_V2;
		if(Reflect.hasField(root, 'generatedChartBy') && root.generatedChartBy != null)
			song.generatedBy = Std.string(root.generatedChartBy);
		else if(Reflect.hasField(root, 'generatedBy') && root.generatedBy != null)
			song.generatedBy = Std.string(root.generatedBy);
		else
			song.generatedBy = defaultGeneratedBy();

		// Chart-level needsVoices (not meta)
		if(Reflect.hasField(root, 'needsVoices'))
			song.needsVoices = root.needsVoices != false;
		else
			song.needsVoices = true;

		// songFileName = folder under assets/songs/<id>/
		var songFileName:String = '';
		if(Reflect.hasField(root, 'songFileName') && root.songFileName != null)
			songFileName = Std.string(root.songFileName).trim();
		else if(Reflect.hasField(root, 'songName') && root.songName != null)
			songFileName = Std.string(root.songName).trim();
		else if(Reflect.hasField(root, 'song') && root.song != null && Type.typeof(root.song) != TObject)
			songFileName = Std.string(root.song).trim();
		if(songFileName.length < 1 && nameForError != null)
			songFileName = cleanSongId(nameForError);
		songFileName = cleanSongId(songFileName);
		song.song = songFileName;
		song.songFileName = songFileName;

		if(Reflect.hasField(root, 'displayName') && root.displayName != null)
			song.displayName = Std.string(root.displayName).trim();

		// Chart owns scroll speed + BPM (not meta)
		// JSON: "scrollSpeed" / "songBPM" (also accept root-level on chart file)
		var speedRaw:Dynamic = Reflect.field(root, 'scroll-speed');
		if(speedRaw == null) speedRaw = Reflect.field(data, 'scrollSpeed');
		if(speedRaw == null) speedRaw = Reflect.field(data, 'speed');
		if(speedRaw == null) speedRaw = Reflect.field(root, 'scrollSpeed');
		if(speedRaw == null) speedRaw = Reflect.field(root, 'speed');
		song.speed = parseScrollSpeed(speedRaw);

		var bpmRaw:Dynamic = Reflect.field(root, 'BPM');
		if(bpmRaw == null) bpmRaw = Reflect.field(data, 'songBPM');
		if(bpmRaw == null) bpmRaw = Reflect.field(data, 'bpm');
		if(bpmRaw == null) bpmRaw = Reflect.field(root, 'songBPM');
		if(bpmRaw == null) bpmRaw = Reflect.field(root, 'bpm');
		if(bpmRaw != null)
		{
			var bpmVal:Float = Std.parseFloat(Std.string(bpmRaw));
			if(!Math.isNaN(bpmVal) && bpmVal > 0)
				song.bpm = bpmVal;
		}
		else
			song.bpm = 100;

		// Characters/stage/noteStyle live on chart root now
		// (metadata meta_characters is only a legacy fallback, applied later)
		for(pair in [['player','player'], ['girlfriend','girlfriend'], ['opponent','opponent'], ['stage','stage'], ['noteStyle','noteStyle']])
		{
			var v:Dynamic = Reflect.field(root, pair[0]);
			if(v == null && data != root) v = Reflect.field(data, pair[0]);
			if(v != null && Std.string(v).trim().length > 0)
				Reflect.setField(song, pair[1], Std.string(v).trim());
		}
		if(song.player == null) song.player = strOrNull(Reflect.field(root, 'player1'));
		if(song.opponent == null) song.opponent = strOrNull(Reflect.field(root, 'player2'));
		if(song.girlfriend == null) song.girlfriend = strOrNull(Reflect.field(root, 'gfVersion'));

		// Sections: chart_notes (new root), note_data, or chartSong_Data as array
		song.notes = [];
		var chartNotes:Dynamic = Reflect.field(root, 'chart_notes');
		if(chartNotes == null) chartNotes = Reflect.field(data, 'note_data');
		if(chartNotes == null) chartNotes = Reflect.field(data, 'chart_notes');
		// Some saves store sections directly under chartSong_Data (array)
		if(chartNotes == null && Std.isOfType(data, Array))
			chartNotes = data;
		if(chartNotes != null && Std.isOfType(chartNotes, Array))
		{
			var sections:Array<Dynamic> = cast chartNotes;
			for (sec in sections)
			{
				if(sec == null) continue;
				var out:SwagSection = {
					sectionNotes: [],
					sectionBeats: 4,
					mustHitSection: true
				};
				if(Reflect.hasField(sec, 'sectionBeats') && sec.sectionBeats != null)
				{
					var b:Float = Std.parseFloat(Std.string(sec.sectionBeats));
					if(!Math.isNaN(b) && b > 0) out.sectionBeats = b;
				}
				// New cam flags (playerCam / opponentCam / gfCam)
				applySectionCamFields(out, sec);
				if(Reflect.hasField(sec, 'altAnim'))
					out.altAnim = sec.altAnim == true;
				if(Reflect.hasField(sec, 'changeBPM'))
					out.changeBPM = sec.changeBPM == true;
				if(Reflect.hasField(sec, 'bpm') && sec.bpm != null)
				{
					var sb:Float = Std.parseFloat(Std.string(sec.bpm));
					if(!Math.isNaN(sb) && sb > 0) out.bpm = sb;
				}
				if(Reflect.hasField(sec, 'sectionNotes') && Std.isOfType(sec.sectionNotes, Array))
					out.sectionNotes = cast sec.sectionNotes;
				song.notes.push(out);
			}
		}

		// Events: chartEvents / chart_events — normalized to Psych [time, [[name,v1,v2]]]
		song.events = normalizeChartEvents(Reflect.field(data, 'chartEvents'));
		if(song.events.length < 1)
			song.events = normalizeChartEvents(Reflect.field(data, 'chart_events'));
		if(song.events.length < 1 && Reflect.hasField(root, 'chartEvents'))
			song.events = normalizeChartEvents(Reflect.field(root, 'chartEvents'));

		// Optional note-type list
		var nt:Dynamic = Reflect.field(data, 'chartNoteTypes');
		if(nt == null) nt = Reflect.field(data, 'chart_notetypes');
		if(nt != null)
			Reflect.setField(song, 'chart_notetypes', nt);

		if(song.events == null) song.events = [];
		if(song.notes == null) song.notes = [];
		if(Math.isNaN(song.bpm) || song.bpm <= 0) song.bpm = 100;
		if(Math.isNaN(song.offset)) song.offset = 0;
		// player/girlfriend/opponent/stage defaults are applied AFTER metadata
		// fallback in getChart(), so legacy meta_characters still works.

		trace('[Song] Loaded Pico chart' + (nameForError != null ? ' ($nameForError)' : '') +
			' song=' + song.song + ' sections=' + song.notes.length + ' events=' + song.events.length);
		return song;
	}


	/**
	 * Normalize chartEvents to Psych runtime form: [time, [[name, value1, value2], ...]]
	 *
	 * Accepted input forms:
	 *   1) Psych:   [time, [[name, v1, v2], ...]]
	 *   2) New flat:[time, [name, v1, v2]]
	 *   3) Nested group: [[time, [name,v1,v2]], ...]  (unwrap one level)
	 *   4) Object:  {t/strumTime, event/name, value1, value2}
	 */
	public static function normalizeChartEvents(raw:Dynamic):Array<Dynamic>
	{
		var out:Array<Dynamic> = [];
		if(raw == null || !Std.isOfType(raw, Array)) return out;

		var list:Array<Dynamic> = cast raw;
		// Unwrap accidental extra nesting: [[[time, data]]] → [[time, data]]
		if(list.length == 1 && Std.isOfType(list[0], Array))
		{
			var first:Array<Dynamic> = cast list[0];
			if(first.length > 0 && Std.isOfType(first[0], Array))
			{
				var inner0:Array<Dynamic> = cast first[0];
				// if inner0[0] is number → this is already [[time, ...], ...]
				// if inner0[0] is array → one more wrap
				if(inner0.length > 0 && Std.isOfType(inner0[0], Array))
					list = first;
			}
		}

		for (ev in list)
		{
			if(ev == null) continue;

			if(Std.isOfType(ev, Array))
			{
				var arr:Array<Dynamic> = cast ev;
				if(arr.length < 1) continue;

				// Extra wrap: [[time, payload]] → [time, payload]
				if(arr.length == 1 && Std.isOfType(arr[0], Array))
				{
					var only:Array<Dynamic> = cast arr[0];
					if(only.length >= 2 && (Std.isOfType(only[0], Float) || Std.isOfType(only[0], Int)))
						arr = only;
				}

				var t:Float = Std.parseFloat(Std.string(arr[0]));
				if(Math.isNaN(t)) t = 0;

				if(arr.length < 2)
				{
					out.push([t, []]);
					continue;
				}

				var payload:Dynamic = arr[1];
				var eventList:Array<Dynamic> = [];

				if(Std.isOfType(payload, Array))
				{
					var p:Array<Dynamic> = cast payload;
					if(p.length > 0 && Std.isOfType(p[0], Array))
					{
						// Psych: [[name,v1,v2], ...]
						for (sub in p)
						{
							if(sub == null) continue;
							eventList.push(normalizeEventTriple(sub));
						}
					}
					else
					{
						// Flat: [name, v1, v2]  (or ["Event Name", name, v1, v2] with leading label)
						eventList.push(normalizeEventTriple(p));
					}
				}
				else if(payload != null)
				{
					eventList.push([Std.string(payload), '', '']);
				}
				out.push([t, eventList]);
				continue;
			}

			// Object form
			var t2:Float = 0;
			if(Reflect.hasField(ev, 't')) t2 = Std.parseFloat(Std.string(Reflect.field(ev, 't')));
			else if(Reflect.hasField(ev, 'strumTime')) t2 = Std.parseFloat(Std.string(Reflect.field(ev, 'strumTime')));
			else if(Reflect.hasField(ev, 'position')) t2 = Std.parseFloat(Std.string(Reflect.field(ev, 'position')));
			if(Math.isNaN(t2)) t2 = 0;
			var name:String = '';
			if(Reflect.hasField(ev, 'event')) name = Std.string(Reflect.field(ev, 'event'));
			else if(Reflect.hasField(ev, 'name')) name = Std.string(Reflect.field(ev, 'name'));
			var v1:String = Reflect.hasField(ev, 'value1') ? Std.string(Reflect.field(ev, 'value1')) : '';
			var v2:String = Reflect.hasField(ev, 'value2') ? Std.string(Reflect.field(ev, 'value2')) : '';
			out.push([t2, [[name, v1, v2]]]);
		}
		return out;
	}

	/** [name, v1, v2] from various lengths; skips leading "Event Name" label if present */
	static function normalizeEventTriple(raw:Dynamic):Array<Dynamic>
	{
		if(raw == null) return ['', '', ''];
		if(!Std.isOfType(raw, Array))
			return [Std.string(raw), '', ''];
		var a:Array<Dynamic> = cast raw;
		if(a.length >= 4 && Std.string(a[0]).toLowerCase().trim() == 'event name')
			return [Std.string(a[1]), Std.string(a[2]), Std.string(a[3])];
		if(a.length >= 3)
			return [Std.string(a[0]), Std.string(a[1]), Std.string(a[2])];
		if(a.length == 2)
			return [Std.string(a[0]), Std.string(a[1]), ''];
		if(a.length == 1)
			return [Std.string(a[0]), '', ''];
		return ['', '', ''];
	}

	/**
	 * Export runtime events → new chartEvents format:
	 *   [time, [name, value1, value2]]
	 * One entry per event (multi-events at same time are split).
	 */
	public static function eventsToChartFormat(events:Array<Dynamic>):Array<Dynamic>
	{
		var out:Array<Dynamic> = [];
		if(events == null) return out;
		for (ev in events)
		{
			if(ev == null || !Std.isOfType(ev, Array)) continue;
			var arr:Array<Dynamic> = cast ev;
			if(arr.length < 1) continue;
			var t:Float = Std.parseFloat(Std.string(arr[0]));
			if(Math.isNaN(t)) t = 0;
			if(arr.length < 2 || arr[1] == null)
			{
				out.push([t, ['', '', '']]);
				continue;
			}
			if(Std.isOfType(arr[1], Array))
			{
				var payload:Array<Dynamic> = cast arr[1];
				if(payload.length > 0 && Std.isOfType(payload[0], Array))
				{
					for (sub in payload)
					{
						var triple = normalizeEventTriple(sub);
						out.push([t, triple]);
					}
				}
				else
				{
					out.push([t, normalizeEventTriple(payload)]);
				}
			}
			else
			{
				out.push([t, [Std.string(arr[1]), '', '']]);
			}
		}
		return out;
	}


	/**
	 * Folder id for assets/songs/<id>/...
	 * Prefers songFileName → song → loadedSongName → fallback.
	 */
	public static function resolveSongFolder(?song:SwagSong = null, ?fallback:String = null):String
	{
		if(song != null)
		{
			try
			{
				var sf:Dynamic = Reflect.field(song, 'songFileName');
				if(sf != null && Std.string(sf).trim().length > 0)
					return cleanSongId(Std.string(sf));
			}
			catch(e:Dynamic) {}
			if(song.song != null && Std.string(song.song).trim().length > 0)
				return cleanSongId(Std.string(song.song));
		}
		if(fallback != null && fallback.trim().length > 0)
			return cleanSongId(fallback);
		if(loadedSongName != null && loadedSongName.trim().length > 0)
			return cleanSongId(loadedSongName);
		return 'unknown';
	}

	/** assets/songs/<songFileName>/events.json */
	public static function eventsJsonPath(songFolder:String):String
	{
		var folder:String = resolveSongFolder(null, songFolder);
		return Paths.getPath(folder + '/events.json', TEXT, 'songs', true);
	}

	/** assets/songs/<songFileName>/events-global.json */
	public static function globalEventsJsonPath(songFolder:String):String
	{
		var folder:String = resolveSongFolder(null, songFolder);
		return Paths.getPath(folder + '/events-global.json', TEXT, 'songs', true);
	}

	/**
	 * Load external events file into song.events.
	 * File: assets/songs/<song>/events.json
	 * Accepts { chartEvents: [...] }, { events: [...] }, or raw array.
	 * If file has events, they REPLACE chart-embedded events when chart had none,
	 * or REPLACE always when file exists (external is source of truth).
	 */
	public static function loadExternalEvents(song:SwagSong, songFolder:String):Void
	{
		if(song == null || songFolder == null) return;
		var path:String = eventsJsonPath(songFolder);
		var raw:String = null;
		#if (MODS_ALLOWED && sys)
		try
		{
			if(FileSystem.exists(path))
				raw = File.getContent(path);
		}
		catch(e:Dynamic) {}
		#end
		if(raw == null)
		{
			try
			{
				if(Assets.exists(path))
					raw = Assets.getText(path);
			}
			catch(e:Dynamic) {}
		}
		if(raw == null || raw.trim().length < 1) return;

		try
		{
			var parsed:Dynamic = Json.parse(raw);
			var list:Dynamic = null;
			if(Std.isOfType(parsed, Array))
				list = parsed;
			else if(parsed != null)
			{
				if(Reflect.hasField(parsed, 'chartEvents'))
					list = Reflect.field(parsed, 'chartEvents');
				else if(Reflect.hasField(parsed, 'events'))
					list = Reflect.field(parsed, 'events');
				else if(Reflect.hasField(parsed, 'chart_events'))
					list = Reflect.field(parsed, 'chart_events');
			}
			var normalized:Array<Dynamic> = normalizeChartEvents(list);
			if(normalized.length > 0)
			{
				song.events = normalized;
				trace('[Song] Loaded external events from ' + path + ' (' + normalized.length + ')');
			}
		}
		catch(e:Dynamic)
		{
			trace('[Song] Failed to parse events.json at ' + path + ': ' + e);
		}
	}

	/** JSON string for assets/songs/<song>/events.json (new flat chartEvents format) */
	public static function eventsToJsonString(events:Array<Dynamic>):String
	{
		var formatted:Array<Dynamic> = eventsToChartFormat(events);
		var obj:Dynamic = { chartEvents: formatted };
		return Json.stringify(obj, null, '\t');
	}


	static function parseScrollSpeed(value:Dynamic):Float
	{
		if(value == null) return 1;
		if(Std.isOfType(value, Float) || Std.isOfType(value, Int))
		{
			var n:Float = cast value;
			return (Math.isNaN(n) || n <= 0) ? 1 : n;
		}
		if(Std.isOfType(value, String))
		{
			var p:Float = Std.parseFloat(cast value);
			return (Math.isNaN(p) || p <= 0) ? 1 : p;
		}
		// { "normal": 1.5 } or { "1.5": true } malformed — take first numeric
		if(Type.typeof(value) == TObject)
		{
			for (field in Reflect.fields(value))
			{
				var fv:Dynamic = Reflect.field(value, field);
				if(Std.isOfType(fv, Float) || Std.isOfType(fv, Int))
				{
					var n:Float = cast fv;
					if(!Math.isNaN(n) && n > 0) return n;
				}
				var fromKey:Float = Std.parseFloat(field);
				if(!Math.isNaN(fromKey) && fromKey > 0) return fromKey;
			}
		}
		return 1;
	}

	/**
	 * Build Pico Engine Chart v2 object from runtime SwagSong (for ChartingState save).
	 * Section order: playerCam, opponentCam, gfCam, sectionBeats, sectionNotes
	 * No mustHitSection / altAnim / gfSection written on save.
	 * Root order: chartSong_Data, needsVoices, scrollSpeed, songBPM, generatedChartBy
	 */
	public static function toSongDataV2(song:SwagSong):Dynamic
	{
		if(song == null) return {};
		var sections:Array<Dynamic> = [];
		if(song.notes != null)
		{
			for (sec in song.notes)
			{
				if(sec == null) continue;
				var focus:String = resolveSectionCamFocus(sec);
				// Exact new section order: sectionNotes, sectionBeats, gfCam, playerCam, opponentCam
				var o:Dynamic = {};
				Reflect.setField(o, 'sectionNotes', sec.sectionNotes != null ? sec.sectionNotes : []);
				var sectionBeats:Null<Float> = Reflect.field(sec, 'sectionBeats');
				Reflect.setField(o, 'sectionBeats', (sectionBeats != null && !Math.isNaN(sectionBeats) && sectionBeats > 0) ? sectionBeats : 4);
				Reflect.setField(o, 'gfCam', focus == 'gf');
				Reflect.setField(o, 'playerCam', focus == 'player');
				Reflect.setField(o, 'opponentCam', focus == 'opponent');
				// Only when active, so BPM changes are not lost on save
				if(sec.changeBPM == true)
				{
					Reflect.setField(o, 'changeBPM', true);
					if(sec.bpm != null && !Math.isNaN(sec.bpm) && sec.bpm > 0)
						Reflect.setField(o, 'bpm', sec.bpm);
				}
				sections.push(o);
			}
		}

		var bpmOut:Float = (!Math.isNaN(song.bpm) && song.bpm > 0) ? song.bpm : 100;
		var speedOut:Float = (!Math.isNaN(song.speed) && song.speed > 0) ? song.speed : 1;
		var songNameOut:String = cleanSongId(song.songFileName != null && song.songFileName.length > 0 ? song.songFileName : (song.song != null ? song.song : ''));

		// Exact new chart root order (Lucas format)
		var root:Dynamic = {};
		Reflect.setField(root, 'player', song.player != null && song.player.length > 0 ? song.player : 'bf');
		Reflect.setField(root, 'girlfriend', song.girlfriend != null && song.girlfriend.length > 0 ? song.girlfriend : 'gf');
		Reflect.setField(root, 'opponent', song.opponent != null && song.opponent.length > 0 ? song.opponent : 'dad');
		Reflect.setField(root, 'chart_notes', sections);
		Reflect.setField(root, 'stage', song.stage != null && song.stage.length > 0 ? song.stage : 'stage');
		Reflect.setField(root, 'noteStyle', song.noteStyle != null && song.noteStyle.length > 0 ? song.noteStyle : 'funkin');
		Reflect.setField(root, 'songName', songNameOut);
		Reflect.setField(root, 'generatedChartBy', defaultGeneratedChartBy());
		Reflect.setField(root, 'needsVoices', song.needsVoices != false);
		Reflect.setField(root, 'scroll-speed', speedOut);
		Reflect.setField(root, 'BPM', bpmOut);
		return root;
	}
}
