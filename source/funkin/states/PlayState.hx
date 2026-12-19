package funkin.states;

import funkin.play.Song;
import funkin.play.components.SongMeta;
import funkin.play.data.Rating;
import funkin.play.components.Highscore;
import funkin.play.data.Difficulty;
import funkin.play.data.Rank;
import funkin.states.stages.StageData;

import funkin.data.WeekData;
import funkin.data.PreloadData;
import funkin.data.objects.Bar;
import funkin.data.objects.HealthIcon;
import funkin.data.dialogue.DialogueBoxPsych;
import funkin.data.cutscenes.VideoSprite;
import funkin.data.cutscenes.CutsceneHandler;
import funkin.data.shaders.ErrorHandledShader;
import funkin.data.objects.CharactersData as Character;

import funkin.data.objects.game.note.NoteState as NoteData;
import funkin.data.objects.game.note.data.Note;
import funkin.data.objects.game.note.data.NoteSplash;
import funkin.data.objects.game.note.data.NoteHoldCover;
import funkin.data.objects.game.note.data.Note.EventNote;
import funkin.data.objects.game.note.config.StrumNote;
import funkin.data.objects.game.note.config.ExtraStrumlineData;
import funkin.data.objects.game.note.config.NoteTypesConfig;

import funkin.states.PauseMenuState;
import funkin.states.GameOverState;
import funkin.states.editors.data.ChartingState;
import funkin.states.editors.data.StageEditorState;
import funkin.states.editors.data.CharacterEditorState;
import funkin.states.menus.MainMenuState;
import funkin.states.menus.data.FreeplayMenuState;

import funkin.states.stages.components.objects.*;

import funkin.utils.engines.pico.AntiPiracy;
import funkin.utils.engines.pico.stages.StagesPicoEnigne;
import lucas.vslice.stages.StagesVslice;

import haxe.Json;
import flixel.FlxSprite;
import flixel.util.FlxDestroyUtil;
import lime.utils.Assets;
import openfl.utils.Assets as OpenFlAssets;
import openfl.events.KeyboardEvent;

#if (mobile || TOUCH_CONTROLS_ALLOWED)
import lucas.mobile.backend.MobileData;
import lucas.mobile.backend.MobileData.ExtraActions;
import lucas.mobile.input.MobileInputID;
import lucas.mobile.objects.Hitbox;
import lucas.mobile.objects.TouchPad;
import lucas.mobile.objects.TouchButton;
import lucas.mobile.objects.MobileControls;
#end


#if !flash
import openfl.filters.ShaderFilter;
#end

#if LUA_ALLOWED
import funkin.modding.scripting.LuaProgramming;
import funkin.modding.scripting.psychlua.*;
#else
import funkin.modding.scripting.psychlua.LuaUtils;
#end

#if HSCRIPT_ALLOWED
import funkin.modding.scripting.HScriptProgramming;
#end

#if HSCRIPT_ALLOWED
import funkin.modding.scripting.HScriptProgramming.HScriptInfos;
import crowplexus.iris.Iris;
import crowplexus.hscript.Expr.Error as IrisError;
import crowplexus.hscript.Printer;
#end

class PlayState extends MusicBeatState
{
	public static var STRUM_X = 42;
	public static var STRUM_X_MIDDLESCROLL = -278;

	private var isCameraOnForcedPos:Bool = false;
	public var boyfriendMap:Map<String, Character> = new Map<String, Character>();
	public var dadMap:Map<String, Character> = new Map<String, Character>();
	public var gfMap:Map<String, Character> = new Map<String, Character>();

	#if HSCRIPT_ALLOWED
	public var hscriptArray:Array<HScriptProgramming> = [];
	#end

	var modchartXmls:Array<Xml> = [];
	var modchartXmlPaths:Array<String> = [];

	public var BF_X:Float = 770;
	public var BF_Y:Float = 100;

	public var DAD_X:Float = 100;
	public var DAD_Y:Float = 100;

	public var GF_X:Float = 400;
	public var GF_Y:Float = 130;

	public var songSpeedTween:FlxTween;
	public var songSpeed(default, set):Float = 1;
	public var songSpeedType:String = "multiplicative";
	public var noteKillOffset:Float = 350;

	public var playbackRate(default, set):Float = 1;

	public var boyfriendGroup:FlxSpriteGroup;
	public var dadGroup:FlxSpriteGroup;
	public var gfGroup:FlxSpriteGroup;
	public var stageObjects:Map<String, FlxSprite> = [];
	public static var curStage:String = '';
	public static var stageUI(default, set):String = "normal";
	public static var uiPrefix:String = "";
	public static var uiPostfix:String = "";
	/** Change Rating Skin event */
	public var ratingSkinDirectory:String = "";
	public var ratingSkinSuffix:String = "";
	public static var isPixelStage(get, never):Bool;

	@:noCompletion
	static function set_stageUI(value:String):String
	{
		uiPrefix = uiPostfix = "";
		if (value != "normal")
		{
			uiPrefix = value.split("-pixel")[0].trim();
			if (value == "pixel" || value.endsWith("-pixel")) uiPostfix = "-pixel";
		}
		return stageUI = value;
	}

	@:noCompletion
	static function get_isPixelStage():Bool
		return stageUI == "pixel" || stageUI.endsWith("-pixel");

	public static var SONG:SwagSong = null;
	public static var isStoryMode:Bool = false;
	public static var storyWeek:Int = 0;
	public static var storyPlaylist:Array<String> = [];
	/** Codename-style per-song variation for the current Story Mode week, keyed by formatted song name. */
	public static var storyVariations:Map<String, String> = new Map<String, String>();
	public static var storyHiddenSongs:Array<String> = [];
	public static var storyDifficulty:Int = 1;

	public static function loadWeekDifficultiesForCurrentMode(?week:WeekData = null):Void
	{
		if(week == null) week = WeekData.getCurrentWeek();
		Difficulty.loadFromWeek(week, !isStoryMode);

		if(storyDifficulty < 0) storyDifficulty = 0;
		if(Difficulty.list.length > 0 && storyDifficulty >= Difficulty.list.length)
			storyDifficulty = Difficulty.list.length - 1;
	}

	public static function buildStoryPlaylist(week:Dynamic):Array<String>
	{
		var songArray:Array<String> = [];
		storyVariations = new Map<String, String>();
		for (song in WeekData.visibleStorySongs(week))
		{
			var songName:String = WeekData.getWeekSongName(song);
			songArray.push(songName);
			var variation:String = WeekData.getWeekSongVariation(song, week);
			if(variation != null && variation.length > 0)
				storyVariations.set(Paths.formatToSongPath(songName), variation);
		}
		return songArray;
	}

	/** Variation set for a Story Mode song in the week file ('' when none/default). */
	public static function getStorySongVariation(songName:String):String
	{
		if(songName == null || storyVariations == null) return '';
		var variation:String = storyVariations.get(Paths.formatToSongPath(songName));
		if(variation == null) variation = storyVariations.get(songName);
		return variation != null ? variation : '';
	}

	public static function removeHiddenStorySongsFromPlaylist():Void
	{
		if(!isStoryMode || storyPlaylist == null || storyPlaylist.length < 1) return;

		reloadStoryHiddenSongsFromCurrentWeek();
		var hidden:Array<String> = WeekData.parseHiddenStorySongs(storyHiddenSongs);
		if(hidden.length < 1) return;

		var currentNames:Array<String> = getCurrentStorySongNames();
		var filtered:Array<String> = [];
		for (song in storyPlaylist)
		{
			if(storySongInList(song, currentNames) || !storySongInList(song, hidden))
				filtered.push(song);
		}
		storyPlaylist = filtered;
	}

	public static function reloadStoryHiddenSongsFromCurrentWeek():Void
	{
		if(!isStoryMode) return;

		var week:WeekData = WeekData.getCurrentWeek();
		if(week != null)
			storyHiddenSongs = WeekData.parseHiddenStorySongs(week.hideStorySongs);
	}

	public static function removeCurrentStorySongFromPlaylist():Void
	{
		if(storyPlaylist == null || storyPlaylist.length < 1) return;

		var currentNames:Array<String> = getCurrentStorySongNames();
		for (name in currentNames)
		{
			var index:Int = getStoryPlaylistIndex(name);
			if(index > -1)
			{
				storyPlaylist.splice(index, 1);
				return;
			}
		}

		storyPlaylist.shift();
	}

	static function getCurrentStorySongNames():Array<String>
	{
		var names:Array<String> = [];
		if(SONG != null)
			addStorySongName(names, SONG.song);
		addStorySongName(names, Song.loadedSongName);
		if(storyPlaylist != null && storyPlaylist.length > 0)
			addStorySongName(names, storyPlaylist[0]);
		return names;
	}

	static function getStoryPlaylistIndex(song:String):Int
	{
		if(song == null || storyPlaylist == null) return -1;

		for (i in 0...storyPlaylist.length)
			if(storySongMatches(storyPlaylist[i], song))
				return i;
		return -1;
	}

	static function addStorySongName(list:Array<String>, song:String):Void
	{
		if(song == null) return;

		var formattedSong:String = Paths.formatToSongPath(song);
		if(formattedSong.length < 1) return;

		for (item in list)
			if(Paths.formatToSongPath(item) == formattedSong)
				return;
		list.push(song);
	}

	static function storySongInList(song:String, list:Array<String>):Bool
	{
		for (item in list)
			if(storySongMatches(song, item))
				return true;
		return false;
	}

	static function storySongMatches(song:String, other:String):Bool
	{
		if(song == null || other == null) return false;
		return Paths.formatToSongPath(song) == Paths.formatToSongPath(other);
	}

	public static function getSongVariationName(?song:SwagSong = null):String
	{
		if(song == null) song = SONG;
		if(song == null) return '';
		// Use getSuffixName — do NOT use getChartSuffixName (strips character-named variations like "pico")
		var v:String = song.songVariation;
		if(v == null || Std.string(v).trim().length < 1)
			v = song.variation;
		return Difficulty.getSuffixName(v);
	}

	public static function getSongVariationFilePath(?song:SwagSong = null):String
	{
		return Difficulty.getVariationFilePath(getSongVariationName(song));
	}

	public static function getEffectiveSongVariationName(?song:SwagSong = null, ?difficulty:Null<Int>):String
	{
		var difficultyVariation:String = Difficulty.getDifficultyVariationName(difficulty);
		if(difficultyVariation.length > 0)
			return difficultyVariation;

		var variationName:String = getSongVariationName(song);
		if(variationName.length > 0)
			return variationName;
		return '';
	}

	public static function getSongIdWithSuffix(songId:String, ?suffix:String):String
	{
		var baseId:String = Paths.formatToSongPath(songId);
		if(suffix != null && suffix.length > 0 && !baseId.endsWith(suffix))
			return baseId + suffix;
		return baseId;
	}

	public static function getSongVariationSuffixCandidates(?song:SwagSong = null, ?difficulty:Null<Int>, ?useCurrentSongVariation:Bool = true):Array<String> {
		var candidates:Array<String> = [];
		var difficultySuffix:String = Difficulty.getFilePath(difficulty);
		var rawDiffName:String = Difficulty.getString(difficulty, false);
		var rawDiffSuffix:String = Paths.formatToSongPath(rawDiffName) == Paths.formatToSongPath(Difficulty.getDefault()) ? '' : Difficulty.getSuffixFilePath(rawDiffName);
		var effectiveVariation:String = getEffectiveSongVariationName(song, difficulty);
		var songVariationName:String = useCurrentSongVariation ? getSongVariationName(song) : '';
		if(songVariationName.length < 1 && useCurrentSongVariation)
			songVariationName = effectiveVariation;

		// 1) variation + difficulty  →  -pico-normal / -pico-hard
		addUniqueCandidate(candidates, Difficulty.getVariationAndDifficultyFilePath(effectiveVariation, difficulty));
		if(songVariationName.length > 0 && songVariationName != effectiveVariation)
			addUniqueCandidate(candidates, Difficulty.getVariationAndDifficultyFilePath(songVariationName, difficulty));

		// 2) variation only  →  -pico  (fallback if -pico-hard chart missing)
		addUniqueCandidate(candidates, Difficulty.getVariationFilePath(effectiveVariation));
		addUniqueCandidate(candidates, Difficulty.getVariationFilePath(songVariationName));

		// 3) difficulty only (default / no variation)
		addUniqueCandidate(candidates, difficultySuffix);
		addUniqueCandidate(candidates, rawDiffSuffix);
		return candidates;
	}

	public static function getCurrentSongBaseId(?song:SwagSong = null):String
	{
		var loadedName:String = Song.loadedSongName;
		if(loadedName != null && loadedName.trim().length > 0)
			return Paths.formatToSongPath(loadedName);

		if(song == null) song = SONG;
		return song != null ? Paths.formatToSongPath(song.song) : '';
	}

	public static function getCurrentSongAssetId(?song:SwagSong = null, ?difficulty:Null<Int>):String
		return getSongAssetId(getCurrentSongBaseId(song), song, difficulty);

	public static function getSongIdWithVariation(songId:String, ?song:SwagSong = null):String
	{
		return getSongIdWithSuffix(songId, getSongVariationFilePath(song));
	}

	public static function getSongAssetId(songId:String, ?song:SwagSong = null, ?difficulty:Null<Int>):String
	{
		var suffix:String = '';
		var suffixes:Array<String> = getSongVariationSuffixCandidates(song, difficulty);
		if(suffixes.length > 0) suffix = suffixes[0];
		return getSongIdWithSuffix(songId, suffix);
	}

	public static function songAudioExists(songId:String):Bool
	{
		if(songId == null) return false;
		var id:String = Paths.formatToSongPath(songId);
		if(id.length < 1) return false;
		var library:String = (Paths.songAudioRoot != null && Paths.songAudioRoot.length > 0) ? Paths.songAudioRoot : 'songs';
		// New: assets/songs/<id>/audio/Inst.ogg (current layout, same as Paths.inst)
		// Older Pico: assets/songs/<id>/song/Inst.ogg  | Legacy Psych: assets/songs/<id>/Inst.ogg
		// Without the audio/ check this returned false for every current-layout
		// song, so getSongAudioId fell back to the difficulty-suffixed id
		// (e.g. bopeebo-hard) and Paths.inst looked in a folder that does not exist.
		if(Paths.fileExists('$id/audio/Inst.${Paths.SOUND_EXT}', SOUND, false, library))
			return true;
		if(Paths.fileExists('$id/song/Inst.${Paths.SOUND_EXT}', SOUND, false, library))
			return true;
		if(Paths.fileExists('$id/Inst.${Paths.SOUND_EXT}', SOUND, false, library))
			return true;
		return false;
	}

	public static function getSongAudioId(songId:String, ?song:SwagSong = null, ?difficulty:Null<Int>):String
	{
		var baseId:String = songId != null ? Paths.formatToSongPath(songId) : '';
		var displayId:String = (song != null && song.song != null) ? Paths.formatToSongPath(song.song) : '';
		var loadedId:String = (Song.loadedSongName != null && Song.loadedSongName.trim().length > 0) ? Paths.formatToSongPath(Song.loadedSongName) : '';
		var candidates:Array<String> = [];

		addUniqueCandidate(candidates, getSongAssetId(baseId, song, difficulty));
		if(displayId.length > 0)
			addUniqueCandidate(candidates, getSongAssetId(displayId, song, difficulty));
		addUniqueCandidate(candidates, displayId);
		addUniqueCandidate(candidates, loadedId);
		addUniqueCandidate(candidates, baseId);

		for (candidate in candidates)
			if(songAudioExists(candidate))
				return candidate;

		return candidates.length > 0 ? candidates[0] : baseId;
	}

	public static function getSongIdWithVariationAndDifficulty(songId:String, ?song:SwagSong = null, ?difficulty:Null<Int>):String
	{
		var suffix:String = Difficulty.getVariationAndDifficultyFilePath(getSongVariationName(song), difficulty);
		return getSongIdWithSuffix(songId, suffix);
	}

	public static function getSongIdVariationCandidates(songId:String, ?song:SwagSong = null, ?difficulty:Null<Int>):Array<String>
	{
		var baseId:String = Paths.formatToSongPath(songId);
		var candidates:Array<String> = [];
		for (suffix in getSongVariationSuffixCandidates(song, difficulty))
			addUniqueCandidate(candidates, getSongIdWithSuffix(baseId, suffix));
		addUniqueCandidate(candidates, baseId);
		return candidates;
	}

	public static function getSongLoadCandidates(songId:String, ?song:SwagSong = null, ?difficulty:Null<Int>, ?useCurrentSongVariation:Bool = true):Array<String>
	{
		var baseId:String = Paths.formatToSongPath(songId);
		var candidates:Array<String> = [];
		for (suffix in getSongVariationSuffixCandidates(song, difficulty, useCurrentSongVariation))
			addUniqueCandidate(candidates, getSongIdWithSuffix(baseId, suffix));
		addUniqueCandidate(candidates, baseId);
		return candidates;
	}

	public static function getEventsChartCandidates(?song:SwagSong = null, ?difficulty:Null<Int>):Array<String>
	{
		var variationSuffix:String = getSongVariationFilePath(song);
		var diffSuffix:String = Difficulty.getFilePath(difficulty);
		var rawDiffName:String = Difficulty.getString(difficulty, false);
		var rawDiffSuffix:String = Paths.formatToSongPath(rawDiffName) == Paths.formatToSongPath(Difficulty.getDefault()) ? '' : Difficulty.getSuffixFilePath(rawDiffName);
		var candidates:Array<String> = [];
		var isExtraFreeplay:Bool = song != null && Reflect.field(song, 'extraFreeplay') == true;

		if(variationSuffix.length > 0)
		{
			if(isExtraFreeplay)
				addUniqueCandidate(candidates, 'events' + variationSuffix + '-extra');
			addUniqueCandidate(candidates, 'events' + variationSuffix);
		}
		if(diffSuffix.length > 0)
		{
			if(isExtraFreeplay)
				addUniqueCandidate(candidates, 'events' + diffSuffix + '-extra');
			addUniqueCandidate(candidates, 'events' + diffSuffix);
		}
		if(rawDiffSuffix.length > 0)
		{
			if(isExtraFreeplay)
				addUniqueCandidate(candidates, 'events' + rawDiffSuffix + '-extra');
			addUniqueCandidate(candidates, 'events' + rawDiffSuffix);
		}
		if(isExtraFreeplay)
			addUniqueCandidate(candidates, 'events-extra');
		addUniqueCandidate(candidates, 'events');
		return candidates;
	}

	public static function loadSongWithVariationFallback(songId:String, ?song:SwagSong = null, ?difficulty:Null<Int>, ?useCurrentSongVariation:Bool = true):SwagSong
	{
		var baseId:String = Paths.formatToSongPath(songId);
		if(baseId == null || baseId.length < 1)
			throw 'Invalid song id';

		var lastError:Dynamic = null;
		var candidates:Array<String> = getSongLoadCandidates(baseId, song, difficulty, useCurrentSongVariation);
		if(candidates == null || candidates.length < 1)
			candidates = [baseId];

		for (candidate in candidates)
		{
			if(candidate == null || candidate.length < 1) continue;
			try
			{
				var loaded:SwagSong = Song.loadFromJson(candidate, baseId);
				if(loaded != null)
				{
					SONG = loaded;
					return loaded;
				}
			}
			catch(e:Dynamic)
			{
				lastError = e;
			}
		}

		var msg:String = 'Could not load chart for "' + baseId + '"';
		if(lastError != null)
		{
			try msg += ': ' + Std.string(lastError) catch(e:Dynamic) {}
		}
		throw msg;
		return null;
	}

	static function addUniqueCandidate(candidates:Array<String>, candidate:String):Void
	{
		if(candidate != null && candidate.length > 0 && !candidates.contains(candidate))
			candidates.push(candidate);
	}

	public var spawnTime:Float = 2000;
	public var inst:FlxSound;
	public var vocals:FlxSound;
	public var opponentVocals:FlxSound;

	public var dad:Character = null;
	public var gf:Character = null;
	public var boyfriend:Character = null;

	public var notes:FlxTypedGroup<Note>;
	public var unspawnNotes:Array<Note> = [];
	public var eventNotes:Array<EventNote> = [];

	public var camFollow:FlxObject;
	private static var prevCamFollow:FlxObject;

	public var strumLineNotes:FlxTypedGroup<StrumNote> = new FlxTypedGroup<StrumNote>();
	public var opponentStrums:FlxTypedGroup<StrumNote> = new FlxTypedGroup<StrumNote>();
	public var playerStrums:FlxTypedGroup<StrumNote> = new FlxTypedGroup<StrumNote>();
	/** Extra character strumlines (NMV-style): songs/<song>/charactersStrumlines/*.json */
	public var extraStrumlineGroups:Array<FlxTypedGroup<StrumNote>> = [];
	public var extraStrumlineDataList:Array<ExtraStrumlineData> = [];
	public var grpNoteSplashes:FlxTypedGroup<NoteSplash> = new FlxTypedGroup<NoteSplash>();
	public var grpHoldCovers:FlxTypedGroup<NoteHoldCover> = new FlxTypedGroup<NoteHoldCover>();
	// Cover ativo por lado+direcao ("true_0" = mustPress, lane 0)
	var activeHoldCovers:Map<String, NoteHoldCover> = new Map();

	public var camZooming:Bool = false;
	public var camZoomingMult:Float = 1;
	public var camZoomingDecay:Float = 1;
	private var curSong:String = "";

	public var gfSpeed:Int = 1;
	public var health(default, set):Float = 1;
	public var comboJudgement:Int = 0;
	// MaxCombo.lua (native, Preferences.data.maxComboAppear)
	public var maxComboJudgement:Int = 0;
	public var maxComboNotesHit:Int = 0;
	public var totalChartNotes:Int = 0;
	var comboHudText:FlxText;
	var hitsHudText:FlxText;
	var missHudText:FlxText;

	public var healthBar:Bar;
	public var timeBar:Bar;
	var songPercent:Float = 0;

	public var ratingsData:Array<Rating> = Rating.loadDefault();

	private var generatedMusic:Bool = false;
	public var endingSong:Bool = false;
	public var startingSong:Bool = false;
	private var updateTime:Bool = true;
	public static var changedDifficulty:Bool = false;
	public static var chartingMode:Bool = false;

	//Gameplay settings
	public var healthGain:Float = 1;
	public var healthLoss:Float = 1;

	public var guitarHeroSustains:Bool = false;
	public var instakillOnMiss:Bool = false;
	public var cpuControlled:Bool = false;
	/** When true, player controls the opponent side (dad notes/strums). */
	public static var opponentMode:Bool = false;
	public var practiceMode:Bool = false;
	public var pressMissDamage:Float = 0.05;

	public var botplaySine:Float = 0;
	public var botplayTxt:FlxText;

	public var iconP1:HealthIcon;
	public var iconP2:HealthIcon;
	public var camHUD:FlxCamera;
	public var camCombo:FlxCamera;
	public var camGame:FlxCamera;
	public var camOther:FlxCamera;
	public var cameraSpeed:Float = 1;

	public var songScore:Int = 0;
	/** Base FNF hold bonus: points gained per second while holding a sustain (V-Slice SCORE_HOLD_BONUS_PER_SECOND). */
	public static inline var SCORE_HOLD_BONUS_PER_SECOND:Float = 250.0;
	/** Fractional hold score not yet applied to songScore. */
	var scoreHoldAccum:Float = 0;
	public var songHits:Int = 0;
	public var songMisses:Int = 0;
	public var scoreTxt:FlxText;
	var timeTxt:FlxText;
	var scoreTxtTween:FlxTween;

	public static var campaignScore:Int = 0;
	public static var campaignMisses:Int = 0;
	public static var seenCutscene:Bool = false;
	public static var deathCounter:Int = 0;

	public var defaultCamZoom:Float = 1.05;

	// how big to stretch the pixel art assets
	public static var daPixelZoom:Float = 6;
	private var singAnimations:Array<String> = ['singLEFT', 'singDOWN', 'singUP', 'singRIGHT'];
	private var singAnimationsMiss:Array<String> = ['singUP-Miss','singDOWN-Miss', 'singLEFT-Miss', 'singRIGHT-Miss'];

	public var inCutscene:Bool = false;
	public var skipCountdown:Bool = false;
	var songLength:Float = 0;
	/** True when Inst.ogg was not found: song runs on chart time, no instant finish. */
	var instMissing:Bool = false;

	public var boyfriendCameraOffset:Array<Float> = null;
	public var opponentCameraOffset:Array<Float> = null;
	public var girlfriendCameraOffset:Array<Float> = null;

	#if DISCORD_ALLOWED
	// Discord RPC variables
	var storyDifficultyText:String = "";
	var detailsText:String = "";
	var detailsPausedText:String = "";
	#end

	//Achievement shit
	var keysPressed:Array<Int> = [];
	var boyfriendIdleTime:Float = 0.0;
	var boyfriendIdled:Bool = false;

	// Lua shit
	public static var instance:PlayState;
	#if LUA_ALLOWED public var luaArray:Array<LuaProgramming> = []; #end

	#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
	private var luaDebugGroup:FlxTypedGroup<funkin.modding.scripting.psychlua.DebugLuaText>;
	#end
	public var introSoundsSuffix:String = '';

	// Less laggy controls
	private var keysArray:Array<String>;

	#if (mobile || TOUCH_CONTROLS_ALLOWED)
	/** P-Slice style mobile controls (hitbox / touch pad). */
	public var mobileControls:MobileControls;
	public var hitbox:Hitbox;
	public var touchPad:TouchPad;
	public var luaTouchPad:TouchPad;
	public var camControls:FlxCamera;
	public var tpadCam:FlxCamera;
	#end
	public var songName:String;

	// Callbacks for stages
	public var startCallback:Void->Void = null;
	public var endCallback:Void->Void = null;

	private static var _lastLoadedModDirectory:String = '';
	public static var nextReloadAll:Bool = false;
	override public function create()
	{
		//trace('Playback Rate: ' + playbackRate);

		// Anti-piracy mid-song: any week / freeplay song with a bad mod license/source
		try
		{
			var weekLabel:String = '';
			try
			{
				if(isStoryMode)
				{
					var w = WeekData.getCurrentWeek();
					if(w != null && w.weekName != null) weekLabel = Std.string(w.weekName);
					else weekLabel = 'Story Mode';
				}
				else weekLabel = 'Freeplay';
				if(SONG != null && SONG.song != null)
					weekLabel += ' — ' + Song.getDisplayName(SONG, SONG.song);
			}
			catch(e:Dynamic) {}
			if(AntiPiracy.openIfNeeded(true, weekLabel))
				return;
		}
		catch(e:Dynamic) { trace('[PlayState] AntiPiracy check failed: ' + e); }

		_lastLoadedModDirectory = Mods.currentModDirectory;
		Paths.clearStoredMemory();
		try { PreloadData.prepareSong(); } catch(e:Dynamic) {}
		if(nextReloadAll)
		{
			Paths.clearUnusedMemory();
			Language.reloadPhrases();
		}
		nextReloadAll = false;

		startCallback = startCountdown;
		endCallback = endSong;

		// for lua
		instance = this;

		PauseMenuState.songName = null; //Reset to default
		playbackRate = Preferences.getGameplaySetting('songspeed');
		keysArray = ['note_left','note_down','note_up','note_right'];

		if(FlxG.sound.music != null)
			FlxG.sound.music.stop();

		// Gameplay settings
		healthGain = Preferences.getGameplaySetting('healthgain');
		healthLoss = Preferences.getGameplaySetting('healthloss');
		instakillOnMiss = Preferences.getGameplaySetting('instakill');
		practiceMode = Preferences.getGameplaySetting('practice');
		cpuControlled = Preferences.getGameplaySetting('botplay');
		opponentMode = readOpponentModeSetting();
		// Chart flag can force Opponent Mode (Bool or string "true" from older charts)
		if(SONG != null && isSongOpponentModeFlag(SONG))
			opponentMode = true;
		guitarHeroSustains = Preferences.data.guitarHeroSustains;

		// var gameCam:FlxCamera = FlxG.camera;
		camGame = initPsychCamera();
		camHUD = new FlxCamera();
		camCombo = new FlxCamera();
		camOther = new FlxCamera();
		camHUD.bgColor.alpha = 0;
		camCombo.bgColor.alpha = 0;
		camOther.bgColor.alpha = 0;

		FlxG.cameras.add(camHUD, false);
		FlxG.cameras.add(camCombo, false);
		FlxG.cameras.add(camOther, false);

		persistentUpdate = true;
		persistentDraw = true;

		// ===== Meta + audio suffixes (player/opponent/girlfriend → player1/player2/gfVersion) =====
		try
		{
			var metaFolder:String = Paths.formatToSongPath(
				(Song.loadedSongName != null && Song.loadedSongName.length > 0)
					? Song.loadedSongName
					: (SONG.song != null ? SONG.song : '')
			);
			var variationKey:String = null;
			if(SONG.songVariation != null && Std.string(SONG.songVariation).trim().length > 0)
				variationKey = Std.string(SONG.songVariation).trim();
			else if(SONG.variation != null && Std.string(SONG.variation).trim().length > 0)
				variationKey = Std.string(SONG.variation).trim();

			var isExtra:Bool = false;
			try { if(Reflect.field(SONG, 'extraFreeplay') == true) isExtra = true; } catch(e:Dynamic) {}

			var meta = SongMeta.load(metaFolder, null, isExtra, variationKey);
			if(meta != null)
			{
				// Fill empty chart fields from meta
				SongMeta.applyToSong(SONG, meta, false);
				// Expose as PlayState.SONG.meta.player / .girlfriend / .opponent / etc.
				SONG.meta = meta;
				trace('[PlayState] Meta applied: ' + meta.loadedPath + (variationKey != null ? ' var=' + variationKey : ''));
			}
			else
			{
				SONG.meta = null;
			}
			Paths.applyAudioSuffixesFromSong(SONG);
		}
		catch(e:Dynamic)
		{
			trace('[PlayState] Meta integrate failed: ' + e);
			try Paths.clearAudioSuffixes() catch(e2:Dynamic) {}
		}

		// Defaults if meta/chart still empty (editor safety)
		// Prefer SONG.meta.* when present (meta.json is source of truth)
		if(SONG.meta != null)
		{
			if((SONG.player == null || SONG.player.length < 1) && SONG.meta.player != null)
				SONG.player = SONG.meta.player;
			if((SONG.girlfriend == null || SONG.girlfriend.length < 1) && SONG.meta.girlfriend != null)
				SONG.girlfriend = SONG.meta.girlfriend;
			if((SONG.opponent == null || SONG.opponent.length < 1) && SONG.meta.opponent != null)
				SONG.opponent = SONG.meta.opponent;
			if((SONG.stage == null || SONG.stage.length < 1) && SONG.meta.stage != null)
				SONG.stage = SONG.meta.stage;
			if((SONG.displayName == null || SONG.displayName.length < 1) && SONG.meta.displayName != null)
				SONG.displayName = SONG.meta.displayName;
			if((SONG.pauseSong == null || SONG.pauseSong.length < 1) && SONG.meta.pauseSong != null)
				SONG.pauseSong = SONG.meta.pauseSong;
		}
		if(SONG.player == null || SONG.player.length < 1) SONG.player = 'bf';
		if(SONG.girlfriend == null || SONG.girlfriend.length < 1) SONG.girlfriend = 'gf';
		if(SONG.opponent == null || SONG.opponent.length < 1) SONG.opponent = 'dad';
		if(SONG.bpm <= 0) SONG.bpm = 100;

		Conductor.mapBPMChanges(SONG);
		Conductor.bpm = SONG.bpm;
		loadWeekDifficultiesForCurrentMode();
		reloadStoryHiddenSongsFromCurrentWeek();

		if(SONG.songVariation != null)
		{
			SONG.songVariation = Difficulty.getSuffixName(SONG.songVariation);
			if(SONG.songVariation.length < 1) SONG.songVariation = null;
		}
		var difficultyVariation:String = Difficulty.getDifficultyVariationName(storyDifficulty);
		if(difficultyVariation.length > 0)
		SONG.songVariation = difficultyVariation;

		#if DISCORD_ALLOWED
		// String that contains the mode defined here so it isn't necessary to call changePresence for each mode
		storyDifficultyText = Difficulty.getString();

		if (isStoryMode)
			detailsText = "Story Mode: " + WeekData.getCurrentWeek().weekName;
		else
			detailsText = "Freeplay";

		// String for when the game is paused
		detailsPausedText = "Paused - " + detailsText;
		#end

		GameOverState.resetVariables();
		songName = Paths.formatToSongPath(SONG.song);
		if(SONG.stage == null || SONG.stage.length < 1)
		{
			var stageSongName:String = Song.loadedSongName != null ? Song.loadedSongName : SONG.song;
			SONG.stage = StageData.vanillaSongStage(Paths.formatToSongPath(stageSongName));
		}
		curStage = SONG.stage;
		if(curStage == 'philly_remix' || curStage == 'philly-remix')
		{
			// noteStyle controls notes + splashes (no splashSkin)
			if(SONG.noteStyle == null || SONG.noteStyle.trim().length < 1)
				SONG.noteStyle = Note.defaultSongNoteStyle();
		}

		var stageData:StageFile = StageData.getStageFile(curStage);
		defaultCamZoom = stageData.defaultZoom;

		stageUI = "normal";
		if (stageData.stageUI != null && stageData.stageUI.trim().length > 0)
			stageUI = stageData.stageUI;
		else if (stageData.isPixelStage == true) //Backward compatibility
			stageUI = "pixel";

		applySongNoteStyle();

		BF_X = stageData.boyfriend[0];
		BF_Y = stageData.boyfriend[1];
		GF_X = stageData.girlfriend[0];
		GF_Y = stageData.girlfriend[1];
		DAD_X = stageData.opponent[0];
		DAD_Y = stageData.opponent[1];

		if(stageData.camera_speed != null)
			cameraSpeed = stageData.camera_speed;

		boyfriendCameraOffset = stageData.camera_boyfriend;
		if(boyfriendCameraOffset == null) //Fucks sake should have done it since the start :rolling_eyes:
			boyfriendCameraOffset = [0, 0];

		opponentCameraOffset = stageData.camera_opponent;
		if(opponentCameraOffset == null)
			opponentCameraOffset = [0, 0];

		girlfriendCameraOffset = stageData.camera_girlfriend;
		if(girlfriendCameraOffset == null)
			girlfriendCameraOffset = [0, 0];

		boyfriendGroup = new FlxSpriteGroup(BF_X, BF_Y);
		dadGroup = new FlxSpriteGroup(DAD_X, DAD_Y);
		gfGroup = new FlxSpriteGroup(GF_X, GF_Y);

		// Pico Engine - Mod Stage
		StagesPicoEnigne.addstage(curStage); // Mod stages In Pico Engine
		#if VSLICE_ALLOWED StagesVslice.addstage(curStage); #end

		// intro SFX suffix from noteStyle.allowPixel (stageUI no longer drives UI)
		introSoundsSuffix = '';
		try
		{
			if(Note.noteStyleUsesPixel() || NoteData.noteStyle.allowPixel())
				introSoundsSuffix = '-pixel';
		}
		catch(e:Dynamic) {}

		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		luaDebugGroup = new FlxTypedGroup<DebugLuaText>();
		add(luaDebugGroup);
		#end

		if (!stageData.hide_girlfriend)
		{
			if(SONG.girlfriend == null || SONG.girlfriend.length < 1) SONG.girlfriend = 'gf'; //Fix for the Chart Editor
			gf = new Character(0, 0, SONG.girlfriend);
			startCharacterPos(gf);
			gfGroup.scrollFactor.set(0.95, 0.95);
			gfGroup.add(gf);
		}

		dad = new Character(0, 0, SONG.opponent);
		startCharacterPos(dad, true);
		dadGroup.add(dad);

		boyfriend = new Character(0, 0, SONG.player, true);
		startCharacterPos(boyfriend);
		boyfriendGroup.add(boyfriend);
		GameOverState.resetVariables();
		
		if(stageData.objects != null && stageData.objects.length > 0)
		{
			var list:Map<String, FlxSprite> = StageData.addObjectsToState(stageData.objects, !stageData.hide_girlfriend ? gfGroup : null, dadGroup, boyfriendGroup, this);
			for (key => spr in list)
				if(!StageData.reservedNames.contains(key))
				{
					variables.set(key, spr);
					stageObjects.set(key, spr);
				}
		}
		else
		{
			add(gfGroup);
			add(dadGroup);
			add(boyfriendGroup);
		}
		
		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		// "SCRIPTS FOLDER" SCRIPTS
		startScriptsInFolder('scripts/game/');

		// STATE SCRIPTS — scripts/states/ (.lua + .hx / .hxc)
		startScriptsInFolder('scripts/states/');
		for (folder in Mods.directoriesWithFile(Paths.getSharedPath(), 'scripts/states/'))
			startStateScriptsInFolder(folder);

		startWeekScripts();

		startModchartNamed('scripts/songs/modchart');
		startModchartNamed('scripts/stages/$curStage/modchart');
		if(SONG == null || SONG.enableSongScripts != false)
		{
			for (scriptSongName in getSongIdVariationCandidates(songName, SONG, storyDifficulty))
				startModchartNamed('scripts/songs/$scriptSongName/modchart');
		}

		#end
			
		var camPos:FlxPoint = FlxPoint.get(girlfriendCameraOffset[0], girlfriendCameraOffset[1]);
		if(gf != null)
		{
			camPos.x += gf.getGraphicMidpoint().x + gf.cameraPosition[0];
			camPos.y += gf.getGraphicMidpoint().y + gf.cameraPosition[1];
		}

		if(dad.curCharacter.startsWith('gf')) {
			dad.setPosition(GF_X, GF_Y);
			if(gf != null)
				gf.visible = false;
		}
		
		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		// STAGE SCRIPTS
		#if LUA_ALLOWED startLuasNamed('scripts/stages/' + curStage + '.lua'); #end
		#if HSCRIPT_ALLOWED
		startHScriptsNamed('scripts/stages/' + curStage + '.hx');
		startHScriptsNamed('scripts/stages/' + curStage + '.hxc');
		#end

		// CHARACTER SCRIPTS
		if(gf != null) startCharacterScripts(gf.curCharacter);
		startCharacterScripts(dad.curCharacter);
		startCharacterScripts(boyfriend.curCharacter);
		#end

		uiGroup = new FlxSpriteGroup();
		comboGroup = new FlxSpriteGroup();
		noteGroup = new FlxTypedGroup<FlxBasic>();
		add(comboGroup);
		add(uiGroup);
		add(noteGroup);

		Conductor.songPosition = -Conductor.crochet * 5 + Conductor.offset;
		var showTime:Bool = (Preferences.data.timeBarType != 'Disabled');
		timeTxt = new FlxText(STRUM_X + (FlxG.width / 2) - 248, 19, 400, "", 32);
		timeTxt.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		timeTxt.scrollFactor.set();
		timeTxt.alpha = 0;
		timeTxt.borderSize = 2;
		timeTxt.visible = updateTime = showTime;
		if(Preferences.data.downScroll) timeTxt.y = FlxG.height - 44;
		if(Preferences.data.timeBarType == 'Song Name') timeTxt.text = Song.getDisplayName(SONG, SONG.song);
		else if(Preferences.data.timeBarType == 'Default' || Preferences.data.timeBarType == 'Combined'
			|| Preferences.data.timeBarType == 'Time Left' || Preferences.data.timeBarType == 'Time Elapsed')
			timeTxt.text = '0:00 / 0:00';

		timeBar = new Bar(0, timeTxt.y + (timeTxt.height / 4), 'ui/timeBar', function() return songPercent, 0, 1);
		timeBar.scrollFactor.set();
		timeBar.screenCenter(X);
		timeBar.alpha = 0;
		timeBar.visible = showTime;
		// TimeBarColor.lua (native, Preferences.data.addTimeBarColor): opponent color, black background
		if(Preferences.data.addTimeBarColor && dad != null && dad.healthColorArray != null && dad.healthColorArray.length > 2)
			timeBar.setColors(FlxColor.fromRGB(dad.healthColorArray[0], dad.healthColorArray[1], dad.healthColorArray[2]), FlxColor.BLACK);
		uiGroup.add(timeBar);
		uiGroup.add(timeTxt);
		noteGroup.add(strumLineNotes);

		if(Preferences.data.timeBarType == 'Song Name') {
			timeTxt.size = 24;
			timeTxt.y += 3;
		}
		// Load extra strumline JSON before notes so mustPress / mapping works in generateSong
		preloadExtraStrumlineData();
		generateSong();

		noteGroup.add(grpNoteSplashes);
		noteGroup.add(grpHoldCovers);

		camFollow = new FlxObject();
		camFollow.setPosition(camPos.x, camPos.y);
		camPos.put();

		if (prevCamFollow != null)
		{
			camFollow = prevCamFollow;
			prevCamFollow = null;
		}
		add(camFollow);

		FlxG.camera.follow(camFollow, LOCKON, 0);
		FlxG.camera.zoom = defaultCamZoom;
		FlxG.camera.snapToTarget();

		FlxG.worldBounds.set(0, 0, FlxG.width, FlxG.height);
		moveCameraSection();

		healthBar = new Bar(0, FlxG.height * (!Preferences.data.downScroll ? 0.89 : 0.11), 'ui/healthBar', function() return health, 0, 2);
		healthBar.screenCenter(X);
		healthBar.leftToRight = false; // icons stay normal; in Opponent Mode hitting notes lowers health, which grows iconP2's side
		healthBar.scrollFactor.set();
		healthBar.visible = !Preferences.data.hideHud;
		healthBar.alpha = Preferences.data.healthBarAlpha;
		reloadHealthBarColors();
		uiGroup.add(healthBar);

		iconP1 = new HealthIcon(boyfriend.healthIcon, true, true);
		iconP1.y = healthBar.y - 75;
		iconP1.visible = !Preferences.data.hideHud;
		iconP1.alpha = Preferences.data.healthBarAlpha;
		uiGroup.add(iconP1);

		iconP2 = new HealthIcon(dad.healthIcon, false, true);
		iconP2.y = healthBar.y - 75;
		iconP2.visible = !Preferences.data.hideHud;
		iconP2.alpha = Preferences.data.healthBarAlpha;
		uiGroup.add(iconP2);

		scoreTxt = new FlxText(0, healthBar.y + 40, FlxG.width, "", 20);
		scoreTxt.setFormat(Paths.font("vcr.ttf"), 20, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		scoreTxt.scrollFactor.set();
		scoreTxt.borderSize = 1.25;
		scoreTxt.visible = !Preferences.data.hideHud;
		uiGroup.add(scoreTxt);

		if(Preferences.data.maxComboAppear)
		{
			comboHudText = new FlxText(-8, 259, 280, 'Combo: 0 (Max: 0)', 20);
			comboHudText.setFormat(Paths.font('vcr.ttf'), 20, 0xFFFFF700, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			comboHudText.scrollFactor.set();
			uiGroup.add(comboHudText);
			hitsHudText = new FlxText(-8, 289, 280, 'Total Notes Hits: 0 / 0', 20);
			hitsHudText.setFormat(Paths.font('vcr.ttf'), 20, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			hitsHudText.scrollFactor.set();
			uiGroup.add(hitsHudText);
			missHudText = new FlxText(-8, 319, 280, 'Misses: 0', 20);
			missHudText.setFormat(Paths.font('vcr.ttf'), 20, 0xFF36EAF7, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			missHudText.scrollFactor.set();
			missHudText.alpha = 0.8;
			uiGroup.add(missHudText);
		}

		botplayTxt = new FlxText(400, healthBar.y - 90, FlxG.width - 800, getPlayModeDisplayText(), 32);
		botplayTxt.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.GREEN);
		botplayTxt.scrollFactor.set();
		botplayTxt.borderSize = 1.25;
		botplayTxt.visible = !Preferences.data.hideHud && showPlayModeText();
		uiGroup.add(botplayTxt);

		uiGroup.cameras = [camHUD];
		noteGroup.cameras = [camHUD];
		updateComboCamera();
		startingSong = true;

		#if LUA_ALLOWED
		for (notetype in noteTypes)
			startLuasNamed('scripts/events/notetypes/' + notetype + '.lua');
		for (event in eventsPushed)
			startLuasNamed('scripts/events/' + event + '.lua');
		#end

		#if HSCRIPT_ALLOWED
		for (notetype in noteTypes)
		{
			startHScriptsNamed('scripts/events/notetypes/' + notetype + '.hx');
			startHScriptsNamed('scripts/events/notetypes/' + notetype + '.hxc');
		}
		for (event in eventsPushed)
		{
			startHScriptsNamed('scripts/events/' + event + '.hx');
			startHScriptsNamed('scripts/events/' + event + '.hxc');
		}
		#end
		noteTypes = null;
		eventsPushed = null;

		// SONG SPECIFIC SCRIPTS (toggle via chart enableSongScripts)
		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		if(SONG == null || SONG.enableSongScripts != false)
		{
			for (scriptSongName in getSongIdVariationCandidates(songName, SONG, storyDifficulty))
				startScriptsInFolder('scripts/songs/$scriptSongName/');
		}
		else
			trace('[PlayState] Song scripts disabled (enableSongScripts = false)');
		#end

		// NOTESTYLE LUA: scripts/states/notestyle/<Nome_da_nota>.lua
		startNoteStyleScripts();

		if(eventNotes.length > 0)
		{
			for (event in eventNotes) event.strumTime -= eventEarlyTrigger(event);
			eventNotes.sort(sortByTime);
		}

		startCallback();
		RecalculateRating(false, false);

		FlxG.stage.addEventListener(KeyboardEvent.KEY_DOWN, onKeyPress);
		FlxG.stage.addEventListener(KeyboardEvent.KEY_UP, onKeyRelease);

		//PRECACHING THINGS THAT GET USED FREQUENTLY TO AVOID LAGSPIKES
		if(Preferences.data.hitsoundVolume > 0) Paths.sound('hitsound');
		if(!Preferences.data.ghostTapping) for (i in 1...4) Paths.sound('missnote$i');
		Paths.image('alphabet');

		var pauseSong:String = (SONG != null ? SONG.pauseSong : null);
		if (pauseSong != null && pauseSong.trim().length > 0)
		{
			var formattedPauseSong:String = PauseMenuState.resolvePauseMusicKey(pauseSong);
			if(formattedPauseSong != 'none') Paths.music(formattedPauseSong);
		}
		else if (PauseMenuState.songName != null)
			Paths.music(PauseMenuState.resolvePauseMusicKey(PauseMenuState.songName));
		else if(PauseMenuState.resolvePauseMusicKey(Preferences.data.pauseMusic) != 'none')
			Paths.music(PauseMenuState.resolvePauseMusicKey(Preferences.data.pauseMusic));
		resetRPC();

		stagesFunc(function(stage:BaseStage) stage.createPost());
		callOnScripts('onCreatePost');
		
		var splash:NoteSplash = new NoteSplash();
		grpNoteSplashes.add(splash);
		splash.alpha = 0.000001; //cant make it invisible or it won't allow precaching


		#if (mobile || TOUCH_CONTROLS_ALLOWED)
		try {
			MobileData.init();
			// Hitbox (note lanes) — same flow as P-Slice addHitbox()
			addMobileHitbox(false);
			if (hitbox != null)
			{
				hitbox.visible = true;
				hitbox.onButtonDown.add(onHintPress);
				hitbox.onButtonUp.add(onHintRelease);
			}
			// Optional pause button touch pad (P-Slice: addTouchPad('NONE','P'))
			addMobileTouchPad('NONE', 'P');
			addMobileTouchPadCamera(false);
		} catch(e:Dynamic) {
			trace('[PlayState] Mobile controls init failed: ' + e);
		}
		#end

		super.create();
		Paths.clearUnusedMemory();

		cacheCountdown();
		cachePopUpScore();

		if(eventNotes.length < 1) checkEventNote();
	}

	function applySongNoteStyle():Void
	{
		var style:String = Note.songNoteStyle();
		if(style == null || style.length < 1)
			style = Note.defaultSongNoteStyle();

		SONG.noteStyle = style;
		NoteData.notestyles.config(style);

		#if debug
		trace('[PlayState] NoteStyle: $style');
		#end
	}

	/**
	 * Loads scripts/states/notestyle/<style>.lua for player + opponent styles.
	 */
	function startNoteStyleScripts():Void
	{
		#if LUA_ALLOWED
		var styles:Array<String> = [];
		function addStyle(s:String):Void
		{
			if(s == null || s.length < 1) return;
			var key:String = Note.noteStyleKey(s);
			if(key.length < 1) return;
			if(!styles.contains(key)) styles.push(key);
		}

		try { addStyle(NoteData.songStyle(true)); } catch(e:Dynamic) {}
		try { addStyle(NoteData.songStyle(false)); } catch(e:Dynamic) {}
		try { addStyle(Note.songNoteStyle()); } catch(e:Dynamic) {}
		try
		{
			if(SONG != null && SONG.noteStyle != null)
				addStyle(SONG.noteStyle);
		}
		catch(e:Dynamic) {}

		for (styleKey in styles)
		{
			var luaPath:String = null;
			try { luaPath = NoteData.noteStyle.getLuaPath(styleKey); } catch(e:Dynamic) { luaPath = null; }
			if(luaPath == null || luaPath.length < 1)
				luaPath = 'scripts/states/notestyle/' + styleKey + '.lua';

			// startLuasNamed expects relative path under assets/mods
			var rel:String = 'scripts/states/notestyle/' + styleKey + '.lua';
			if(startLuasNamed(rel))
				trace('[PlayState] Loaded notestyle.lua: ' + rel);
			else if(luaPath != null && luaPath != rel)
			{
				// absolute / full path fallback
				try
				{
					#if sys
					if(FileSystem.exists(luaPath))
					{
						var already:Bool = false;
						for (script in luaArray)
							if(script.scriptName == luaPath) already = true;
						if(!already)
						{
							new LuaProgramming(luaPath);
							trace('[PlayState] Loaded notestyle.lua (full): ' + luaPath);
						}
					}
					#end
				}
				catch(e:Dynamic)
					trace('[PlayState] notestyle.lua fail: ' + e);
			}
		}
		#end
	}

	function set_songSpeed(value:Float):Float
	{
		if(generatedMusic)
		{
			var ratio:Float = value / songSpeed; //funny word huh
			if(ratio != 1)
			{
				for (note in notes.members) note.resizeByRatio(ratio);
				for (note in unspawnNotes) note.resizeByRatio(ratio);
			}
		}
		songSpeed = value;
		noteKillOffset = Math.max(Conductor.stepCrochet, 350 / songSpeed * playbackRate);
		return value;
	}

	function set_playbackRate(value:Float):Float
	{
		#if FLX_PITCH
		if(generatedMusic)
		{
			vocals.pitch = value;
			opponentVocals.pitch = value;
			FlxG.sound.music.pitch = value;

			var ratio:Float = playbackRate / value; //funny word huh
			if(ratio != 1)
			{
				for (note in notes.members) note.resizeByRatio(ratio);
				for (note in unspawnNotes) note.resizeByRatio(ratio);
			}
		}
		playbackRate = value;
		FlxG.animationTimeScale = value;
		Conductor.offset = Reflect.hasField(PlayState.SONG, 'offset') ? (PlayState.SONG.offset / value) : 0;
		Conductor.safeZoneOffset = (Preferences.data.safeFrames / 60) * 1000 * value;
		#if VIDEOS_ALLOWED
		if(videoCutscene != null && videoCutscene.videoSprite != null && videoCutscene.videoSprite.bitmap != null) videoCutscene.videoSprite.bitmap.rate = value;
		#end
		setOnScripts('playbackRate', playbackRate);
		#else
		playbackRate = 1.0; // ensuring -Crow
		#end
		return playbackRate;
	}

	#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
	public function addTextToDebug(text:String, color:FlxColor)
	{
		var newText:DebugLuaText = luaDebugGroup.recycle(DebugLuaText);
		newText.text = text;
		newText.color = color;
		newText.disableTime = 6;
		newText.alpha = 1;
		newText.setPosition(10, 8 - newText.height);

		luaDebugGroup.forEachAlive(function(spr:DebugLuaText) {
			spr.y += newText.height + 2;
		});
		luaDebugGroup.add(newText);

		Sys.println(text);
	}
	#end

	public function reloadHealthBarColors() {
		healthBar.setColors(FlxColor.fromRGB(dad.healthColorArray[0], dad.healthColorArray[1], dad.healthColorArray[2]),
			FlxColor.fromRGB(boyfriend.healthColorArray[0], boyfriend.healthColorArray[1], boyfriend.healthColorArray[2]));
	}

	private function getHealthIconPath(iconName:String):String {
		var icon:String = iconName != null ? iconName.trim() : '';
		if(icon.length < 1) icon = 'face';

		var paths:Array<String> = [
			'icons/' + icon,
			'icons/baseGame/' + icon,
			'icons/baseGame/icon-' + icon,
			'icons/icon-' + icon,
			'icons/icon-face'
		];

		for(path in paths)
			if(Paths.fileExists('images/' + path + '.png', IMAGE))
				return path;

		return 'icons/icon-face';
	}

	private function precacheHealthIcon(iconValue:String):Void {
		var iconName:String = iconValue != null ? iconValue.split(',')[0].trim() : '';
		if(iconName.length > 0)
			Paths.image(getHealthIconPath(iconName));
	}

	private function changeHealthIcon(target:String, iconValue:String):Void {
		var split:Array<String> = iconValue != null ? iconValue.split(',') : [''];
		var iconName:String = split.shift().trim();
		var iconColor:Null<FlxColor> = parseIconColor(split);

		if(iconName.length < 1) iconName = 'face';

		switch(target.toLowerCase().trim()) {
			case 'bf' | 'boyfriend' | 'player' | 'p1' | '0':
				iconP1.changeIcon(iconName, true);
				boyfriend.healthIcon = iconP1.getCharacter();
				if(iconColor != null) setHealthColorArray(boyfriend.healthColorArray, iconColor);

			case 'dad' | 'opponent' | 'enemy' | 'p2' | '1':
				iconP2.changeIcon(iconName, true);
				dad.healthIcon = iconP2.getCharacter();
				if(iconColor != null) setHealthColorArray(dad.healthColorArray, iconColor);

			case 'both':
				iconP1.changeIcon(iconName, true);
				iconP2.changeIcon(iconName, true);
				boyfriend.healthIcon = iconP1.getCharacter();
				dad.healthIcon = iconP2.getCharacter();
				if(iconColor != null) {
					setHealthColorArray(boyfriend.healthColorArray, iconColor);
					setHealthColorArray(dad.healthColorArray, iconColor);
				}

			case 'gf' | 'girlfriend' | '2':
				if(gf != null) {
					gf.healthIcon = iconName;
					if(iconColor != null) setHealthColorArray(gf.healthColorArray, iconColor);
				}

			default:
				#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
				addTextToDebug('Change Icon: invalid target "$target"', FlxColor.RED);
				#else
				FlxG.log.warn('Change Icon: invalid target "$target"');
				#end
		}

		if(iconColor != null) reloadHealthBarColors();
	}

	private function hasEventFlag(flags:String, flag:String):Bool {
		if(flags == null) return false;

		var lowerFlags:String = flags.toLowerCase();
		for(part in lowerFlags.split(','))
			for(value in part.split(' '))
				if(value.trim() == flag)
					return true;

		return false;
	}

	private function isChangeStageEvent(eventName:String):Bool {
		if(eventName == null) return false;
		return eventName.trim() == 'Change Stages';
	}

	private function getChangeStageEventData(value1:String, value2:String):Dynamic {
		var stageName:String = value1 != null ? value1.trim() : '';
		var flags:String = value2 != null ? value2.trim() : '';

		if(stageName.indexOf(',') >= 0) {
			var splitStage:Array<String> = stageName.split(',');
			stageName = splitStage.shift().trim();
			var extraFlags:String = splitStage.join(',').trim();
			if(extraFlags.length > 0)
				flags = flags.length > 0 ? extraFlags + ', ' + flags : extraFlags;
		}

		if(stageName.length < 1 && flags.length > 0) {
			var splitFlags:Array<String> = flags.split(',');
			stageName = splitFlags.shift().trim();
			flags = splitFlags.join(',').trim();
		}

		return {stageName: stageName, flags: flags};
	}

	private function getStageNameFromEventValues(value1:String, value2:String):String {
		var eventData:Dynamic = getChangeStageEventData(value1, value2);
		return eventData.stageName;
	}

	private function runChangeStageEvent(value1:String, value2:String):Void {
		var eventData:Dynamic = getChangeStageEventData(value1, value2);
		var stageName:String = eventData.stageName;
		var flags:String = eventData.flags;

		if(stageName.length < 1) {
			#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
			addTextToDebug('Change Stages: missing stage name', FlxColor.RED);
			#else
			FlxG.log.warn('Change Stages: missing stage name');
			#end
			return;
		}

		changeStage(stageName, !hasEventFlag(flags, 'noscripts') && !hasEventFlag(flags, 'nolua'), !hasEventFlag(flags, 'noposition'));
	}

	private function parseIconColor(values:Array<String>):Null<FlxColor> {
		if(values == null || values.length < 1) return null;

		var colorText:String = values.join(',').trim();
		if(colorText.length < 1) return null;

		if(values.length >= 3) {
			var red:Null<Float> = Std.parseFloat(values[0].trim());
			var green:Null<Float> = Std.parseFloat(values[1].trim());
			var blue:Null<Float> = Std.parseFloat(values[2].trim());
			if(red != null && green != null && blue != null && !Math.isNaN(red) && !Math.isNaN(green) && !Math.isNaN(blue))
				return FlxColor.fromRGB(Math.round(red), Math.round(green), Math.round(blue));
		}

		if(colorText.charAt(0) == '#')
			colorText = '0xFF' + colorText.substr(1);
		else if(colorText.toLowerCase().indexOf('0x') != 0)
			colorText = '0xFF' + colorText;

		var parsed:Null<Int> = Std.parseInt(colorText);
		if(parsed == null) return null;
		return FlxColor.fromInt(parsed);
	}

	private function setHealthColorArray(colorArray:Array<Int>, color:FlxColor):Void {
		colorArray[0] = color.red;
		colorArray[1] = color.green;
		colorArray[2] = color.blue;
	}

	private function applyCurStageData(nextStage:String, stageData:StageFile):Void {
		curStage = nextStage;
		SONG.stage = nextStage;
		defaultCamZoom = stageData.defaultZoom;
		FlxG.camera.zoom = defaultCamZoom;

		stageUI = "normal";
		if(stageData.stageUI != null && stageData.stageUI.trim().length > 0)
			stageUI = stageData.stageUI;
		else if(stageData.isPixelStage == true)
			stageUI = "pixel";

		BF_X = stageData.boyfriend[0];
		BF_Y = stageData.boyfriend[1];
		GF_X = stageData.girlfriend[0];
		GF_Y = stageData.girlfriend[1];
		DAD_X = stageData.opponent[0];
		DAD_Y = stageData.opponent[1];

		if(stageData.camera_speed != null)
			cameraSpeed = stageData.camera_speed;

		boyfriendCameraOffset = stageData.camera_boyfriend != null ? stageData.camera_boyfriend : [0, 0];
		opponentCameraOffset = stageData.camera_opponent != null ? stageData.camera_opponent : [0, 0];
		girlfriendCameraOffset = stageData.camera_girlfriend != null ? stageData.camera_girlfriend : [0, 0];

		setOnScripts('curStage', curStage);
		setOnScripts('stageUI', stageUI);
		setOnScripts('isPixelStage', isPixelStage);
	}

	public function changeStage(stageName:String, ?loadLua:Bool = true, ?repositionCharacters:Bool = true):Bool {
		if(stageName == null || stageName.trim().length < 1) {
			FlxG.log.warn('Change Stages: empty stage name');
			return false;
		}

		var nextStage:String = stageName.trim();
		var previousStage:String = curStage;
		var stageData:StageFile = StageData.getStageFile(nextStage);
		if(stageData == null) {
			FlxG.log.warn('Change Stages: stage "$nextStage" could not be loaded');
			return false;
		}

		var ret:Dynamic = callOnScripts('onStageChanging', [previousStage, nextStage], true);
		if(ret == LuaUtils.Function_Stop) return false;
		clearStageObjects();

		applyCurStageData(nextStage, stageData);

		remove(gfGroup, true);
		remove(dadGroup, true);
		remove(boyfriendGroup, true);

		if(repositionCharacters) {
			boyfriendGroup.setPosition(BF_X, BF_Y);
			dadGroup.setPosition(DAD_X, DAD_Y);
			gfGroup.setPosition(GF_X, GF_Y);
		}

		if(gfGroup != null) gfGroup.visible = !stageData.hide_girlfriend;

		if(stageData.objects != null && stageData.objects.length > 0) {
			var list:Map<String, FlxSprite> = StageData.addObjectsToState(stageData.objects, !stageData.hide_girlfriend ? gfGroup : null, dadGroup, boyfriendGroup, this);
			for (key => spr in list)
				if(!StageData.reservedNames.contains(key)) {
					variables.set(key, spr);
					stageObjects.set(key, spr);
				}
		} else {
			if(!stageData.hide_girlfriend) add(gfGroup);
			add(dadGroup);
			add(boyfriendGroup);
		}

		StagesPicoEnigne.addstage(curStage);
		#if VSLICE_ALLOWED StagesVslice.addstage(curStage); #end

		#if LUA_ALLOWED
		closeStageLua(previousStage);
		if(loadLua) startLuasNamed('scripts/stages/' + curStage + '.lua');
		#end
		#if HSCRIPT_ALLOWED
		if(loadLua) {
			startHScriptsNamed('scripts/stages/' + curStage + '.hx');
			startHScriptsNamed('scripts/stages/' + curStage + '.hxc');
			startModchartNamed('scripts/stages/$curStage/modchart');
		}
		#end

		callOnScripts('onStageChanged', [previousStage, curStage]);
		return true;
	}

	function clearStageObjects():Void {
		var keys:Array<String> = [];
		for (key in stageObjects.keys())
			keys.push(key);

		for (key in keys) {
			var spr:FlxSprite = stageObjects.get(key);
			if(spr != null) {
				remove(spr, true);
				spr.destroy();
			}
			stageObjects.remove(key);
			variables.remove(key);
		}
	}

	#if LUA_ALLOWED
	function closeStageLua(stageName:String):Void {
		if(stageName == null || stageName.length < 1) return;

		var suffix:String = ('scripts/stages/' + stageName + '.lua').toLowerCase();
		for (script in luaArray) {
			var scriptName:String = script.scriptName.replace('\\', '/').toLowerCase();
			if(!script.closed && scriptName.endsWith(suffix)) {
				script.call('onStageDestroy', [stageName]);
				script.stop();
			}
		}
	}
	#end

	public function addCharacterToList(newCharacter:String, type:Int) {
		switch(type) {
			case 0:
				if(!boyfriendMap.exists(newCharacter)) {
					var newBoyfriend:Character = new Character(0, 0, newCharacter, true);
					boyfriendMap.set(newCharacter, newBoyfriend);
					boyfriendGroup.add(newBoyfriend);
					startCharacterPos(newBoyfriend);
					newBoyfriend.alpha = 0.00001;
					startCharacterScripts(newBoyfriend.curCharacter);
				}

			case 1:
				if(!dadMap.exists(newCharacter)) {
					var newDad:Character = new Character(0, 0, newCharacter);
					dadMap.set(newCharacter, newDad);
					dadGroup.add(newDad);
					startCharacterPos(newDad, true);
					newDad.alpha = 0.00001;
					startCharacterScripts(newDad.curCharacter);
				}

			case 2:
				if(gf != null && !gfMap.exists(newCharacter)) {
					var newGf:Character = new Character(0, 0, newCharacter);
					newGf.scrollFactor.set(0.95, 0.95);
					gfMap.set(newCharacter, newGf);
					gfGroup.add(newGf);
					startCharacterPos(newGf);
					newGf.alpha = 0.00001;
					startCharacterScripts(newGf.curCharacter);
				}
		}
	}

	function startCharacterScripts(name:String)
	{
		// Lua
		#if LUA_ALLOWED
		var doPush:Bool = false;
		var luaFile:String = 'scripts/characters/$name.lua';
		#if MODS_ALLOWED
		var replacePath:String = Paths.modFolders(luaFile);
		if(FileSystem.exists(replacePath))
		{
			luaFile = replacePath;
			doPush = true;
		}
		else
		{
			luaFile = Paths.getSharedPath(luaFile);
			if(FileSystem.exists(luaFile))
				doPush = true;
		}
		#else
		luaFile = Paths.getSharedPath(luaFile);
		if(Assets.exists(luaFile)) doPush = true;
		#end

		if(doPush)
		{
			for (script in luaArray)
			{
				if(script.scriptName == luaFile)
				{
					doPush = false;
					break;
				}
			}
			if(doPush) new LuaProgramming(luaFile);
		}
		#end

		// HScript
		#if HSCRIPT_ALLOWED
		startHScriptsNamed('scripts/characters/' + name + '.hx');
		startHScriptsNamed('scripts/characters/' + name + '.hxc');
		#end
	}
	function startSubstateScripts(name:String) {
		#if HSCRIPT_ALLOWED
		startHScriptsNamed('scripts/substate/' + name + '.hx');
		startHScriptsNamed('scripts/substate/' + name + '.hxc');
		#end
	}

	public function getLuaObject(tag:String):Dynamic {
		return variables.get(tag);
	}

	function startCharacterPos(char:Character, ?gfCheck:Bool = false) {
		if(gfCheck && char.curCharacter.startsWith('gf')) { //IF DAD IS GIRLFRIEND, HE GOES TO HER POSITION
			char.setPosition(GF_X, GF_Y);
			char.scrollFactor.set(0.95, 0.95);
			char.danceEveryNumBeats = 2;
		}
		char.x += char.positionArray[0];
		char.y += char.positionArray[1];
	}

	public var videoCutscene:VideoSprite = null;
	public function startVideo(name:String, forMidSong:Bool = false, canSkip:Bool = true, loop:Bool = false, playOnLoad:Bool = true)
	{
		#if VIDEOS_ALLOWED
		inCutscene = !forMidSong;
		canPause = forMidSong;

		var foundFile:Bool = false;
		var fileName:String = Paths.video(name);

		#if sys
		if (FileSystem.exists(fileName))
		#else
		if (OpenFlAssets.exists(fileName))
		#end
		foundFile = true;

		if (foundFile)
		{
			videoCutscene = new VideoSprite(fileName, forMidSong, canSkip, loop);
			if(forMidSong && videoCutscene != null && videoCutscene.videoSprite != null && videoCutscene.videoSprite.bitmap != null) videoCutscene.videoSprite.bitmap.rate = playbackRate;

			// Finish callback
			if (!forMidSong)
			{
				function onVideoEnd()
				{
					if (!isDead && generatedMusic && PlayState.SONG.notes[Std.int(curStep / 16)] != null && !endingSong && !isCameraOnForcedPos)
					{
						moveCameraSection();
						FlxG.camera.snapToTarget();
					}
					videoCutscene = null;
					canPause = true;
					inCutscene = false;
					startAndEnd();
				}
				videoCutscene.finishCallback = onVideoEnd;
				videoCutscene.onSkip = onVideoEnd;
			}
			if (GameOverState.instance != null && isDead) GameOverState.instance.add(videoCutscene);
			else add(videoCutscene);

			if (playOnLoad)
				videoCutscene.play();
			return videoCutscene;
		}
		else
		{
			#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
			addTextToDebug("Video not found: " + fileName, FlxColor.RED);
			#else
			FlxG.log.error("Video not found: " + fileName);
			#end
			// Missing pre-song video must not softlock before the countdown.
			inCutscene = false;
			canPause = true;
			if(!forMidSong) startAndEnd();
		}
		#else
		FlxG.log.warn('Platform not supported!');
		startAndEnd();
		#end
		return null;
	}

	function startAndEnd()
	{
		if(endingSong)
			endSong();
		else
			startCountdown();
	}

	var dialogueCount:Int = 0;
	public var psychDialogue:DialogueBoxPsych;

	/**
	 * Load songs/<songFileName>/dialogue/dialogueSong.json (Pico format) or Psych dialogue.json.
	 * Returns true if dialogue was started (countdown must wait).
	 */
	public function tryStartSongDialogue():Bool
	{
		if(psychDialogue != null) return true;
		if(seenCutscene) return false;

		var folder:String = getCurrentSongBaseId();
		if(folder == null || folder.length < 1)
		{
			if(SONG != null && SONG.song != null)
				folder = Paths.formatToSongPath(SONG.song);
		}
		if(folder == null || folder.length < 1) return false;

		var raw:Dynamic = DialogueBoxPsych.loadRawForSong(folder);
		var file:DialogueFile = DialogueBoxPsych.loadForSong(folder);
		if(file == null || file.dialogue == null || file.dialogue.length < 1)
			return false;

		var music:String = null;
		if(raw != null)
			music = DialogueBoxPsych.getDialogueMusicFromRaw(raw);
		// Default soft BGM if none specified
		if(music == null || music.length < 1)
			music = 'breakfast';

		startDialogue(file, music);
		return psychDialogue != null;
	}

	public function startDialogue(dialogueFile:DialogueFile, ?song:String = null):Void
	{
		// TO DO: Make this more flexible, maybe?
		if(psychDialogue != null) return;

		if(dialogueFile.dialogue.length > 0) {
			inCutscene = true;
			psychDialogue = new DialogueBoxPsych(dialogueFile, song);
			psychDialogue.scrollFactor.set();
			if(endingSong) {
				psychDialogue.finishThing = function() {
					// Mark seen BEFORE clearing/countdown: startCountdown()
					// reopens the dialogue while seenCutscene is still false,
					// which looped skip -> dialogue -> skip forever.
					seenCutscene = true;
					psychDialogue = null;
					endSong();
				}
			} else {
				psychDialogue.finishThing = function() {
					seenCutscene = true;
					psychDialogue = null;
					startCountdown();
				}
			}
			psychDialogue.nextDialogueThing = startNextDialogue;
			psychDialogue.skipDialogueThing = skipDialogue;
			psychDialogue.cameras = [camHUD];
			add(psychDialogue);
		} else {
			FlxG.log.warn('Your dialogue file is badly formatted!');
			startAndEnd();
		}
	}

	var startTimer:FlxTimer;
	var finishTimer:FlxTimer = null;

	// For being able to mess with the sprites on Lua
	public var countdownReady:FlxSprite;
	public var countdownSet:FlxSprite;
	public var countdownGo:FlxSprite;
	public static var startOnTime:Float = 0;

	function cacheCountdown()
	{
		var introAlts:Array<String> = getCountdownImages();
		for (asset in introAlts) Paths.image(asset);

		Paths.sound(Note.resolveNoteStyleUiSound('countdownThree', 'intro3' + introSoundsSuffix));
		Paths.sound(Note.resolveNoteStyleUiSound('countdownTwo', 'intro2' + introSoundsSuffix));
		Paths.sound(Note.resolveNoteStyleUiSound('countdownOne', 'intro1' + introSoundsSuffix));
		Paths.sound(Note.resolveNoteStyleUiSound('countdownGo', 'introGo' + introSoundsSuffix));
	}

	function getCountdownImages():Array<String>
	{
		// Countdown images come from noteStyle (countdownTwo/One/Go). stageUI no longer used.
		var pixelUi:Bool = false;
		try { pixelUi = Note.noteStyleUsesPixel() || NoteData.noteStyle.allowPixel(); } catch(e:Dynamic) {}
		var introImagesArray:Array<String> = pixelUi
			? ['ui/countdown/pixel/ready-pixel', 'ui/countdown/pixel/set-pixel', 'ui/countdown/pixel/date-pixel']
			: ['ready', 'set', 'go'];

		return [
			Note.resolveNoteStyleUiAsset('countdownTwo', introImagesArray[0]),
			Note.resolveNoteStyleUiAsset('countdownOne', introImagesArray[1]),
			Note.resolveNoteStyleUiAsset('countdownGo', introImagesArray[2])
		];
	}

	function noteStyleUiScale(assetName:String, fallback:Float):Float
	{
		return Note.noteStyleUiScale(assetName, fallback);
	}

	function noteStyleUiAntialias(assetName:String):Bool
	{
		var stylePixel:Bool = Note.noteStyleUsesPixel() || Note.noteStyleUiIsPixel(assetName, false);
		return Preferences.data.antialiasing && !stylePixel;
	}

	function noteStyleUiPixelFallback():Bool
	{
		try {
			if(Note.noteStyleUsesPixel()) return true;
			if(NoteData.noteStyle != null && NoteData.noteStyle.allowPixel()) return true;
		} catch(e:Dynamic) {}
		return false;
	}

	// Claimed before scripts/stages run, so a re-entrant startCountdown()
	// (script, stage cutscene, dialogue/video finish racing) cannot start
	// a second countdown timer. Released only if a script stops it or a
	// dialogue takes over, so skip/restart paths can call it again.
	var countdownClaimed:Bool = false;

	public function startCountdown()
	{
		if(startedCountdown || countdownClaimed) return false;
		countdownClaimed = true;

		// Auto-load Pico dialogue: songs/<songFileName>/dialogue/dialogueSong.json
		if(!seenCutscene && psychDialogue == null && tryStartSongDialogue())
		{
			countdownClaimed = false; // dialogue finish will call again
			return false;
		}

		seenCutscene = true;
		inCutscene = false;
		var ret:Dynamic = callOnScripts('onStartCountdown', null, true);
		if(ret == LuaUtils.Function_Stop)
			countdownClaimed = false; // script postponed it; allow a later call
		if(ret != LuaUtils.Function_Stop) {
			if (skipCountdown || startOnTime > 0) skipArrowStartTween = true;

			canPause = true;
			generateStaticArrows(0);
			generateStaticArrows(1);
			generateExtraStrumlines();
			for (i in 0...playerStrums.length) {
				setOnScripts('defaultPlayerStrumX' + i, playerStrums.members[i].x);
				setOnScripts('defaultPlayerStrumY' + i, playerStrums.members[i].y);
			}
			for (i in 0...opponentStrums.length) {
				setOnScripts('defaultOpponentStrumX' + i, opponentStrums.members[i].x);
				setOnScripts('defaultOpponentStrumY' + i, opponentStrums.members[i].y);
				//if(Preferences.data.middleScroll) opponentStrums.members[i].visible = false;
			}

			startedCountdown = true;
			Conductor.songPosition = -Conductor.crochet * 5 + Conductor.offset;
			setOnScripts('startedCountdown', true);
			callOnScripts('onCountdownStarted');

			var swagCounter:Int = 0;
			if (startOnTime > 0) {
				clearNotesBefore(startOnTime);
				setSongTime(startOnTime - 350);
				return true;
			}
			else if (skipCountdown)
			{
				setSongTime(0);
				return true;
			}
			moveCameraSection();

			startTimer = new FlxTimer().start(Conductor.crochet / 1000 / playbackRate, function(tmr:FlxTimer)
			{
				characterBopper(tmr.loopsLeft);

				var introAlts:Array<String> = getCountdownImages();
				var tick:Countdown = THREE;

				switch (swagCounter)
				{
					case 0:
						FlxG.sound.play(Paths.sound(Note.resolveNoteStyleUiSound('countdownThree', 'intro3' + introSoundsSuffix)), 0.6);
						tick = THREE;
					case 1:
						countdownReady = createCountdownSprite(introAlts[0], noteStyleUiAntialias('countdownTwo'), noteStyleUiScale('countdownTwo', noteStyleUiPixelFallback() ? daPixelZoom : 1));
						FlxG.sound.play(Paths.sound(Note.resolveNoteStyleUiSound('countdownTwo', 'intro2' + introSoundsSuffix)), 0.6);
						tick = TWO;
					case 2:
						countdownSet = createCountdownSprite(introAlts[1], noteStyleUiAntialias('countdownOne'), noteStyleUiScale('countdownOne', noteStyleUiPixelFallback() ? daPixelZoom : 1));
						FlxG.sound.play(Paths.sound(Note.resolveNoteStyleUiSound('countdownOne', 'intro1' + introSoundsSuffix)), 0.6);
						tick = ONE;
					case 3:
						countdownGo = createCountdownSprite(introAlts[2], noteStyleUiAntialias('countdownGo'), noteStyleUiScale('countdownGo', noteStyleUiPixelFallback() ? daPixelZoom : 1));
						FlxG.sound.play(Paths.sound(Note.resolveNoteStyleUiSound('countdownGo', 'introGo' + introSoundsSuffix)), 0.6);
						tick = GO;
					case 4:
						tick = START;
				}

				if(!skipArrowStartTween)
				{
					notes.forEachAlive(function(note:Note) {
						if(Preferences.data.opponentStrums || isPlayerNote(note))
						{
							note.copyAlpha = false;
							note.alpha = note.multAlpha;
							if(Preferences.data.middleScroll && !isPlayerNote(note))
								note.alpha *= 0.35;
						}
					});
				}

				stagesFunc(function(stage:BaseStage) stage.countdownTick(tick, swagCounter));
				callOnLuas('onCountdownTick', [swagCounter]);
				callOnHScript('onCountdownTick', [tick, swagCounter]);

				swagCounter += 1;
			}, 5);
		}
		return true;
	}

	inline private function createCountdownSprite(image:String, antialias:Bool, scale:Float = 1):FlxSprite
	{
		var path:String = (image != null && image.trim().length > 0) ? image.trim() : 'ready';
		var graphic = safeUiGraphic(path, resolveCountdownFallbackName(path));
		var spr:FlxSprite = new FlxSprite();
		if(graphic != null)
			spr.loadGraphic(graphic);
		else
		{
			// Last resort: invisible placeholder (never HaxeFlixel logo)
			spr.makeGraphic(1, 1, 0x00000000);
			spr.visible = false;
		}
		spr.cameras = [camHUD];
		spr.scrollFactor.set();
		spr.updateHitbox();

		if (scale != 1 && graphic != null)
			spr.setGraphicSize(Std.int(spr.width * scale));

		spr.screenCenter();
		spr.antialiasing = antialias;
		var insertAt:Int = members.indexOf(noteGroup);
		if(insertAt < 0) insertAt = members.length;
		insert(insertAt, spr);
		FlxTween.tween(spr, {alpha: 0}, Conductor.crochet / 1000, {
			ease: FlxEase.cubeInOut,
			onComplete: function(twn:FlxTween)
			{
				remove(spr);
				spr.destroy();
			}
		});
		return spr;
	}

	/** Classic / pixel countdown fallbacks when noteStyle asset is missing. */
	function resolveCountdownFallbackName(path:String):String
	{
		var p:String = path != null ? path.toLowerCase() : '';
		var isSet:Bool = p.indexOf('set') >= 0;
		var isGo:Bool = p.indexOf('go') >= 0 || p.indexOf('date') >= 0;
		var pixel:Bool = noteStyleUiPixelFallback();
		if(pixel)
		{
			if(isSet) return 'ui/countdown/pixel/set-pixel';
			if(isGo) return 'ui/countdown/pixel/date-pixel';
			return 'ui/countdown/pixel/ready-pixel';
		}
		if(isSet) return 'set';
		if(isGo) return 'go';
		return 'ready';
	}

	/**
	 * Load UI graphic with fallbacks. Avoids null/tiny graphics that become the HaxeFlixel logo.
	 */
	function safeUiGraphic(primary:String, ?fallback:String):flixel.graphics.FlxGraphic
	{
		function tryPath(p:String):flixel.graphics.FlxGraphic
		{
			if(p == null || p.trim().length < 1) return null;
			var g = Paths.image(p.trim());
			if(g == null) return null;
			// Reject tiny placeholder / missing bitmap stubs
			try {
				if(g.width <= 2 && g.height <= 2) return null;
			} catch(e:Dynamic) { return null; }
			return g;
		}
		var g = tryPath(primary);
		if(g != null) return g;
		if(fallback != null && fallback != primary)
		{
			g = tryPath(fallback);
			if(g != null) return g;
		}
		// Extra classic names
		for (extra in ['ready', 'set', 'go', 'combo', 'num0', 'num1', 'num2', 'num3', 'num4', 'num5', 'num6', 'num7', 'num8', 'num9',
			'sick', 'good', 'bad', 'shit', 'ui/countdown/pixel/ready-pixel', 'ui/countdown/pixel/set-pixel', 'ui/countdown/pixel/date-pixel'])
		{
			if(primary != null && primary.toLowerCase().indexOf(extra.split('/').pop().split('-')[0]) >= 0)
			{
				g = tryPath(extra);
				if(g != null) return g;
			}
		}
		return null;
	}

	public function addBehindGF(obj:FlxBasic)
	{
		insert(members.indexOf(gfGroup), obj);
	}
	public function addBehindBF(obj:FlxBasic)
	{
		insert(members.indexOf(boyfriendGroup), obj);
	}
	public function addBehindDad(obj:FlxBasic)
	{
		insert(members.indexOf(dadGroup), obj);
	}

	public function clearNotesBefore(time:Float)
	{
		var i:Int = unspawnNotes.length - 1;
		while (i >= 0) {
			var daNote:Note = unspawnNotes[i];
			if(daNote.strumTime - 350 < time)
			{
				daNote.active = false;
				daNote.visible = false;
				daNote.ignoreNote = true;

				daNote.kill();
				unspawnNotes.remove(daNote);
				daNote.destroy();
			}
			--i;
		}

		i = notes.length - 1;
		while (i >= 0) {
			var daNote:Note = notes.members[i];
			if(daNote.strumTime - 350 < time)
			{
				daNote.active = false;
				daNote.visible = false;
				daNote.ignoreNote = true;
				invalidateNote(daNote);
			}
			--i;
		}
	}

	// fun fact: Dynamic Functions can be overriden by just doing this
	// `updateScore = function(miss:Bool = false) { ... }
	// its like if it was a variable but its just a function!
	// cool right? -Crow
	public dynamic function updateScore(miss:Bool = false, scoreBop:Bool = true)
	{
		var ret:Dynamic = callOnScripts('preUpdateScore', [miss], true);
		if (ret == LuaUtils.Function_Stop)
			return;

		updateScoreText();
		if (!miss && !cpuControlled && scoreBop)
			doScoreBop();

		callOnScripts('onUpdateScore', [miss]);
	}

	public dynamic function updateScoreText()
	{
		// MaxCombo on:  Score: 0 | Accuracy: ? | Rank: N/A (Misses shown in MaxCombo HUD)
		// MaxCombo off: Score: 0 | Misses: 0 | Accuracy: ? | Rank: N/A
		//                 Score: 1,900 | Misses: 2 | Accuracy: 98.50% | Rank: P+
		// Accuracy only:  Score | Misses | Accuracy
		// Rank only:      Score | Misses | Rank
		//
		// Accuracy % uses Psych Engine floorDecimal(ratingPercent * 100, 2)
		var hideMissesOnScore:Bool = false;
		try
		{
			hideMissesOnScore = Preferences.data.maxComboAppear;
		}
		catch(e:Dynamic)
		{
			hideMissesOnScore = false;
		}

		var style:String = resolveAccuracyStyle();
		var scoreStr:String = formatSongScore(songScore);

		var hasPlayed:Bool = (totalPlayed != 0);
		var acc:Float = hasPlayed ? ratingPercent : 0;

		// Psych: CoolUtil.floorDecimal(ratingPercent * 100, 2) → e.g. 98.50
		var accuracyLabel:String;
		var rankLabel:String;
		if (!hasPlayed)
		{
			accuracyLabel = 'Accuracy: ?';
			rankLabel = 'Rank: N/A';
		}
		else
		{
			var percent:Float = CoolUtil.floorDecimal(acc * 100, 2);
			accuracyLabel = 'Accuracy: ' + percent + '%';
			var rankStr:String = Rank.getRank(acc, songMisses);
			if (rankStr == null || rankStr.length < 1) rankStr = 'N/A';
			rankLabel = 'Rank: ' + rankStr;
		}

		var parts:Array<String> = ['Score: ' + scoreStr];
		if (!instakillOnMiss && !hideMissesOnScore)
			parts.push('Misses: ' + songMisses);

		if(hideMissesOnScore)
		{
			// MaxCombo HUD already shows Misses: Score | Accuracy | Rank
			parts.push(accuracyLabel);
			parts.push(rankLabel);
		}
		else switch (style)
		{
			case 'Rank':
				parts.push(rankLabel);
			case 'Accuracy':
				parts.push(accuracyLabel);
			default: // Both
				parts.push(accuracyLabel);
				parts.push(rankLabel);
		}
		scoreTxt.text = parts.join(' | ');
	}

	/** changeAccuracy / ScoreTextAccuracy → Both | Accuracy | Rank */
	function resolveAccuracyStyle():String
	{
		try
		{
			var raw:Dynamic = Reflect.field(Preferences.data, 'changeAccuracy');
			if(raw == null) raw = Reflect.field(Preferences.data, 'ScoreTextAccuracy');
			if(raw != null)
			{
				var s:String = Std.string(raw).trim().toLowerCase();
				if(s == 'rank') return 'Rank';
				if(s == 'accuracy') return 'Accuracy';
				if(s == 'both') return 'Both';
			}
		}
		catch(e:Dynamic) {}
		return 'Both';
	}

	/** Formats score with thousands separators: 1900 → "1,900" */
	public static function formatSongScore(score:Int):String
	{
		var negative:Bool = score < 0;
		var n:Int = negative ? -score : score;
		var s:String = Std.string(n);
		var out:String = '';
		var count:Int = 0;
		var i:Int = s.length;
		while(i > 0)
		{
			out = s.charAt(i - 1) + out;
			count++;
			i--;
			if(count % 3 == 0 && i > 0)
				out = ',' + out;
		}
		return negative ? ('-' + out) : out;
	}

	/**
	 * Base-game style hold score: while the player is holding a hit sustain,
	 * grant SCORE_HOLD_BONUS_PER_SECOND points each second (fractional per frame).
	 */
	function applyScoreHold(elapsed:Float):Void
	{
		if(cpuControlled || practiceMode || endingSong || !generatedMusic)
			return;
		if(elapsed <= 0) return;

		if(!isPlayerHoldingSustain())
			return;

		scoreHoldAccum += SCORE_HOLD_BONUS_PER_SECOND * elapsed * playbackRate;
		var whole:Int = Math.floor(scoreHoldAccum);
		if(whole <= 0) return;
		scoreHoldAccum -= whole;
		songScore += whole;
		updateScoreText();
	}

	/** True if player currently holds at least one active sustain that was hit. */
	function isPlayerHoldingSustain():Bool
	{
		if(notes == null) return false;
		for (n in notes)
		{
			if(n == null || !n.alive) continue;
			if(!isPlayerNote(n)) continue;
			if(!n.isSustainNote) continue;
			if(n.hitCausesMiss || n.ignoreNote) continue;
			// Hit head / previous pieces and still on-screen / holdable
			if(n.wasGoodHit && !n.tooLate)
				return true;
			// Parent was hit and this piece is the active trail
			if(n.parent != null && n.parent.wasGoodHit && !n.tooLate && n.canBeHit)
				return true;
		}
		return false;
	}

	public function setComboOffset(ratingX:Int = 0, ratingY:Int = 0, numbersX:Int = 0, numbersY:Int = 0):Void
	{
		Preferences.data.comboOffset[0] = ratingX;
		Preferences.data.comboOffset[1] = ratingY;
		Preferences.data.comboOffset[2] = numbersX;
		Preferences.data.comboOffset[3] = numbersY;
	}

	public dynamic function fullComboFunction()
	{
		var marvelouss:Int = getRatingHits('marvelous');
		var perfects:Int = getRatingHits('perfect');
		var sicks:Int = getRatingHits('sick');
		var goods:Int = getRatingHits('good');
		var bads:Int = getRatingHits('bad');
		var shits:Int = getRatingHits('shit');

		ratingFC = "";
		if(songMisses == 0)
		{
			if (bads > 0 || shits > 0) ratingFC = 'Very Bad!';
			else if (goods > 0) ratingFC = 'GFC';
			else if (sicks > 0) ratingFC = 'FC';
			else if (perfects > 0) ratingFC = 'PFC'
			else if (marvelouss > 0) ratingFC = 'MFC';
		}
		else {
			if (songMisses < 20) ratingFC = 'SDCB';
			else ratingFC = 'What?';
		}
	}

	function getRatingHits(name:String):Int
	{
		for(rating in ratingsData)
			if(rating != null && rating.name == name)
				return rating.hits;
		return 0;
	}

	public function doScoreBop():Void {
		if(!Preferences.data.scoreZoom)
			return;

		if(scoreTxtTween != null)
			scoreTxtTween.cancel();

		scoreTxt.scale.x = 1.075;
		scoreTxt.scale.y = 1.075;
		scoreTxtTween = FlxTween.tween(scoreTxt.scale, {x: 1, y: 1}, 0.2, {
			onComplete: function(twn:FlxTween) {
				scoreTxtTween = null;
			}
		});
	}

	public function setSongTime(time:Float)
	{
		if (!instMissing && FlxG.sound.music != null) FlxG.sound.music.pause();
		vocals.pause();
		opponentVocals.pause();

		if (!instMissing && FlxG.sound.music != null)
		{
			FlxG.sound.music.time = time - Conductor.offset;
			#if FLX_PITCH FlxG.sound.music.pitch = playbackRate; #end
			FlxG.sound.music.play();
		}

		if (vocals.length > 0 && time - Conductor.offset < vocals.length)
		{
			vocals.time = time - Conductor.offset;
			#if FLX_PITCH vocals.pitch = playbackRate; #end
			vocals.play();
		}
		else vocals.pause();

		if (opponentVocals.length > 0 && time - Conductor.offset < opponentVocals.length)
		{
			opponentVocals.time = time - Conductor.offset;
			#if FLX_PITCH opponentVocals.pitch = playbackRate; #end
			opponentVocals.play();
		}
		else opponentVocals.pause();
		Conductor.songPosition = time;
	}

	public function startNextDialogue() {
		dialogueCount++;
		callOnScripts('onNextDialogue', [dialogueCount]);
	}

	public function skipDialogue() {
		callOnScripts('onSkipDialogue', [dialogueCount]);
	}

	function startSong():Void
	{
		startingSong = false;

		if (!instMissing && inst != null && inst.length > 0)
		{
			@:privateAccess
			FlxG.sound.playMusic(inst._sound, 1, false);
			#if FLX_PITCH FlxG.sound.music.pitch = playbackRate; #end
			FlxG.sound.music.onComplete = finishSong.bind();
		}
		else
		{
			// No Inst: do not play a placeholder/beep and do not hook onComplete,
			// otherwise finishSong() fires immediately and the song ends at 0:00.
			instMissing = true;
			if (FlxG.sound.music != null) FlxG.sound.music.pause();
		}
		vocals.play();
		opponentVocals.play();

		setSongTime(Math.max(0, startOnTime - 500) + Conductor.offset);
		startOnTime = 0;

		if(paused) {
			//trace('Oopsie doopsie! Paused sound');
			if (FlxG.sound.music != null) FlxG.sound.music.pause();
			vocals.pause();
			opponentVocals.pause();
		}

		stagesFunc(function(stage:BaseStage) stage.startSong());

		// Song duration in a float, useful for the time left feature
		if (!instMissing && FlxG.sound.music != null && FlxG.sound.music.length > 0)
			songLength = FlxG.sound.music.length;
		else
		{
			// Fallback: last chart note + 2s, so time bar/ending still work without Inst
			songLength = 0;
			for (daNote in unspawnNotes)
				if (daNote != null && daNote.strumTime + daNote.sustainLength > songLength)
					songLength = daNote.strumTime + daNote.sustainLength;
			if (notes != null)
				notes.forEachAlive(function(daNote:Note) {
					if (daNote != null && daNote.strumTime + daNote.sustainLength > songLength)
						songLength = daNote.strumTime + daNote.sustainLength;
				});
			songLength += 2000;
		}
		FlxTween.tween(timeBar, {alpha: 1}, 0.5, {ease: FlxEase.circOut});
		FlxTween.tween(timeTxt, {alpha: 1}, 0.5, {ease: FlxEase.circOut});

		#if DISCORD_ALLOWED
		// Updating Discord Rich Presence (with Time Left)
		if(autoUpdateRPC) {
			var songDisplay:String = Song.getDisplayName(SONG, SONG.song);
			var iconKey:String = (iconP2 != null) ? iconP2.getCharacter() : null;
			var stateLine:String = DiscordClient.formatSongState(songDisplay, storyDifficultyText, songScore, songMisses, ratingPercent, ratingName);
			DiscordClient.changePresence(detailsText, stateLine, iconKey, true, songLength);
		}
		#end
		setOnScripts('songLength', songLength);
		callOnScripts('onSongStart');
	}

	private var noteTypes:Array<String> = [];
	private var eventsPushed:Array<String> = [];
	private var totalColumns: Int = 4;

	private function generateSong():Void
	{
		// FlxG.log.add(ChartParser.parse());
		var baseSpeed:Float = 1;
		if(PlayState.SONG != null)
		{
			baseSpeed = PlayState.SONG.speed;
			if(Math.isNaN(baseSpeed) || baseSpeed <= 0)
				baseSpeed = 1;
		}
		songSpeed = baseSpeed;
		songSpeedType = Preferences.getGameplaySetting('scrolltype');
		switch(songSpeedType)
		{
			case "multiplicative":
				songSpeed = baseSpeed * Preferences.getGameplaySetting('scrollspeed');
			case "constant":
				songSpeed = Preferences.getGameplaySetting('scrollspeed');
		}

		var songData = SONG;
		if(songData == null)
		{
			trace('[generateSong] SONG is null — cannot generate chart notes');
			generatedMusic = false;
			return;
		}
		if(!Math.isNaN(songData.bpm) && songData.bpm > 0)
			Conductor.bpm = songData.bpm;

		try Paths.applyAudioSuffixesFromSong(songData) catch(e:Dynamic) {}
		var songAssetId:String = getSongAudioId(songData.song, songData, storyDifficulty);
		curSong = songAssetId;

		vocals = new FlxSound();
		opponentVocals = new FlxSound();
		try
		{
			if (songData.needsVoices)
			{
				var bfVocalsFile:String = 'Player'; // Player-Vocals / Player-VocalsSuffix from metadata
				var dadVocalsFile:String = 'Opponent'; // Opponent-Vocals / Opponent-VocalsSuffix from metadata

				var playerVocals = Paths.voices(songAssetId, bfVocalsFile);
				vocals.loadEmbedded(playerVocals != null ? playerVocals : Paths.voices(songAssetId));
				
				var oppVocals = Paths.voices(songAssetId, dadVocalsFile);
				// Single Voices.ogg: both sides resolve to the same tracked
				// Sound; loading it twice doubles volume and breaks miss mute.
				if(oppVocals != null && oppVocals.length > 0 && oppVocals != playerVocals) opponentVocals.loadEmbedded(oppVocals);
			}
		}
		catch (e:Dynamic) {}

		#if FLX_PITCH
		vocals.pitch = playbackRate;
		opponentVocals.pitch = playbackRate;
		#end
		FlxG.sound.list.add(vocals);
		FlxG.sound.list.add(opponentVocals);

		inst = new FlxSound();
		instMissing = false;
		try
		{
			var instSound = Paths.inst(songAssetId, true, false);
			if (instSound != null && instSound.length > 0)
				inst.loadEmbedded(instSound);
			else
				instMissing = true;
		}
		catch (e:Dynamic) { instMissing = true; }
		if (instMissing)
			trace('[PlayState] Sem Inst para "' + songAssetId + '": a musica NAO vai encerrar em 0:00,'
				+ ' vai rodar pelo tempo do chart. Confira assets/songs/' + songAssetId + '/audio/Inst.ogg na build.');
		FlxG.sound.list.add(inst);

		notes = new FlxTypedGroup<Note>();
		noteGroup.add(notes);

		try
		{
			var eventsChart:SwagSong = null;
			for (eventChartName in getEventsChartCandidates(SONG, storyDifficulty))
			{
				try
				{
					eventsChart = Song.getChart(eventChartName, songName);
					if(eventsChart != null) break;
				}
				catch(e:Dynamic) {}
			}
			if(eventsChart != null && eventsChart.events != null)
			{
				for (event in eventsChart.events) //Event Notes
				{
					if(event == null || event[1] == null) continue;
					for (i in 0...event[1].length)
						makeEvent(event, i);
				}
			}
		}
		catch(e:Dynamic) {}

		var oldNote:Note = null;
		var sectionsData:Array<SwagSection> = (PlayState.SONG != null && PlayState.SONG.notes != null) ? PlayState.SONG.notes : [];
		var ghostNotesCaught:Int = 0;
		var daBpm:Float = Conductor.bpm;
	
		for (section in sectionsData)
		{
			if(section == null || section.sectionNotes == null) continue;
			if (section.changeBPM != null && section.changeBPM && section.bpm != null && daBpm != section.bpm)
				daBpm = section.bpm;

			for (i in 0...section.sectionNotes.length)
			{
				final songNotes: Array<Dynamic> = section.sectionNotes[i];
				var spawnTime: Float = songNotes[0];
				var rawNoteData: Int = Std.int(songNotes[1]);
				var holdLength: Float = songNotes[2];
				var noteType: String = !Std.isOfType(songNotes[3], String) ? Note.defaultNoteTypes[songNotes[3]] : songNotes[3];
				if (Math.isNaN(holdLength))
					holdLength = 0.0;
				if(noteType == null) noteType = '';

				// Extra Strumline mapping:
				//   note data  0-3  → player
				//   note data  4-7  → opponent
				//   note data  8-11 → extra line 0, 12-15 → line 1, ...
				// Also noteType: "ExtraStrumline", "Extra Strumline", "ExtraStrumline0", "Strumline 2"
				var extraIdx:Int = resolveExtraStrumIndex(rawNoteData, noteType);
				var noteColumn:Int;
				var gottaHitNote:Bool;

				if(extraIdx >= 0)
				{
					noteColumn = Std.int(Math.abs(rawNoteData) % totalColumns);
					gottaHitNote = isExtraStrumMustPress(extraIdx);
				}
				else
				{
					noteColumn = Std.int(rawNoteData % totalColumns);
					gottaHitNote = (rawNoteData < totalColumns);
				}

				if (i != 0) {
					// CLEAR ANY POSSIBLE GHOST NOTES
					for (evilNote in unspawnNotes) {
						var matches: Bool = (noteColumn == evilNote.noteData && gottaHitNote == evilNote.mustPress
							&& evilNote.noteType == noteType && evilNote.extraStrumIndex == extraIdx);
						if (matches && Math.abs(spawnTime - evilNote.strumTime) < flixel.math.FlxMath.EPSILON) {
							if (evilNote.tail.length > 0)
								for (tail in evilNote.tail)
								{
									tail.destroy();
									unspawnNotes.remove(tail);
								}
							evilNote.destroy();
							unspawnNotes.remove(evilNote);
							ghostNotesCaught++;
						}
					}
				}

				var swagNote:Note = new Note(spawnTime, noteColumn, oldNote);
				var isAlt: Bool = section.altAnim && !gottaHitNote;
				swagNote.gfNote = false; // GF camera is separate from GF notes/anims
				swagNote.animSuffix = isAlt ? "-Alt" : "";
				swagNote.mustPress = gottaHitNote;
				swagNote.extraStrumIndex = extraIdx;
				swagNote.sustainLength = holdLength;
				swagNote.reloadNote(Note.songArrowSkinForMustPress(swagNote.mustPress));
				swagNote.noteType = noteType;
	
				swagNote.scrollFactor.set();
				unspawnNotes.push(swagNote);

				var curStepCrochet:Float = 60 / daBpm * 1000 / 4.0;
				final roundSus:Int = Math.round(swagNote.sustainLength / curStepCrochet);
				if(roundSus > 0)
				{
					for (susNote in 0...roundSus)
					{
						oldNote = unspawnNotes[Std.int(unspawnNotes.length - 1)];

						var sustainNote:Note = new Note(spawnTime + (curStepCrochet * susNote), noteColumn, oldNote, true);
						sustainNote.animSuffix = swagNote.animSuffix;
						sustainNote.mustPress = swagNote.mustPress;
						sustainNote.gfNote = swagNote.gfNote;
						sustainNote.extraStrumIndex = swagNote.extraStrumIndex;
						sustainNote.reloadNote(Note.songArrowSkinForMustPress(sustainNote.mustPress));
						sustainNote.noteType = swagNote.noteType;
						sustainNote.scrollFactor.set();
						sustainNote.parent = swagNote;
						unspawnNotes.push(sustainNote);
						swagNote.tail.push(sustainNote);

						sustainNote.correctionOffset = swagNote.height / 2;
						if(!PlayState.isPixelStage)
						{
							if(oldNote.isSustainNote)
							{
								oldNote.scale.y *= Note.SUSTAIN_SIZE / oldNote.frameHeight;
								oldNote.scale.y /= playbackRate;
								oldNote.resizeByRatio(curStepCrochet / Conductor.stepCrochet);
							}

							if(Preferences.data.downScroll)
								sustainNote.correctionOffset = 0;
						}
						else if(oldNote.isSustainNote)
						{
							oldNote.scale.y /= playbackRate;
							oldNote.resizeByRatio(curStepCrochet / Conductor.stepCrochet);
						}

						if (sustainNote.mustPress) sustainNote.x += FlxG.width / 2; // general offset
						else if(Preferences.data.middleScroll)
						{
							sustainNote.x += 310;
							if(noteColumn > 1) //Up and Right
								sustainNote.x += FlxG.width / 2 + 25;
						}
					}
				}

				if (swagNote.mustPress)
				{
					swagNote.x += FlxG.width / 2; // general offset
				}
				else if(Preferences.data.middleScroll)
				{
					swagNote.x += 310;
					if(noteColumn > 1) //Up and Right
					{
						swagNote.x += FlxG.width / 2 + 25;
					}
				}
				if(!noteTypes.contains(swagNote.noteType))
					noteTypes.push(swagNote.noteType);

				oldNote = swagNote;
			}
		}
		var chartName:String = (SONG != null && SONG.song != null) ? SONG.song.toUpperCase() : 'UNKNOWN';
		trace('["$chartName" CHART INFO]: Ghost Notes Cleared: $ghostNotesCaught');
		// Chart events may be null after meta split / stripped charts
		if(songData != null && songData.events != null)
		{
			for (event in songData.events)
			{
				if(event == null || event[1] == null) continue;
				for (i in 0...event[1].length)
					makeEvent(event, i);
			}
		}

		unspawnNotes.sort(sortByTime);
		totalChartNotes = 0;
		for (n in unspawnNotes)
		{
			if(!n.isSustainNote) totalChartNotes++;
			// NoteEffects.lua (native, characterNoHoldAnimation): sustains don't restart sing anim
			else if(Preferences.data.characterNoHoldAnimation) n.noAnimation = true;
		}
		updateMaxComboHud();
		generatedMusic = true;
	}

	// called only once per different event (Used for precaching)
	function eventPushed(event:EventNote) {
		eventPushedUnique(event);
		if(eventsPushed.contains(event.event)) {
			return;
		}

		stagesFunc(function(stage:BaseStage) stage.eventPushed(event));
		eventsPushed.push(event.event);
	}

	// called by every event with the same name
	function eventPushedUnique(event:EventNote) {
		switch(event.event) {
			case "Change Character":
				var charType:Int = 0;
				switch(event.value1.toLowerCase()) {
					case 'gf' | 'girlfriend':
						charType = 2;
					case 'dad' | 'opponent':
						charType = 1;
					default:
						var val1:Null<Int> = Std.parseInt(event.value1);
						charType = val1 != null ? val1 : 0;
				}

				var newCharacter:String = event.value2;
				addCharacterToList(newCharacter, charType);

			case 'Play Sound':
				Paths.sound(event.value1); //Precache sound

			case 'Change Icon' | 'change icon':
				precacheHealthIcon(event.value2);

			case 'Change Stages' | 'Change Stage':
				var stageName:String = getStageNameFromEventValues(event.value1, event.value2);
				if(stageName.length > 0) {
					var stageData:StageFile = StageData.getStageFile(stageName);
					if(stageData != null && stageData.objects != null && stageData.objects.length > 0)
						for(data in stageData.objects) {
							var type:Dynamic = Reflect.getProperty(data, 'type');
							var image:Dynamic = Reflect.getProperty(data, 'image');
							if(image != null) {
								if(type == 'animatedSprite') Paths.getAtlas(image);
								else if(type == 'sprite') Paths.image(image);
							}
						}
				}
		}
		stagesFunc(function(stage:BaseStage) stage.eventPushedUnique(event));
	}

	function eventEarlyTrigger(event:EventNote):Float {
		var returnedValue:Null<Float> = callOnScripts('eventEarlyTrigger', [event.event, event.value1, event.value2, event.strumTime], true);
		if(returnedValue != null && returnedValue != 0) {
			return returnedValue;
		}

		switch(event.event) {
			case 'Kill Henchmen': //Better timing so that the kill sound matches the beat intended
				return 280; //Plays 280ms before the actual position
		}
		return 0;
	}

	public static function sortByTime(Obj1:Dynamic, Obj2:Dynamic):Int
		return FlxSort.byValues(FlxSort.ASCENDING, Obj1.strumTime, Obj2.strumTime);

	function makeEvent(event:Array<Dynamic>, i:Int)
	{
		var subEvent:EventNote = {
			strumTime: event[0] + Preferences.data.noteOffset,
			event: event[1][i][0],
			value1: event[1][i][1],
			value2: event[1][i][2]
		};
		eventNotes.push(subEvent);
		eventPushed(subEvent);
		callOnScripts('onModChartPushed', [subEvent.event, subEvent.value1 != null ? subEvent.value1 : '', subEvent.value2 != null ? subEvent.value2 : '', subEvent.strumTime]);
		#if HSCRIPT_ALLOWED
		callOnModchartXmlPushed(subEvent);
		#end
		callOnScripts('onEventPushed', [subEvent.event, subEvent.value1 != null ? subEvent.value1 : '', subEvent.value2 != null ? subEvent.value2 : '', subEvent.strumTime]);
	}

	public var skipArrowStartTween:Bool = false; //for lua
	private function generateStaticArrows(player:Int):Void
	{
		var strumLineX:Float = Preferences.data.middleScroll ? STRUM_X_MIDDLESCROLL : STRUM_X;
		var strumLineY:Float = Preferences.data.downScroll ? (FlxG.height - 150) : 50;
		for (i in 0...4)
		{
			// FlxG.log.add(i);
			var targetAlpha:Float = 1;
			var playerSide:Bool = (player == 1) == playsAsBF();
			if (!playerSide)
			{
				if(!Preferences.data.opponentStrums) targetAlpha = 0;
				else if(Preferences.data.middleScroll) targetAlpha = 0.35;
			}

			var babyArrow:StrumNote = new StrumNote(strumLineX, strumLineY, i, player);
			babyArrow.downScroll = Preferences.data.downScroll;
			if (!isStoryMode && !skipArrowStartTween)
			{
				//babyArrow.y -= 10;
				babyArrow.alpha = 0;
				FlxTween.tween(babyArrow, {/*y: babyArrow.y + 10,*/ alpha: targetAlpha}, 1, {ease: FlxEase.circOut, startDelay: 0.5 + (0.2 * i)});
			}
			else babyArrow.alpha = targetAlpha;

			if (player == 1)
				playerStrums.add(babyArrow);
			else
			{
				if(Preferences.data.middleScroll)
				{
					babyArrow.x += 310;
					if(i > 1) { //Up and Right
						babyArrow.x += FlxG.width / 2 + 25;
					}
				}
				opponentStrums.add(babyArrow);
			}

			strumLineNotes.add(babyArrow);
			babyArrow.playerPosition();
			if (opponentMode && Preferences.data.middleScroll)
			{
				// Like Codename Engine's centered fields: strumlines keep their sides,
				// only the controlled side (dad) is centered and the CPU side splits.
				// Without Middle Scroll, notes stay on their original sides.
				babyArrow.x += (player == 0) ? 330 : -330;
				if (i > 1)
					babyArrow.x += (player == 0) ? -(FlxG.width / 2 + 25) : (FlxG.width / 2 + 25);
			}
		}
	}

	/**
	 * Extra Strumlines (NMV-style).
	 * Chart: "extraStrumline": "1" (or number of lines)
	 * Files: songs/<songFileName>/charactersStrumlines/<character>.json
	 */
	/** Load JSON data early (before generateSong) without creating sprites yet */
	function preloadExtraStrumlineData():Void
	{
		extraStrumlineDataList = [];
		if(SONG == null) return;
		if(ExtraStrumlineData.getExtraStrumlineCount(SONG) < 1) return;

		var songFolder:String = getCurrentSongBaseId(SONG);
		if(songFolder == null || songFolder.length < 1)
			songFolder = Paths.formatToSongPath(SONG.song);

		var loaded:Array<ExtraStrumlineData> = ExtraStrumlineData.loadForSong(songFolder);
		if(loaded != null)
			extraStrumlineDataList = loaded;
		else
			extraStrumlineDataList = [];

		if(extraStrumlineDataList.length < 1)
			trace('[ExtraStrumline] Chart requests extra line(s) but no JSON in songs/' + songFolder + '/charactersStrumlines/');
	}

	function generateExtraStrumlines():Void
	{
		extraStrumlineGroups = [];

		if(SONG == null) return;
		var count:Int = ExtraStrumlineData.getExtraStrumlineCount(SONG);
		if(count < 1) return;

		if(extraStrumlineDataList == null || extraStrumlineDataList.length < 1)
			preloadExtraStrumlineData();

		var loaded:Array<ExtraStrumlineData> = extraStrumlineDataList;
		if(loaded == null || loaded.length < 1) return;

		// Cap to requested count (order = file list order)
		var maxLines:Int = Std.int(Math.min(count, loaded.length));
		var baseY:Float = Preferences.data.downScroll ? (FlxG.height - 150) : 50;
		var baseX:Float = Preferences.data.middleScroll ? STRUM_X_MIDDLESCROLL : STRUM_X;

		for (li in 0...maxLines)
		{
			var data:ExtraStrumlineData = loaded[li];
			if(data == null) continue;

			var group:FlxTypedGroup<StrumNote> = new FlxTypedGroup<StrumNote>();
			var strumCount:Int = data.strumCount > 0 ? data.strumCount : 4;
			var lanes:Array<Int> = (data.lanes != null && data.lanes.length > 0) ? data.lanes : [0, 1, 2, 3];
			while(lanes.length < strumCount)
				lanes.push(lanes.length % 4);

			var lineX:Float = baseX + data.x;
			var lineY:Float = baseY + data.y;
			// Extra lines sit slightly offset so they don't fully overlap player/opponent
			if(Math.abs(data.x) < 0.01 && Math.abs(data.y) < 0.01)
			{
				lineY += Preferences.data.downScroll ? -40 * (li + 1) : 40 * (li + 1);
			}

			var playerFlag:Int = data.mustPress ? 1 : 0;
			var targetAlpha:Float = data.visible ? (data.alpha > 0 ? data.alpha : 1) : 0;

			for (i in 0...strumCount)
			{
				var lane:Int = lanes[i % lanes.length];
				if(lane < 0) lane = 0;
				if(lane > 3) lane = lane % 4;

				var babyArrow:StrumNote = new StrumNote(lineX, lineY, lane, playerFlag);
				babyArrow.downScroll = Preferences.data.downScroll;
				babyArrow.alpha = 0;

				if(data.scale > 0 && data.scale != 1)
				{
					babyArrow.scale.x *= data.scale / 0.7; // StrumNote already applies ~0.7
					babyArrow.scale.y *= data.scale / 0.7;
					babyArrow.updateHitbox();
				}

				if (!isStoryMode && !skipArrowStartTween)
				{
					FlxTween.tween(babyArrow, {alpha: targetAlpha}, 1, {ease: FlxEase.circOut, startDelay: 0.5 + (0.2 * i) + (0.15 * li)});
				}
				else babyArrow.alpha = targetAlpha;

				babyArrow.playerPosition();
				// Apply X offset after playerPosition so layout stays consistent
				if(Math.abs(data.x) > 0.01)
					babyArrow.x += data.x;
				if(Math.abs(data.y) > 0.01)
					babyArrow.y = lineY;

				group.add(babyArrow);
				strumLineNotes.add(babyArrow);
			}

			extraStrumlineGroups.push(group);
			if(noteGroup != null)
				noteGroup.add(group);

			// Script access: defaultExtraStrum0X0, etc.
			for (i in 0...group.length)
			{
				var spr:StrumNote = group.members[i];
				if(spr == null) continue;
				setOnScripts('defaultExtraStrum' + li + 'X' + i, spr.x);
				setOnScripts('defaultExtraStrum' + li + 'Y' + i, spr.y);
			}
			setOnScripts('extraStrumline' + li + 'Character', data.character);
			setOnScripts('extraStrumline' + li + 'MustPress', data.mustPress);

			trace('[ExtraStrumline] Loaded line ' + li + ' for character "' + data.character + '" (' + strumCount + ' strums)');
		}

		setOnScripts('extraStrumlineCount', extraStrumlineGroups.length);
	}

	/** Map chart note index / noteType → extra strumline index (-1 = none) */
	function resolveExtraStrumIndex(rawNoteData:Int, noteType:String):Int
	{
		// noteType: ExtraStrumline, Extra Strumline, ExtraStrumline0, Strumline 2, etc.
		if(noteType != null && noteType.length > 0)
		{
			var t:String = noteType.trim().toLowerCase();
			t = StringTools.replace(t, ' ', '');
			t = StringTools.replace(t, '_', '');
			t = StringTools.replace(t, '-', '');
			if(StringTools.startsWith(t, 'extrastrumline') || StringTools.startsWith(t, 'strumline') || t == 'extrastrum')
			{
				var numStr:String = '';
				var i:Int = t.length - 1;
				while(i >= 0 && t.charCodeAt(i) >= 48 && t.charCodeAt(i) <= 57)
				{
					numStr = t.charAt(i) + numStr;
					i--;
				}
				if(numStr.length > 0)
				{
					var n:Null<Int> = Std.parseInt(numStr);
					if(n != null && n >= 0) return n;
				}
				return 0;
			}
		}

		// note data 8+ → extra lines (8-11 = 0, 12-15 = 1, ...)
		if(rawNoteData >= totalColumns * 2)
		{
			var idx:Int = Std.int(Math.floor(rawNoteData / totalColumns) - 2);
			if(idx < 0) idx = 0;
			return idx;
		}
		return -1;
	}

	function isExtraStrumMustPress(extraIndex:Int):Bool
	{
		if(extraStrumlineDataList != null && extraIndex >= 0 && extraIndex < extraStrumlineDataList.length)
		{
			var d:ExtraStrumlineData = extraStrumlineDataList[extraIndex];
			if(d != null) return d.mustPress == true;
		}
		return false;
	}

	/** Player / Opponent / Extra group for a note */
	public function getStrumGroupForNote(note:Note):FlxTypedGroup<StrumNote>
	{
		if(note == null) return playerStrums;
		if(note.extraStrumIndex >= 0)
		{
			var grp = getExtraStrumline(note.extraStrumIndex);
			if(grp != null) return grp;
		}
		return note.mustPress ? playerStrums : opponentStrums;
	}

	/** Returns extra strum group by index, or null */
	public function getExtraStrumline(index:Int):FlxTypedGroup<StrumNote>
	{
		if(extraStrumlineGroups == null || index < 0 || index >= extraStrumlineGroups.length)
			return null;
		return extraStrumlineGroups[index];
	}

	override function openSubState(SubState:FlxSubState)
	{
		stagesFunc(function(stage:BaseStage) stage.openSubState(SubState));
		if (paused)
		{
			if (FlxG.sound.music != null)
			{
				FlxG.sound.music.pause();
				vocals.pause();
				opponentVocals.pause();
			}
			FlxTimer.globalManager.forEach(function(tmr:FlxTimer) if(!tmr.finished) tmr.active = false);
			FlxTween.globalManager.forEach(function(twn:FlxTween) if(!twn.finished) twn.active = false);
		}

		super.openSubState(SubState);
	}

	public var canResync:Bool = true;
	override function closeSubState()
	{
		super.closeSubState();
		
		stagesFunc(function(stage:BaseStage) stage.closeSubState());
		if (paused)
		{
			if (FlxG.sound.music != null && !startingSong && canResync)
			{
				resyncVocals();
			}
			FlxTimer.globalManager.forEach(function(tmr:FlxTimer) if(!tmr.finished) tmr.active = true);
			FlxTween.globalManager.forEach(function(twn:FlxTween) if(!twn.finished) twn.active = true);

			paused = false;
			callOnScripts('onResume');
			resetRPC(startTimer != null && startTimer.finished);
		}
	}

	override public function onFocus():Void
	{
		super.onFocus();
		#if DISCORD_ALLOWED
		if (!paused && health > 0)
		{
			resetRPC(Conductor.songPosition > 0.0);
		}
		#end
	}

	override public function onFocusLost():Void
	{
		super.onFocusLost();
		// Pausable cutscenes/dialogue (V-Slice): losing focus opens the pause
		// menu for the video, dialogue or scripted cutscene in progress.
		// The flag is consumed on the next update, so it also works when
		// FlxG.autoPause froze the game while unfocused.
		if (!paused && subState == null && Preferences.data.gameAutoPuase)
		{
			#if VIDEOS_ALLOWED
			if (videoCutscene != null)
				videoCutscene.forcePause = true;
			else
			#end
			if (psychDialogue != null)
				psychDialogue.forcePause = true;
			else if (inCutscene && CutsceneHandler.activeInstance != null)
				CutsceneHandler.activeInstance.forcePause = true;
		}
		#if DISCORD_ALLOWED
		if (!paused && health > 0 && autoUpdateRPC)
		{
			var songDisplay:String = Song.getDisplayName(SONG, SONG.song);
			var iconKey:String = (iconP2 != null) ? iconP2.getCharacter() : null;
			var stateLine:String = DiscordClient.formatSongState(songDisplay, storyDifficultyText, songScore, songMisses, ratingPercent, ratingName);
			DiscordClient.changePresence(detailsPausedText, stateLine, iconKey);
		}
		#end
	}

	// Updating Discord Rich Presence.
	public var autoUpdateRPC:Bool = true; //performance setting for custom RPC things
	function resetRPC(?showTime:Bool = false)
	{
		#if DISCORD_ALLOWED
		if(!autoUpdateRPC) return;

		var songDisplay:String = Song.getDisplayName(SONG, SONG.song);
		var iconKey:String = (iconP2 != null) ? iconP2.getCharacter() : null;
		var rankStr:String = (ratingName != null && ratingName.length > 0) ? ratingName : '?';
		var acc:Float = ratingPercent;
		var stateLine:String = DiscordClient.formatSongState(songDisplay, storyDifficultyText, songScore, songMisses, acc, rankStr);

		if (showTime)
			DiscordClient.changePresence(detailsText, stateLine, iconKey, true, songLength - Conductor.songPosition - Preferences.data.noteOffset);
		else
			DiscordClient.changePresence(detailsText, stateLine, iconKey);
		#end
	}

	function resyncVocals():Void
	{
		if(finishTimer != null || instMissing || FlxG.sound.music == null) return;

		trace('resynced vocals at ' + Math.floor(Conductor.songPosition));

		FlxG.sound.music.play();
		#if FLX_PITCH FlxG.sound.music.pitch = playbackRate; #end
		Conductor.songPosition = FlxG.sound.music.time + Conductor.offset;

		var checkVocals = [vocals, opponentVocals];
		for (voc in checkVocals)
		{
			if (voc != null && voc.length > 0 && FlxG.sound.music.time < voc.length)
			{
				voc.time = FlxG.sound.music.time;
				#if FLX_PITCH voc.pitch = playbackRate; #end
				voc.play();
			}
			else voc.pause();
		}
	}

	public var paused:Bool = false;
	public var canReset:Bool = true;
	var startedCountdown:Bool = false;
	var canPause:Bool = true;
	var freezeCamera:Bool = false;
	var allowDebugKeys:Bool = true;

	override public function update(elapsed:Float)
	{
		if(!inCutscene && !paused && !freezeCamera) {
			FlxG.camera.followLerp = 0.04 * cameraSpeed * playbackRate;
			var idleAnim:Bool = (boyfriend.getAnimationName().startsWith('idle') || boyfriend.getAnimationName().startsWith('danceLeft') || boyfriend.getAnimationName().startsWith('danceRight'));
			if(!startingSong && !endingSong && idleAnim) {
				boyfriendIdleTime += elapsed;
				if(boyfriendIdleTime >= 0.15) { // Kind of a mercy thing for making the achievement easier to get as it's apparently frustrating to some playerss
					boyfriendIdled = true;
				}
			} else {
				boyfriendIdleTime = 0;
			}
		}
		else FlxG.camera.followLerp = 0;
		callOnScripts('onUpdate', [elapsed]);

		super.update(elapsed);

		setOnScripts('curDecStep', curDecStep);
		setOnScripts('curDecBeat', curDecBeat);

		if(botplayTxt != null && botplayTxt.visible) {
			botplayTxt.text = getPlayModeDisplayText();
			botplaySine += 180 * elapsed;
			botplayTxt.alpha = 1 - Math.sin((Math.PI * botplaySine) / 180);
		}

		if ((controls.PAUSE#if (mobile || TOUCH_CONTROLS_ALLOWED) || (touchPad != null && touchPad.buttonP != null && touchPad.buttonP.justPressed) || (hitbox != null && hitbox.buttonExtra != null && hitbox.buttonExtra.justPressed)#end#if android || FlxG.android.justReleased.BACK#end) && startedCountdown && canPause && subState == null && !paused)
		{
			var ret:Dynamic = callOnScripts('onPause', null, true);
			if(ret != LuaUtils.Function_Stop) {
				openPauseMenu();
			}
		}

		if(!endingSong && !inCutscene && allowDebugKeys)
		{
			if (controls.justPressed('debug_1'))
				openChartEditor();
			else if (controls.justPressed('debug_2'))
				openStageEditor();
		}

		if (healthBar.bounds.max != null && health > healthBar.bounds.max)
			health = healthBar.bounds.max;

		updateIconsScale(elapsed);
		updateIconsPosition();

		if (startedCountdown && !paused)
		{
			Conductor.songPosition += elapsed * 1000 * playbackRate;
			if (!instMissing && FlxG.sound.music != null && Conductor.songPosition >= Conductor.offset)
			{
				Conductor.songPosition = FlxMath.lerp(FlxG.sound.music.time + Conductor.offset, Conductor.songPosition, Math.exp(-elapsed * 5));
				var timeDiff:Float = Math.abs((FlxG.sound.music.time + Conductor.offset) - Conductor.songPosition);
				if (timeDiff > 1000 * playbackRate)
					Conductor.songPosition = Conductor.songPosition + 1000 * FlxMath.signOf(timeDiff);
			}
		}

		if (instMissing && !startingSong && !endingSong && !paused && songLength > 0
			&& Conductor.songPosition >= songLength)
			finishSong();

		if (startingSong)
		{
			if (startedCountdown && Conductor.songPosition >= Conductor.offset)
				startSong();
			else if(!startedCountdown)
				Conductor.songPosition = -Conductor.crochet * 5 + Conductor.offset;
		}
		else if (!paused && updateTime)
		{
			var curTime:Float = Math.max(0, Conductor.songPosition - Preferences.data.noteOffset);
			if(songLength > 0)
				songPercent = (curTime / songLength);
			else
				songPercent = 0;

			var elapsedSec:Int = Math.floor(curTime / 1000);
			if(elapsedSec < 0) elapsedSec = 0;
			var totalSec:Int = Math.floor(songLength / 1000);
			if(totalSec < 0) totalSec = 0;
			var leftSec:Int = totalSec - elapsedSec;
			if(leftSec < 0) leftSec = 0;

			// Legacy prefs
			var barType:String = Preferences.data.timeBarType;
			if(barType == 'Time Elapsed')
				barType = 'Default';
			else if(barType == 'Time Left')
				barType = 'Combined';

			switch(barType)
			{
				case 'Default':
					// Engine default: elapsed / total  →  0:04 / 2:19
					timeTxt.text = FlxStringUtil.formatTime(elapsedSec, false) + ' / ' + FlxStringUtil.formatTime(totalSec, false);
				case 'Combined':
					// Song Name + (Time Elapsed)  →  Lit Up (0:04)
					var songTitle:String = Song.getDisplayName(SONG, SONG.song);
					timeTxt.text = songTitle + ' (' + FlxStringUtil.formatTime(elapsedSec, false) + ')';
				case 'Percentage':
					var percent:Int = Math.floor(FlxMath.bound(songPercent, 0, 1) * 100);
					timeTxt.text = percent + '%';
				case 'Song Name': // legacy
					timeTxt.text = Song.getDisplayName(SONG, SONG.song);
				default:
					timeTxt.text = FlxStringUtil.formatTime(elapsedSec, false) + ' / ' + FlxStringUtil.formatTime(totalSec, false);
			}
		}

		// Base FNF scoreHold while sustaining
		applyScoreHold(elapsed);

		if (camZooming)
		{
			FlxG.camera.zoom = FlxMath.lerp(defaultCamZoom, FlxG.camera.zoom, Math.exp(-elapsed * 3.125 * camZoomingDecay * playbackRate));
			camHUD.zoom = FlxMath.lerp(1, camHUD.zoom, Math.exp(-elapsed * 3.125 * camZoomingDecay * playbackRate));
		}

		FlxG.watch.addQuick("secShit", curSection);
		FlxG.watch.addQuick("beatShit", curBeat);
		FlxG.watch.addQuick("stepShit", curStep);

		// RESET = Quick Game Over Screen
		if (!Preferences.data.noReset && controls.RESET && canReset && !inCutscene && startedCountdown && !endingSong)
		{
			health = playsAsBF() ? 0 : ((healthBar != null && healthBar.bounds != null && healthBar.bounds.max != null) ? healthBar.bounds.max : 2);
			trace("RESET = True");
		}
		doDeathCheck();

		if (unspawnNotes[0] != null)
		{
			var time:Float = spawnTime * playbackRate;
			if(songSpeed < 1) time /= songSpeed;
			if(unspawnNotes[0].multSpeed < 1) time /= unspawnNotes[0].multSpeed;

			while (unspawnNotes.length > 0 && unspawnNotes[0].strumTime - Conductor.songPosition < time)
			{
				var dunceNote:Note = unspawnNotes[0];
				notes.insert(0, dunceNote);
				dunceNote.spawned = true;

				callOnLuas('onSpawnNote', [notes.members.indexOf(dunceNote), dunceNote.noteData, dunceNote.noteType, dunceNote.isSustainNote, dunceNote.strumTime]);
				callOnHScript('onSpawnNote', [dunceNote]);

				var index:Int = unspawnNotes.indexOf(dunceNote);
				unspawnNotes.splice(index, 1);
			}
		}

		if (generatedMusic)
		{
			if(!inCutscene)
			{
				if(!cpuControlled)
					keysCheck();
				else
					playerDance();

				if(notes.length > 0)
				{
					if(startedCountdown)
					{
						var fakeCrochet:Float = (60 / SONG.bpm) * 1000;
						var i:Int = 0;
						while(i < notes.length)
						{
							var daNote:Note = notes.members[i];
							if(daNote == null) continue;

							var strumGroup:FlxTypedGroup<StrumNote> = getStrumGroupForNote(daNote);
							var strum:StrumNote = null;
							if(strumGroup != null)
								strum = strumGroup.members[daNote.noteData];
							if(strum != null)
								daNote.followStrumNote(strum, fakeCrochet, songSpeed / playbackRate);

							var playerNote:Bool = isPlayerNote(daNote);
							if(playerNote)
							{
								// Botplay on the side the player controls (BF or Opponent)
								if(cpuControlled && !daNote.blockHit && daNote.canBeHit && (daNote.isSustainNote || daNote.strumTime <= Conductor.songPosition))
									goodNoteHit(daNote);
							}
							else
							{
								// CPU side (BF when Opponent Mode) — auto-hit when note reaches strum
								if(!daNote.hitByOpponent && !daNote.ignoreNote && !daNote.blockHit
									&& (daNote.wasGoodHit || daNote.strumTime <= Conductor.songPosition))
								{
									if(!daNote.isSustainNote || daNote.wasGoodHit || (daNote.prevNote != null && (daNote.prevNote.wasGoodHit || daNote.prevNote.hitByOpponent)) || (daNote.parent != null && (daNote.parent.wasGoodHit || daNote.parent.hitByOpponent)))
										opponentNoteHit(daNote);
								}
							}

							if(strum != null && daNote.isSustainNote && strum.sustainReduce) daNote.clipToStrumNote(strum);

							// Kill extremely late notes and cause misses
							if (Conductor.songPosition - daNote.strumTime > noteKillOffset)
							{
								if (playerNote && !cpuControlled && !daNote.ignoreNote && !endingSong && (daNote.tooLate || !daNote.wasGoodHit))
									noteMiss(daNote);

								daNote.active = daNote.visible = false;
								invalidateNote(daNote);
							}
							if(daNote.exists) i++;
						}
					}
					else
					{
						notes.forEachAlive(function(daNote:Note)
						{
							daNote.canBeHit = false;
							daNote.wasGoodHit = false;
						});
					}
				}
			}
			checkEventNote();
		}

		#if debug
		if(!endingSong && !startingSong) {
			if (FlxG.keys.justPressed.ONE) {
				KillNotes();
				FlxG.sound.music.onComplete();
			}
			if(FlxG.keys.justPressed.TWO) { //Go 10 seconds into the future :O
				setSongTime(Conductor.songPosition + 10000);
				clearNotesBefore(Conductor.songPosition);
			}
		}
		#end

		setOnScripts('botPlay', cpuControlled);
		setOnScripts('opponentMode', opponentMode);
		setOnScripts('playingAsBF', playsAsBF());
		callOnScripts('onUpdatePost', [elapsed]);
	}

	// Health icon updaters
	public dynamic function updateIconsScale(elapsed:Float)
	{
		var mult:Float = FlxMath.lerp(1, iconP1.scale.x, Math.exp(-elapsed * 9 * playbackRate));
		iconP1.scale.set(mult, mult);
		iconP1.updateHitbox();

		var mult:Float = FlxMath.lerp(1, iconP2.scale.x, Math.exp(-elapsed * 9 * playbackRate));
		iconP2.scale.set(mult, mult);
		iconP2.updateHitbox();
	}

	public dynamic function updateIconsPosition()
	{
		var iconOffset:Int = 26;
		iconP1.x = healthBar.barCenter + (150 * iconP1.scale.x - 150) / 2 - iconOffset;
		iconP2.x = healthBar.barCenter - (150 * iconP2.scale.x) / 2 - iconOffset * 2;
	}

	var iconsAnimations:Bool = true;
	function set_health(value:Float):Float // You can alter how icon animations work here
	{
		value = FlxMath.roundDecimal(value, 5); //Fix Float imprecision
		if(!iconsAnimations || healthBar == null || !healthBar.enabled || healthBar.valueFunction == null)
		{
			health = value;
			return health;
		}

		// update health bar
		health = value;
		var newPercent:Null<Float> = FlxMath.remapToRange(FlxMath.bound(healthBar.valueFunction(), healthBar.bounds.min, healthBar.bounds.max), healthBar.bounds.min, healthBar.bounds.max, 0, 100);
		healthBar.percent = (newPercent != null ? newPercent : 0);

		if(iconP1 != null) iconP1.updateHealthState(healthBar.percent, false);
		if(iconP2 != null) iconP2.updateHealthState(healthBar.percent, true);
		return health;
	}

	function openPauseMenu()
	{
		if(subState != null || paused) return;
		FlxG.camera.followLerp = 0;
		persistentUpdate = false;
		persistentDraw = true;
		paused = true;

		if(FlxG.sound.music != null) {
			FlxG.sound.music.pause();
			vocals.pause();
			opponentVocals.pause();
		}
		if(!cpuControlled)
		{
			for (note in getPlayerStrums())
				if(note.animation.curAnim != null && note.animation.curAnim.name != 'static')
				{
					note.playAnim('static');
					note.resetAnim = 0;
				}
		}
		openSubState(new PauseMenuState());

		#if DISCORD_ALLOWED
		if(autoUpdateRPC) {
			var songDisplay:String = Song.getDisplayName(SONG, SONG.song);
			var iconKey:String = (iconP2 != null) ? iconP2.getCharacter() : null;
			var stateLine:String = DiscordClient.formatSongState(songDisplay, storyDifficultyText, songScore, songMisses, ratingPercent, ratingName);
			DiscordClient.changePresence(detailsPausedText, stateLine, iconKey);
		}
		#end
	}

	public static function playsAsBF():Bool
		return !opponentMode;

	/** Reads chart opponentMode whether stored as Bool or String */
	public static function isSongOpponentModeFlag(?song:SwagSong = null):Bool
	{
		if(song == null) song = SONG;
		if(song == null) return false;
		var raw:Dynamic = Reflect.field(song, 'opponentMode');
		if(raw == true || raw == false) return raw == true;
		if(raw == null) return false;
		var s:String = Std.string(raw).trim().toLowerCase();
		return s == 'true' || s == '1' || s == 'on' || s == 'yes';
	}

	/** Gameplay Changers: opponentplay / opponentmode / playasopponent */
	public static function readOpponentModeSetting():Bool
	{
		try
		{
			for (key in ['opponentplay', 'opponentmode', 'playasopponent', 'opponent'])
			{
				var value:Dynamic = Preferences.getGameplaySetting(key);
				if(value == true || value == 'true' || value == 1 || value == '1')
					return true;
			}
		}
		catch(e:Dynamic) {}
		return false;
	}

	public static function isPlayerNote(note:Note):Bool
		return note != null && isPlayerNoteSide(note.mustPress);

	public static function isPlayerNoteSide(mustPress:Bool):Bool
		return mustPress == playsAsBF();

	public function getPlayerStrums():FlxTypedGroup<StrumNote>
		return playsAsBF() ? playerStrums : opponentStrums;

	public function getOpponentStrums():FlxTypedGroup<StrumNote>
		return playsAsBF() ? opponentStrums : playerStrums;

	public function getPlayerCharacter():Character
		return playsAsBF() ? boyfriend : dad;

	function getOpponentCharacter():Character
		return playsAsBF() ? dad : boyfriend;

	function getPlayerVocals():FlxSound
		return (!playsAsBF() && opponentVocals != null && opponentVocals.length > 0) ? opponentVocals : vocals;

	function getOpponentVocals():FlxSound
		return (playsAsBF() && opponentVocals != null && opponentVocals.length > 0) ? opponentVocals : vocals;

	function getPlayModeText():String
		return Language.getPhrase("Pico Bot").toUpperCase();

	function showPlayModeText():Bool
		return cpuControlled || opponentMode;

	function getPlayModeDisplayText():String
	{
		if(cpuControlled && opponentMode)
			return 'BOTPLAY + OPPONENT';
		if(opponentMode)
			return 'OPPONENT MODE';
		if(cpuControlled)
			return getPlayModeText();
		return '';
	}

	function addPlayerHealth(value:Float):Float
	{
		if(playsAsBF())
			health += value;
		else
			health -= value;
		return health;
	}

	function subtractPlayerHealth(value:Float):Float
	{
		if(playsAsBF())
			health -= value;
		else
			health += value;
		return health;
	}

	function openChartEditor()
	{
		canResync = false;
		FlxG.camera.followLerp = 0;
		persistentUpdate = false;
		chartingMode = true;
		paused = true;
		FlxG.mouse.visible = true;

		if(FlxG.sound.music != null)
			FlxG.sound.music.stop();
		if(vocals != null)
			vocals.pause();
		if(opponentVocals != null)
			opponentVocals.pause();

		#if DISCORD_ALLOWED
		DiscordClient.changePresence("Chart Editor", null, null, true);
		DiscordClient.resetClientID();
		#end

		// Preserve editor session (loaded chart) after playtest
		MusicBeatState.switchState(new ChartingState(false));
	}

	function openCharacterEditor()
	{
		canResync = false;
		FlxG.camera.followLerp = 0;
		persistentUpdate = false;
		paused = true;

		if(FlxG.sound.music != null)
			FlxG.sound.music.stop();
		if(vocals != null)
			vocals.pause();
		if(opponentVocals != null)
			opponentVocals.pause();

		#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end
		MusicBeatState.switchState(new CharacterEditorState(SONG.opponent));
	}

	function openStageEditor()
	{
		canResync = false;
		FlxG.camera.followLerp = 0;
		persistentUpdate = false;
		paused = true;

		if(FlxG.sound.music != null)
			FlxG.sound.music.stop();
		if(vocals != null)
			vocals.pause();
		if(opponentVocals != null)
			opponentVocals.pause();

		#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end
		MusicBeatState.switchState(new StageEditorState(curStage));
	}

	public var isDead:Bool = false; //Don't mess with this on Lua!!!
	public var gameOverTimer:FlxTimer;
	function doDeathCheck(?skipHealthCheck:Bool = false) {
		var maxHealth:Float = (healthBar != null && healthBar.bounds != null && healthBar.bounds.max != null) ? healthBar.bounds.max : 2;
		var playerDead:Bool = skipHealthCheck && instakillOnMiss;
		if(!playerDead)
			playerDead = playsAsBF() ? health <= 0 : health >= maxHealth;

		if (playerDead && !practiceMode && !isDead && gameOverTimer == null)
		{
			var ret:Dynamic = callOnScripts('onGameOver', null, true);
			if(ret != LuaUtils.Function_Stop)
			{
				FlxG.animationTimeScale = 1;
				var playerCharacter:Character = getPlayerCharacter();
				if(playerCharacter == null) playerCharacter = boyfriend;
				playerCharacter.stunned = true;
				deathCounter++;

				paused = true;
				canResync = false;
				canPause = false;
				#if VIDEOS_ALLOWED
				if(videoCutscene != null)
				{
					videoCutscene.destroy();
					videoCutscene = null;
				}
				#end

				persistentUpdate = false;
				persistentDraw = false;
				FlxTimer.globalManager.clear();
				FlxTween.globalManager.clear();
				FlxG.camera.setFilters([]);

				if(GameOverState.deathDelay > 0)
				{
					gameOverTimer = new FlxTimer().start(GameOverState.deathDelay, function(_)
					{
						vocals.stop();
						opponentVocals.stop();
						FlxG.sound.music.stop();
						openSubState(new GameOverState(playerCharacter));
						gameOverTimer = null;
					});
				}
				else
				{
					vocals.stop();
					opponentVocals.stop();
					FlxG.sound.music.stop();
					openSubState(new GameOverState(playerCharacter));
				}

				#if DISCORD_ALLOWED
				// Game Over doesn't get his its variable because it's only used here
				if(autoUpdateRPC) {
					var songDisplay:String = Song.getDisplayName(SONG, SONG.song);
					var iconKey:String = (iconP2 != null) ? iconP2.getCharacter() : null;
					var stateLine:String = DiscordClient.formatSongState(songDisplay, storyDifficultyText, songScore, songMisses, ratingPercent, ratingName);
					DiscordClient.changePresence("Game Over - " + detailsText, stateLine, iconKey);
				}
				#end
				isDead = true;
				return true;
			}
		}
		return false;
	}

	public function checkEventNote() {
		while(eventNotes.length > 0) {
			var leStrumTime:Float = eventNotes[0].strumTime;
			if(Conductor.songPosition < leStrumTime) {
				return;
			}

			var value1:String = '';
			if(eventNotes[0].value1 != null)
				value1 = eventNotes[0].value1;

			var value2:String = '';
			if(eventNotes[0].value2 != null)
				value2 = eventNotes[0].value2;

			triggerEvent(eventNotes[0].event, value1, value2, leStrumTime);
			eventNotes.shift();
		}
	}

	function hasEventValueToken(value:String, token:String):Bool
	{
		if(value == null) return false;
		for(part in value.split(','))
		{
			if(part.toLowerCase().trim() == token) return true;
		}
		return false;
	}

	function removePlayAnimationForcedFlags(value:String):String
	{
		if(value == null) return '';

		var parts:Array<String> = [];
		for(part in value.split(','))
		{
			var trimmed:String = part.trim();
			var lower:String = trimmed.toLowerCase();
			if(lower == 'forced' || lower == 'force' || lower == 'true' || lower == 'not forced' || lower == 'no force' || lower == 'unforced' || lower == 'false') continue;
			if(trimmed.length > 0) parts.push(trimmed);
		}
		return parts.join(', ');
	}

	function isPlayAnimationForced(value:String):Bool
	{
		if(hasEventValueToken(value, 'not forced') || hasEventValueToken(value, 'no force') || hasEventValueToken(value, 'unforced') || hasEventValueToken(value, 'false')) return false;
		if(hasEventValueToken(value, 'forced') || hasEventValueToken(value, 'force') || hasEventValueToken(value, 'true')) return true;
		return true;
	}

	public function triggerEvent(eventName:String, value1:String, value2:String, strumTime:Float) {
		var flValue1:Null<Float> = Std.parseFloat(value1);
		var flValue2:Null<Float> = Std.parseFloat(value2);
		if(Math.isNaN(flValue1)) flValue1 = null;
		if(Math.isNaN(flValue2)) flValue2 = null;

		switch(eventName) {
			case 'Hey!':
				var value:Int = 2;
				switch(value1.toLowerCase().trim()) {
					case 'bf' | 'boyfriend' | '0':
						value = 0;
					case 'gf' | 'girlfriend' | '1':
						value = 1;
				}

				if(flValue2 == null || flValue2 <= 0) flValue2 = 0.6;

				if(value != 0) {
					if(dad.curCharacter.startsWith('gf')) { //Tutorial GF is actually Dad! The GF is an imposter!! ding ding ding ding ding ding ding, dindinding, end my suffering
						dad.playAnim('cheer', true);
						dad.specialAnim = true;
						dad.heyTimer = flValue2;
					} else if (gf != null) {
						gf.playAnim('cheer', true);
						gf.specialAnim = true;
						gf.heyTimer = flValue2;
					}
				}
				if(value != 1) {
					boyfriend.playAnim('hey', true);
					boyfriend.specialAnim = true;
					boyfriend.heyTimer = flValue2;
				}

			case 'Set GF Speed':
				if(flValue1 == null || flValue1 < 1) flValue1 = 1;
				gfSpeed = Math.round(flValue1);

			case 'Add Camera Zoom':
				if(Preferences.data.camZooms && FlxG.camera.zoom < 1.35) {
					if(flValue1 == null) flValue1 = 0.015;
					if(flValue2 == null) flValue2 = 0.03;

					FlxG.camera.zoom += flValue1;
					camHUD.zoom += flValue2;
				}

			case 'Play Animation':
				//trace('Anim to play: ' + value1);
				var char:Character = dad;
				var characterValue:String = removePlayAnimationForcedFlags(value2);
				var forced:Bool = isPlayAnimationForced(value2);
				var animationTargetValue:Null<Float> = Std.parseFloat(characterValue);
				if(Math.isNaN(animationTargetValue)) animationTargetValue = null;
				switch(characterValue.toLowerCase().trim()) {
					case 'bf' | 'boyfriend':
						char = boyfriend;
					case 'gf' | 'girlfriend':
						char = gf;
					default:
						if(animationTargetValue == null) animationTargetValue = 0;
						switch(Math.round(animationTargetValue)) {
							case 1: char = boyfriend;
							case 2: char = gf;
						}
				}

				if (char != null)
				{
					char.playAnim(value1, forced);
					char.specialAnim = true;
				}

			case 'Camera Follow Pos':
				if(camFollow != null)
				{
					isCameraOnForcedPos = false;
					if(flValue1 != null || flValue2 != null)
					{
						isCameraOnForcedPos = true;
						if(flValue1 == null) flValue1 = 0;
						if(flValue2 == null) flValue2 = 0;
						camFollow.x = flValue1;
						camFollow.y = flValue2;
					}
				}

			case 'Alt Idle Animation':
				var char:Character = dad;
				switch(value1.toLowerCase().trim()) {
					case 'gf' | 'girlfriend':
						char = gf;
					case 'boyfriend' | 'bf':
						char = boyfriend;
					default:
						var valParsed:Null<Int> = Std.parseInt(value1);
						var val:Int = valParsed != null ? valParsed : 0;

						switch(val) {
							case 1: char = boyfriend;
							case 2: char = gf;
						}
				}

				if (char != null)
				{
					char.idleSuffix = value2;
					char.recalculateDanceIdle();
				}

			case 'Screen Shake':
				var valuesArray:Array<String> = [value1, value2];
				var targetsArray:Array<FlxCamera> = [camGame, camHUD];
				for (i in 0...targetsArray.length) {
					var split:Array<String> = valuesArray[i].split(',');
					var duration:Float = 0;
					var intensity:Float = 0;
					if(split[0] != null) duration = Std.parseFloat(split[0].trim());
					if(split[1] != null) intensity = Std.parseFloat(split[1].trim());
					if(Math.isNaN(duration)) duration = 0;
					if(Math.isNaN(intensity)) intensity = 0;

					if(duration > 0 && intensity != 0) {
						targetsArray[i].shake(intensity, duration);
					}
				}


			case 'Change Character':
				var charType:Int = 0;
				switch(value1.toLowerCase().trim()) {
					case 'gf' | 'girlfriend':
						charType = 2;
					case 'dad' | 'opponent':
						charType = 1;
					default:
						var charTypeParsed:Null<Int> = Std.parseInt(value1);
						charType = charTypeParsed != null ? charTypeParsed : 0;
				}

				switch(charType) {
					case 0:
						if(boyfriend.curCharacter != value2) {
							if(!boyfriendMap.exists(value2)) {
								addCharacterToList(value2, charType);
							}

							var lastAlpha:Float = boyfriend.alpha;
							boyfriend.alpha = 0.00001;
							boyfriend = boyfriendMap.get(value2);
							boyfriend.alpha = lastAlpha;
							iconP1.changeIcon(boyfriend.healthIcon, true);
							GameOverState.resetVariables();
						}
						setOnScripts('boyfriendName', boyfriend.curCharacter);

					case 1:
						if(dad.curCharacter != value2) {
							if(!dadMap.exists(value2)) {
								addCharacterToList(value2, charType);
							}

							var wasGf:Bool = dad.curCharacter.startsWith('gf-') || dad.curCharacter == 'gf';
							var lastAlpha:Float = dad.alpha;
							dad.alpha = 0.00001;
							dad = dadMap.get(value2);
							if(!dad.curCharacter.startsWith('gf-') && dad.curCharacter != 'gf') {
								if(wasGf && gf != null) {
									gf.visible = true;
								}
							} else if(gf != null) {
								gf.visible = false;
							}
							dad.alpha = lastAlpha;
							iconP2.changeIcon(dad.healthIcon, true);
						}
						setOnScripts('dadName', dad.curCharacter);

					case 2:
						if(gf != null)
						{
							if(gf.curCharacter != value2)
							{
								if(!gfMap.exists(value2)) {
									addCharacterToList(value2, charType);
								}

								var lastAlpha:Float = gf.alpha;
								gf.alpha = 0.00001;
								gf = gfMap.get(value2);
								gf.alpha = lastAlpha;
							}
							setOnScripts('gfName', gf.curCharacter);
						}
				}
				reloadHealthBarColors();

			case 'Change Icon' | 'change icon':
				changeHealthIcon(value1, value2);

			case 'Change Scroll Speed':
				if (songSpeedType != "constant")
				{
					if(flValue1 == null) flValue1 = 1;
					if(flValue2 == null) flValue2 = 0;

					var newValue:Float = SONG.speed * Preferences.getGameplaySetting('scrollspeed') * flValue1;
					if(flValue2 <= 0)
						songSpeed = newValue;
					else
						songSpeedTween = FlxTween.tween(this, {songSpeed: newValue}, flValue2 / playbackRate, {ease: FlxEase.linear, onComplete:
							function (twn:FlxTween)
							{
								songSpeedTween = null;
							}
						});
				}

			case 'Set Property':
				try
				{
					var trueValue:Dynamic = value2.trim();
					if (trueValue == 'true' || trueValue == 'false') trueValue = trueValue == 'true';
					else if (flValue2 != null) trueValue = flValue2;
					else trueValue = value2;

					var split:Array<String> = value1.split('.');
					if(split.length > 1) {
						LuaUtils.setVarInArray(LuaUtils.getPropertyLoop(split), split[split.length-1], trueValue);
					} else {
						LuaUtils.setVarInArray(this, value1, trueValue);
					}
				}
				catch(e:Dynamic)
				{
					var len:Int = e.message.indexOf('\n') + 1;
					if(len <= 0) len = e.message.length;
					#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
					addTextToDebug('ERROR ("Set Property" Event) - ' + e.message.substr(0, len), FlxColor.RED);
					#else
					FlxG.log.warn('ERROR ("Set Property" Event) - ' + e.message.substr(0, len));
					#end
				}

			case 'Play Sound':
				if(flValue2 == null) flValue2 = 1;
				FlxG.sound.play(Paths.sound(value1), flValue2);

			case 'Change Stages' | 'Change Stage':
				runChangeStageEvent(value1, value2);

			case 'Change Notestyle' | 'Change NoteStyle' | 'Change Note Style':
				applyChangeNotestyleEvent(value1, value2);

			case 'Change Rating Skin':
				applyChangeRatingSkinEvent(value1, value2);
		}

		stagesFunc(function(stage:BaseStage) stage.eventCalled(eventName, value1, value2, flValue1, flValue2, strumTime));
		callOnScripts('onEvent', [eventName, value1, value2, strumTime]);
	}


	/** Chart event: Change Notestyle
	 * Value 1: bf/dad/gf OR song/chart/notes/all
	 * Value 2: style name (funkin, pixel, character style id)
	 */
	function applyChangeNotestyleEvent(value1:String, value2:String):Void
	{
		var target:String = value1 != null ? value1.toLowerCase().trim() : 'song';
		var styleName:String = value2 != null ? value2.trim() : '';
		if(styleName.length < 1)
		{
			#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
			addTextToDebug('Change Notestyle: missing style name (Value 2)', FlxColor.RED);
			#else
			FlxG.log.warn('Change Notestyle: missing style name (Value 2)');
			#end
			return;
		}

		try { NoteData.clearCache(); } catch(e:Dynamic) {}

		switch(target)
		{
			case 'song' | 'chart' | 'notes' | 'all' | 'notestyle' | '':
				if(SONG != null) SONG.noteStyle = styleName;
				try { NoteData.notestyles.reloadStyle(styleName, false); } catch(e:Dynamic) {}
				reloadAllNoteTextures();
				trace('[PlayState] Change Notestyle (song) → ' + styleName);

			case 'bf' | 'boyfriend' | '0' | 'player':
				applyCharacterNoteStyle(boyfriend, styleName, true);
				trace('[PlayState] Change Notestyle (bf) → ' + styleName);

			case 'dad' | 'opponent' | '1':
				applyCharacterNoteStyle(dad, styleName, false);
				trace('[PlayState] Change Notestyle (dad) → ' + styleName);

			case 'gf' | 'girlfriend' | '2':
				applyCharacterNoteStyle(gf, styleName, true);
				trace('[PlayState] Change Notestyle (gf) → ' + styleName);

			default:
				if(SONG != null) SONG.noteStyle = styleName;
				try { NoteData.notestyles.reloadStyle(styleName, false); } catch(e:Dynamic) {}
				reloadAllNoteTextures();
				trace('[PlayState] Change Notestyle (default/song) → ' + styleName);
		}

		setOnScripts('noteStyleName', styleName);
		setOnScripts('noteStyleTarget', target);
	}

	function applyCharacterNoteStyle(char:Character, styleName:String, isPlayerSide:Bool):Void
	{
		if(char == null) return;
		try { Reflect.setField(char, 'noteStyle', styleName); } catch(e:Dynamic) {}
		try { NoteData.notestyles.reloadStyle(styleName, true); } catch(e:Dynamic) {}
		reloadNoteTexturesForSide(isPlayerSide);
	}

	function reloadNoteTexturesForSide(isPlayer:Bool):Void
	{
		var skin:String = Note.songArrowSkinForMustPress(isPlayer);
		if(isPlayer)
		{
			if(playerStrums != null)
				for (strum in playerStrums)
					if(strum != null) strum.texture = skin;
		}
		else
		{
			if(opponentStrums != null)
				for (strum in opponentStrums)
					if(strum != null) strum.texture = skin;
		}

		if(notes != null)
		{
			for (note in notes)
			{
				if(note == null) continue;
				if(note.mustPress == isPlayer)
					note.reloadNote();
			}
		}
		if(unspawnNotes != null)
		{
			for (note in unspawnNotes)
			{
				if(note == null) continue;
				if(note.mustPress == isPlayer)
					note.reloadNote();
			}
		}
	}

	function reloadAllNoteTextures():Void
	{
		reloadNoteTexturesForSide(true);
		reloadNoteTexturesForSide(false);
	}

	/** Chart event: Change Rating Skin
	 * Value 1: directory ending with /
	 * Value 2: suffix e.g. -pixel
	 */
	function applyChangeRatingSkinEvent(value1:String, value2:String):Void
	{
		var dir:String = value1 != null ? value1.trim() : '';
		var suffix:String = value2 != null ? value2.trim() : '';

		if(dir.length > 0 && !StringTools.endsWith(dir, '/'))
			dir += '/';

		ratingSkinDirectory = dir;
		ratingSkinSuffix = suffix;

		if(dir.length < 1 && suffix == '-pixel')
		{
			uiPostfix = '-pixel';
		}
		else if(dir.length > 0)
		{
			uiPrefix = StringTools.endsWith(dir, '/') ? dir.substr(0, dir.length - 1) : dir;
			uiPostfix = suffix;
		}

		setOnScripts('ratingSkinDirectory', ratingSkinDirectory);
		setOnScripts('ratingSkinSuffix', ratingSkinSuffix);
		trace('[PlayState] Change Rating Skin → dir=' + ratingSkinDirectory + ' suffix=' + ratingSkinSuffix);
	}

	public function moveCameraSection(?sec:Null<Int>):Void {
		if(sec == null) sec = curSection;
		if(sec < 0) sec = 0;

		if(SONG.notes[sec] == null) return;

		var section = SONG.notes[sec];
		var focus:String = 'player';
		try focus = Song.resolveSectionCamFocus(section) catch(e:Dynamic)
		{
			// Fallback without Song helper
			if(section.gfCam == true || section.gfSection == true) focus = 'gf';
			else if(section.opponentCam == true || section.mustHitSection != true) focus = 'opponent';
			else focus = 'player';
		}

		if(focus == 'gf' && gf != null)
		{
			// GF camera only — position, no GF note/anim forcing
			moveCameraToGirlfriend();
			callOnScripts('onMoveCamera', ['gf']);
			return;
		}

		var isDad:Bool = (focus == 'opponent');
		moveCamera(isDad);
		if (isDad)
			callOnScripts('onMoveCamera', ['dad']);
		else
			callOnScripts('onMoveCamera', ['boyfriend']);
	}
	
	public function moveCameraToGirlfriend()
	{
		camFollow.setPosition(gf.getMidpoint().x, gf.getMidpoint().y);
		camFollow.x += gf.cameraPosition[0] + girlfriendCameraOffset[0];
		camFollow.y += gf.cameraPosition[1] + girlfriendCameraOffset[1];
		tweenCamIn();
	}

	var cameraTwn:FlxTween;
	public function moveCamera(isDad:Bool)
	{
		if(isDad)
		{
			if(dad == null) return;
			camFollow.setPosition(dad.getMidpoint().x + 150, dad.getMidpoint().y - 100);
			camFollow.x += dad.cameraPosition[0] + opponentCameraOffset[0];
			camFollow.y += dad.cameraPosition[1] + opponentCameraOffset[1];
			tweenCamIn();
		}
		else
		{
			if(boyfriend == null) return;
			camFollow.setPosition(boyfriend.getMidpoint().x - 100, boyfriend.getMidpoint().y - 100);
			camFollow.x -= boyfriend.cameraPosition[0] - boyfriendCameraOffset[0];
			camFollow.y += boyfriend.cameraPosition[1] + boyfriendCameraOffset[1];

			if (songName == 'tutorial' && cameraTwn == null && FlxG.camera.zoom != 1)
			{
				cameraTwn = FlxTween.tween(FlxG.camera, {zoom: 1}, (Conductor.stepCrochet * 4 / 1000), {ease: FlxEase.elasticInOut, onComplete:
					function (twn:FlxTween)
					{
						cameraTwn = null;
					}
				});
			}
		}
	}

	public function tweenCamIn() {
		if (songName == 'tutorial' && cameraTwn == null && FlxG.camera.zoom != 1.3) {
			cameraTwn = FlxTween.tween(FlxG.camera, {zoom: 1.3}, (Conductor.stepCrochet * 4 / 1000), {ease: FlxEase.elasticInOut, onComplete:
				function (twn:FlxTween) {
					cameraTwn = null;
				}
			});
		}
	}

	public function finishSong(?ignoreNoteOffset:Bool = false):Void
	{
		updateTime = false;
		if (FlxG.sound.music != null) FlxG.sound.music.volume = 0;

		vocals.volume = 0;
		vocals.pause();
		opponentVocals.volume = 0;
		opponentVocals.pause();

		if(Preferences.data.noteOffset <= 0 || ignoreNoteOffset) {
			endCallback();
		} else {
			finishTimer = new FlxTimer().start(Preferences.data.noteOffset / 1000, function(tmr:FlxTimer) {
				endCallback();
			});
		}
	}


	public var transitioning = false;
	public function endSong()
	{
		//Should kill you if you tried to cheat
		if(!startingSong)
		{
			notes.forEachAlive(function(daNote:Note)
			{
				if(isPlayerNote(daNote) && !daNote.ignoreNote && daNote.strumTime < songLength - Conductor.safeZoneOffset)
					subtractPlayerHealth(0.05 * healthLoss);
			});
			for (daNote in unspawnNotes)
			{
				if(daNote != null && isPlayerNote(daNote) && !daNote.ignoreNote && daNote.strumTime < songLength - Conductor.safeZoneOffset)
					subtractPlayerHealth(0.05 * healthLoss);
			}

			if(doDeathCheck()) {
				return false;
			}
		}

		timeBar.visible = false;
		timeTxt.visible = false;
		canPause = false;
		endingSong = true;
		camZooming = false;
		inCutscene = false;
		updateTime = false;

		deathCounter = 0;
		seenCutscene = false;

		#if ACHIEVEMENTS_ALLOWED
		var beatsWeeks:String = WeekData.getWeekFileName() + '-beat';
		var weekNoMiss:String = WeekData.getWeekFileName() + '_nomiss';
		checkForAchievement([beatsWeeks, weekNoMiss, 'ur_bad', 'ur_good', 'hype', 'two_keys', 'toastie', 'pico_opponent_mode' #if BASE_GAME_FILES, 'debugger' #end]);
		#end

		var ret:Dynamic = callOnScripts('onEndSong', null, true);
		if(ret != LuaUtils.Function_Stop && !transitioning)
		{
			#if !switch
			var percent:Float = ratingPercent;
			if(Math.isNaN(percent)) percent = 0;
			var scoreSongName:String = Song.loadedSongName != null ? Song.loadedSongName : SONG.song;
			Highscore.saveScore(scoreSongName, songScore, storyDifficulty, percent, getSongVariationName(SONG), WeekData.getCurrentWeek(), !isStoryMode, opponentMode, songMisses);
			#end
			playbackRate = 1;

			if (chartingMode)
			{
				openChartEditor();
				return false;
			}

			if (isStoryMode)
			{
				campaignScore += songScore;
				campaignMisses += songMisses;

				removeCurrentStorySongFromPlaylist();
				removeHiddenStorySongsFromPlaylist();

				if (storyPlaylist.length <= 0)
				{
					Mods.loadTopMod();
					FlxG.sound.playMusic(Paths.music('menus/main_menu/freakyMenu'));
					#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end

					canResync = false;
					MusicBeatState.switchState(new StoryModeMenuState());

					if(!Preferences.getGameplaySetting('practice') && !Preferences.getGameplaySetting('botplay')) {
						StoryModeMenuState.weekCompleted.set(WeekData.weeksList[storyWeek], true);
						Highscore.saveWeekScore(WeekData.getWeekFileName(), campaignScore, storyDifficulty, WeekData.getCurrentWeek(), false, opponentMode);

						FlxG.save.data.weekCompleted = StoryModeMenuState.weekCompleted;
						FlxG.save.flush();
					}
					changedDifficulty = false;
				}
				else
				{
					var nextSongName:String = Paths.formatToSongPath(PlayState.storyPlaylist[0]);
					// Next song uses its own week variation, never the previous song's
					var nextVar:String = getStorySongVariation(PlayState.storyPlaylist[0]);
					var nextHint:Dynamic = nextVar.length > 0 ? { songVariation: nextVar, variation: nextVar, song: PlayState.storyPlaylist[0] } : null;
					var difficulty:String = Difficulty.getVariationAndDifficultyFilePath(nextVar, storyDifficulty);

					trace('LOADING NEXT SONG');
					trace(nextSongName + difficulty);

					FlxTransitionableState.skipNextTransIn = true;
					FlxTransitionableState.skipNextTransOut = true;
					prevCamFollow = camFollow;

					loadSongWithVariationFallback(nextSongName, cast nextHint, storyDifficulty, nextVar.length > 0);
					FlxG.sound.music.stop();

					canResync = false;
					LoadingScreenState.prepareToSong();
					LoadingScreenState.loadAndSwitchState(new PlayState(), false, false);
				}
			}
			else
			{
				trace('WENT BACK TO FREEPLAY??');
				Mods.loadTopMod();
				#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end

				canResync = false;
				MusicBeatState.switchState(new FreeplayMenuState());
				FlxG.sound.playMusic(Paths.music('menus/main_menu/freakyMenu'));
				changedDifficulty = false;
			}
			transitioning = true;
		}
		return true;
	}

	public function KillNotes() {
		while(notes.length > 0) {
			var daNote:Note = notes.members[0];
			daNote.active = false;
			daNote.visible = false;
			invalidateNote(daNote);
		}
		unspawnNotes = [];
		eventNotes = [];
	}

	public var totalPlayed:Int = 0;
	public var totalNotesHit:Float = 0.0;

	public var showCombo:Bool = false;
	public var showComboNum:Bool = true;
	public var showRating:Bool = true;

	// Stores Ratings and Combo Sprites in a group
	public var comboGroup:FlxSpriteGroup;
	// Stores HUD Objects in a Group
	public var uiGroup:FlxSpriteGroup;
	// Stores Note Objects in a Group
	public var noteGroup:FlxTypedGroup<FlxBasic>;

	function ratingToNoteStyleUiKey(ratingImage:String):String
	{
		// noteStyle JSON uses rating_sick / sick (not stageUI judgement paths)
		if(ratingImage == null || ratingImage.length < 1) return 'rating_sick';
		return 'rating_' + ratingImage.toLowerCase();
	}

	private function cachePopUpScore()
	{
		for (rating in ratingsData)
			Paths.image(resolvePopUpRatingAsset(rating.image));
		Paths.image(Note.resolveNoteStyleUiAsset('combo', popUpComboFallback()));
		for (i in 0...10)
			Paths.image(Note.resolveNoteStyleUiAsset('comboNumber$i', popUpNumberFallback(i)));
	}

	function popUpRatingFallback(image:String):String
	{
		// Event Change Rating Skin still allowed; otherwise default paths (noteStyle overrides first)
		if(ratingSkinDirectory != null && ratingSkinDirectory.length > 0)
			return ratingSkinDirectory + image + (ratingSkinSuffix != null ? ratingSkinSuffix : '');
		var pixelUi:Bool = false;
		try { pixelUi = Note.noteStyleUsesPixel() || NoteData.noteStyle.allowPixel(); } catch(e:Dynamic) {}
		if(pixelUi && image != 'marvelous')
			return 'ui/popup/pixel/$image';
		return image; // Paths.image resolves shared rating sprites
	}

	function resolvePopUpRatingAsset(image:String):String
	{
		return Note.resolveNoteStyleUiAsset(ratingToNoteStyleUiKey(image), popUpRatingFallback(image));
	}

	function popUpComboFallback():String
	{
		if(ratingSkinDirectory != null && ratingSkinDirectory.length > 0)
			return ratingSkinDirectory + 'combo' + (ratingSkinSuffix != null ? ratingSkinSuffix : '');
		var pixelUi:Bool = false;
		try { pixelUi = Note.noteStyleUsesPixel() || NoteData.noteStyle.allowPixel(); } catch(e:Dynamic) {}
		return pixelUi ? 'ui/popup/pixel/combo' : 'combo';
	}

	function popUpNumberFallback(digit:Int):String
	{
		if(ratingSkinDirectory != null && ratingSkinDirectory.length > 0)
			return ratingSkinDirectory + 'num' + digit + (ratingSkinSuffix != null ? ratingSkinSuffix : '');
		var pixelUi:Bool = false;
		try { pixelUi = Note.noteStyleUsesPixel() || NoteData.noteStyle.allowPixel(); } catch(e:Dynamic) {}
		return pixelUi ? 'ui/popup/pixel/num$digit' : 'num$digit';
	}

	function comboCameraNormalized():String
	{
		// New: Preferences.positonsCombo (Disabled | Hud | Game)
		var raw:Dynamic = null;
		try { raw = Reflect.field(Preferences.data, 'positonsCombo'); } catch(e:Dynamic) {}
		var key:String = raw != null ? Std.string(raw).toLowerCase().trim() : 'hud';
		if(key == 'game' || key == 'combo game' || key == 'camgame' || key == 'camgame')
			return 'game';
		if(key == 'disabled' || key == 'none' || key == 'off')
			return 'disabled';
		return 'hud';
	}

	function comboCameraUsesGame():Bool
		return comboCameraNormalized() == 'game';

	function comboCameraDisabled():Bool
		return comboCameraNormalized() == 'disabled';

	function updateComboCamera():Void
	{
		if(comboGroup == null) return;
		if(comboCameraDisabled())
		{
			comboGroup.visible = false;
			return;
		}
		comboGroup.visible = true;
		comboGroup.cameras = [comboCameraUsesGame() ? camGame : camHUD];
	}

	private function numberScore(note:Note = null):Void
	{
		var noteDiff:Float = Math.abs(note.strumTime - Conductor.songPosition + Preferences.data.ratingOffset);
		getPlayerVocals().volume = 1;

		// Still score/rate when comboJudgement camera is Disabled — only hide visuals later
		var hideComboVisuals:Bool = comboCameraDisabled();

		if (!Preferences.data.comboStacking && comboGroup.members.length > 0)
		{
			for (spr in comboGroup)
			{
				if(spr == null) continue;

				comboGroup.remove(spr);
				spr.destroy();
			}
		}
		updateComboCamera();

		var placement:Float = FlxG.width * 0.35;
		var rating:FlxSprite = new FlxSprite();
		var score:Int = 350;

		//tryna do MS based judgment due to popular demand
		var daRating:Rating = Conductor.judgeNote(ratingsData, noteDiff / playbackRate);

		totalNotesHit += daRating.ratingMod;
		note.ratingMod = daRating.ratingMod;
		if(!note.ratingDisabled) daRating.hits++;
		note.rating = daRating.name;
		score = daRating.score;

		if(daRating.noteSplash && !note.noteSplashData.disabled)
			spawnNoteSplashOnNote(note);

		if(!cpuControlled) {
			songScore += score;
			if(!note.ratingDisabled)
			{
				songHits++;
				totalPlayed++;
				RecalculateRating(false);
			}
		}

		var antialias:Bool = Preferences.data.antialiasing;
		try
		{
			if(Note.noteStyleUsesPixel() || NoteData.noteStyle.allowPixel())
				antialias = false;
		}
		catch(e:Dynamic) {}

		var ratingUiAsset:String = ratingToNoteStyleUiKey(daRating.image);
		var ratingGraphic = safeUiGraphic(resolvePopUpRatingAsset(daRating.image), popUpRatingFallback(daRating.image));
		if(ratingGraphic != null) rating.loadGraphic(ratingGraphic);
		else { rating.makeGraphic(1, 1, 0x00000000); rating.visible = false; }
		rating.screenCenter();
		rating.x = placement - 40;
		rating.y -= 60;
		rating.acceleration.y = 550 * playbackRate * playbackRate;
		rating.velocity.y -= FlxG.random.int(140, 175) * playbackRate;
		rating.velocity.x -= FlxG.random.int(0, 10) * playbackRate;
		rating.visible = (!Preferences.data.hideHud && showRating && !hideComboVisuals);
		rating.x += Preferences.data.comboOffset[0];
		rating.y -= Preferences.data.comboOffset[1];
		rating.antialiasing = noteStyleUiAntialias(ratingUiAsset);
		if(comboCameraUsesGame())
		{
			rating.x = GF_X + 260;
			rating.y = GF_Y + 330;
		}

		var comboGraphic = safeUiGraphic(Note.resolveNoteStyleUiAsset('combo', popUpComboFallback()), popUpComboFallback());
		var comboSpr:FlxSprite = new FlxSprite();
		if(comboGraphic != null) comboSpr.loadGraphic(comboGraphic);
		else { comboSpr.makeGraphic(1, 1, 0x00000000); comboSpr.visible = false; }
		comboSpr.screenCenter();
		comboSpr.x = placement;
		comboSpr.acceleration.y = FlxG.random.int(200, 300) * playbackRate * playbackRate;
		comboSpr.velocity.y -= FlxG.random.int(140, 160) * playbackRate;
		comboSpr.visible = (!Preferences.data.hideHud && showCombo && !hideComboVisuals);
		comboSpr.x += Preferences.data.comboOffset[0];
		comboSpr.y -= Preferences.data.comboOffset[1];
		comboSpr.antialiasing = noteStyleUiAntialias('combo');
		comboSpr.y += 60;
		comboSpr.velocity.x += FlxG.random.int(1, 10) * playbackRate;
		comboGroup.add(rating);
		if(comboCameraUsesGame())
		{
			comboSpr.x = rating.x + 40;
			comboSpr.y = rating.y + 80;
		}

		// Scale do comboJudgement/rating vem do noteStyle (allowPixel define fallback pixel)
		var popupScale:Float = !Note.noteStyleUsesPixel() ? 0.7 : daPixelZoom * 0.85;
		rating.setGraphicSize(Std.int(rating.width * noteStyleUiScale(ratingUiAsset, popupScale)));
		comboSpr.setGraphicSize(Std.int(comboSpr.width * noteStyleUiScale('combo', popupScale)));

		comboSpr.updateHitbox();
		rating.updateHitbox();

		var daLoop:Int = 0;
		var xThing:Float = 0;
		if (showCombo)
			comboGroup.add(comboSpr);

		var separatedScore:String = Std.string(comboJudgement).lpad('0', 3);
		for (i in 0...separatedScore.length)
		{
			var digit:Int = Std.parseInt(separatedScore.charAt(i));
			var numberUiAsset:String = 'comboNumber$digit';
			// noteStyle: "hidden": true esconde este dígito (ex.: comboNumber0)
			if(Note.noteStyleUiIsHidden(numberUiAsset))
				continue;

			var numPath:String = Note.resolveNoteStyleUiAsset(numberUiAsset, popUpNumberFallback(digit));
			var numGraphic = safeUiGraphic(numPath, popUpNumberFallback(digit));
			var numScore:FlxSprite = new FlxSprite();
			if(numGraphic != null) numScore.loadGraphic(numGraphic);
			else { numScore.makeGraphic(1, 1, 0x00000000); numScore.visible = false; }
			numScore.screenCenter();
			numScore.x = placement + (43 * daLoop) - 90 + Preferences.data.comboOffset[2];
			numScore.y += 80 - Preferences.data.comboOffset[3];
			if(comboCameraUsesGame())
			{
				numScore.x = rating.x + (43 * daLoop) - 45;
				numScore.y = rating.y + 140;
			}

			numScore.setGraphicSize(Std.int(numScore.width * noteStyleUiScale(numberUiAsset, !Note.noteStyleUsesPixel() ? 0.5 : daPixelZoom)));
			numScore.updateHitbox();

			numScore.acceleration.y = FlxG.random.int(200, 300) * playbackRate * playbackRate;
			numScore.velocity.y -= FlxG.random.int(140, 160) * playbackRate;
			numScore.velocity.x = FlxG.random.float(-5, 5) * playbackRate;
			numScore.visible = !Preferences.data.hideHud && !hideComboVisuals;
			numScore.antialiasing = noteStyleUiAntialias(numberUiAsset);

			//if (comboJudgement >= 10 || comboJudgement == 0)
			if(showComboNum)
				comboGroup.add(numScore);

			FlxTween.tween(numScore, {alpha: 0}, 0.2 / playbackRate, {
				onComplete: function(tween:FlxTween)
				{
					numScore.destroy();
				},
				startDelay: Conductor.crochet * 0.002 / playbackRate
			});

			daLoop++;
			if(numScore.x > xThing) xThing = numScore.x;
		}
		comboSpr.x = xThing + 50;
		FlxTween.tween(rating, {alpha: 0}, 0.2 / playbackRate, {
			startDelay: Conductor.crochet * 0.001 / playbackRate
		});

		FlxTween.tween(comboSpr, {alpha: 0}, 0.2 / playbackRate, {
			onComplete: function(tween:FlxTween)
			{
				comboSpr.destroy();
				rating.destroy();
			},
			startDelay: Conductor.crochet * 0.002 / playbackRate
		});
	}

	public var strumsBlocked:Array<Bool> = [];
	private function onKeyPress(event:KeyboardEvent):Void
	{

		var eventKey:FlxKey = event.keyCode;
		var key:Int = getKeyFromEvent(keysArray, eventKey);

		if (!controls.controllerMode)
		{
			#if debug
			//Prevents crash specifically on debug without needing to try catch shit
			@:privateAccess if (!FlxG.keys._keyListMap.exists(eventKey)) return;
			#end

			if(FlxG.keys.checkStatus(eventKey, JUST_PRESSED)) keyPressed(key);
		}
	}

	private function keyPressed(key:Int)
	{
		var playerStrumGroup:FlxTypedGroup<StrumNote> = getPlayerStrums();
		var playerCharacter:Character = getPlayerCharacter();
		if(cpuControlled || paused || inCutscene || key < 0 || key >= playerStrumGroup.length || !generatedMusic || endingSong || (playerCharacter != null && playerCharacter.stunned)) return;

		var ret:Dynamic = callOnScripts('onKeyPressPre', [key]);
		if(ret == LuaUtils.Function_Stop) return;

		// more accurate hit time for the ratings?
		var lastTime:Float = Conductor.songPosition;
		if(Conductor.songPosition >= 0) Conductor.songPosition = FlxG.sound.music.time + Conductor.offset;

		// obtain notes that the player can hit
		var plrInputNotes:Array<Note> = notes.members.filter(function(n:Note):Bool {
			var canHit:Bool = n != null && !strumsBlocked[n.noteData] && n.canBeHit && isPlayerNote(n) && !n.tooLate && !n.wasGoodHit && !n.blockHit;
			return canHit && !n.isSustainNote && n.noteData == key;
		});
		plrInputNotes.sort(sortHitNotes);

		if (plrInputNotes.length != 0) { // slightly faster than doing `> 0` lol
			var funnyNote:Note = plrInputNotes[0]; // front note

			if (plrInputNotes.length > 1) {
				var doubleNote:Note = plrInputNotes[1];

				if (doubleNote.noteData == funnyNote.noteData) {
					// if the note has a 0ms distance (is on top of the current note), kill it
					if (Math.abs(doubleNote.strumTime - funnyNote.strumTime) < 1.0)
						invalidateNote(doubleNote);
					else if (doubleNote.strumTime < funnyNote.strumTime)
					{
						// replace the note if its ahead of time (or at least ensure "doubleNote" is ahead)
						funnyNote = doubleNote;
					}
				}
			}
			goodNoteHit(funnyNote);
		}
		else
		{
			if (Preferences.data.ghostTapping)
				callOnScripts('onGhostTap', [key]);
			else
				noteMissPress(key);
		}

		// Needed for the  "Just the Two of Us" achievement.
		//									- Shadow Mario
		if(!keysPressed.contains(key)) keysPressed.push(key);

		//more accurate hit time for the ratings? part 2 (Now that the calculations are done, go back to the time it was before for not causing a note stutter)
		Conductor.songPosition = lastTime;

		var spr:StrumNote = playerStrumGroup.members[key];
		if(strumsBlocked[key] != true && spr != null && spr.animation != null && spr.animation.curAnim != null && spr.animation.curAnim.name != 'confirm')
		{
			spr.playAnim('pressed');
			spr.resetAnim = 0;
		}
		callOnScripts('onKeyPress', [key]);
	}

	public static function sortHitNotes(a:Note, b:Note):Int
	{
		if (a.lowPriority && !b.lowPriority)
			return 1;
		else if (!a.lowPriority && b.lowPriority)
			return -1;

		return FlxSort.byValues(FlxSort.ASCENDING, a.strumTime, b.strumTime);
	}

	private function onKeyRelease(event:KeyboardEvent):Void
	{
		var eventKey:FlxKey = event.keyCode;
		var key:Int = getKeyFromEvent(keysArray, eventKey);
		if(!controls.controllerMode && key > -1) keyReleased(key);
	}

	private function keyReleased(key:Int)
	{
		var playerStrumGroup:FlxTypedGroup<StrumNote> = getPlayerStrums();
		if(cpuControlled || !startedCountdown || paused || key < 0 || key >= playerStrumGroup.length) return;

		var ret:Dynamic = callOnScripts('onKeyReleasePre', [key]);
		if(ret == LuaUtils.Function_Stop) return;

		var spr:StrumNote = playerStrumGroup.members[key];
		if(spr != null)
		{
			spr.playAnim('static');
			spr.resetAnim = 0;
		}
		stopHoldCover(playsAsBF(), key);
		callOnScripts('onKeyRelease', [key]);
	}

	public static function getKeyFromEvent(arr:Array<String>, key:FlxKey):Int
	{
		if(key != NONE)
		{
			for (i in 0...arr.length)
			{
				var note:Array<FlxKey> = Controls.instance.keyboardBinds[arr[i]];
				for (noteKey in note)
					if(key == noteKey)
						return i;
			}
		}
		return -1;
	}

	// Hold notes
	private function keysCheck():Void
	{
		// HOLDING
		var holdArray:Array<Bool> = [];
		var pressArray:Array<Bool> = [];
		var releaseArray:Array<Bool> = [];
		for (key in keysArray)
		{
			holdArray.push(controls.pressed(key));
			pressArray.push(controls.justPressed(key));
			releaseArray.push(controls.justReleased(key));
		}

		#if (mobile || TOUCH_CONTROLS_ALLOWED)
		// Merge hitbox / mobile note lanes into hold/press/release (order: L D U R)
		if (hitbox != null)
		{
			var mobileBtns = [hitbox.buttonLeft, hitbox.buttonDown, hitbox.buttonUp, hitbox.buttonRight];
			for (i in 0...4)
			{
				var b = mobileBtns[i];
				if (b == null) continue;
				if (b.pressed) holdArray[i] = true;
				if (b.justPressed) pressArray[i] = true;
				if (b.justReleased) releaseArray[i] = true;
			}
		}
		else if (mobileControls != null && mobileControls.hitbox != null)
		{
			mobileControls.hitbox.applyToNoteInput(holdArray, pressArray, releaseArray);
		}
		#end

		// TO DO: Find a better way to handle controller inputs, this should work for now
		if(controls.controllerMode && pressArray.contains(true))
			for (i in 0...pressArray.length)
				if(pressArray[i] && strumsBlocked[i] != true)
					keyPressed(i);

		var playerCharacter:Character = getPlayerCharacter();
		if (startedCountdown && !inCutscene && (playerCharacter == null || !playerCharacter.stunned) && generatedMusic)
		{
			if (notes.length > 0) {
				for (n in notes) { // I can't do a filter here, that's kinda awesome
					var canHit:Bool = (n != null && !strumsBlocked[n.noteData] && n.canBeHit
						&& isPlayerNote(n) && !n.tooLate && !n.wasGoodHit && !n.blockHit);

					if (guitarHeroSustains)
						canHit = canHit && n.parent != null && n.parent.wasGoodHit;

					if (canHit && n.isSustainNote) {
						var released:Bool = !holdArray[n.noteData];

						if (!released)
							goodNoteHit(n);
					}
				}
			}

			if (!holdArray.contains(true) || endingSong)
				playerDance();

			#if ACHIEVEMENTS_ALLOWED
			else checkForAchievement(['oversinging']);
			#end
		}

		// TO DO: Find a better way to handle controller inputs, this should work for now
		if((controls.controllerMode || strumsBlocked.contains(true)) && releaseArray.contains(true))
			for (i in 0...releaseArray.length)
				if(releaseArray[i] || strumsBlocked[i] == true)
					keyReleased(i);
	}

	function noteMiss(daNote:Note):Void { //You didn't hit the key and let it go offscreen, also used by Hurt Notes
		if(daNote != null && (daNote.isSustainNote || daNote.tail.length > 0))
			stopHoldCover(daNote.mustPress, Std.int(Math.abs(daNote.noteData)));
		//Dupe note remove
		notes.forEachAlive(function(note:Note) {
			if (daNote != note && isPlayerNote(daNote) && daNote.noteData == note.noteData && daNote.isSustainNote == note.isSustainNote && Math.abs(daNote.strumTime - note.strumTime) < 1)
				invalidateNote(note);
		});

		noteMissCommon(daNote.noteData, daNote);
		stagesFunc(function(stage:BaseStage) stage.noteMiss(daNote));
		var result:Dynamic = callOnLuas('noteMiss', [notes.members.indexOf(daNote), daNote.noteData, daNote.noteType, daNote.isSustainNote]);
		if(result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll) callOnHScript('noteMiss', [daNote]);
	}

	function noteMissPress(direction:Int = 1):Void //You pressed a key when there was no notes to press for this key
	{
		if(Preferences.data.ghostTapping) return; //fuck it

		noteMissCommon(direction);
		FlxG.sound.play(Paths.soundRandom('missnote', 1, 3), FlxG.random.float(0.1, 0.2));
		stagesFunc(function(stage:BaseStage) stage.noteMissPress(direction));
		callOnScripts('noteMissPress', [direction]);
	}

	function noteMissCommon(direction:Int, note:Note = null)
	{
		// score and data
		var subtract:Float = pressMissDamage;
		if(note != null) subtract = note.missHealth;

		// GUITAR HERO SUSTAIN CHECK LOL!!!!
		if (note != null && guitarHeroSustains && note.parent == null) {
			if(note.tail.length > 0) {
				note.alpha = 0.35;
				for(childNote in note.tail) {
					childNote.alpha = note.alpha;
					childNote.missed = true;
					childNote.canBeHit = false;
					childNote.ignoreNote = true;
					childNote.tooLate = true;
				}
				note.missed = true;
				note.canBeHit = false;

				//subtract += 0.385; // you take more damage if playing with this gameplay changer enabled.
				// i mean its fair :p -Crow
				subtract *= note.tail.length + 1;
				// i think it would be fair if damage multiplied based on how long the sustain is -[REDACTED]
			}

			if (note.missed)
				return;
		}
		if (note != null && guitarHeroSustains && note.parent != null && note.isSustainNote) {
			if (note.missed)
				return;

			var parentNote:Note = note.parent;
			if (parentNote.wasGoodHit && parentNote.tail.length > 0) {
				for (child in parentNote.tail) if (child != note) {
					child.missed = true;
					child.canBeHit = false;
					child.ignoreNote = true;
					child.tooLate = true;
				}
			}
		}

		if(instakillOnMiss)
		{
			vocals.volume = 0;
			opponentVocals.volume = 0;
			doDeathCheck(true);
		}

		var lastCombo:Int = comboJudgement;
		comboJudgement = 0;

		subtractPlayerHealth(subtract * healthLoss);
		songScore -= 10;
		if(!endingSong) songMisses++;
		updateMaxComboHud();
		totalPlayed++;
		RecalculateRating(true);

		// play character anims
		var char:Character = getPlayerCharacter();
		if(note != null && note.gfNote) char = gf; // gfCam/gfSection = camera only, not GF anims

		if(char != null && (note == null || !note.noMissAnimation) && char.hasMissAnimations)
		{
			var postfix:String = '';
			if(note != null) postfix = note.animSuffix;

			var animToPlay:String = singAnimations[Std.int(Math.abs(Math.min(singAnimations.length-1, direction)))] + '-Miss' + postfix;
			char.playAnim(animToPlay, true);

			if(char != gf && lastCombo > 5 && gf != null && gf.hasAnimation('sad'))
			{
				gf.playAnim('sad');
				gf.specialAnim = true;
			}
		}
		getPlayerVocals().volume = 0;
	}

	function opponentNoteHit(note:Note):Void
	{
		var result:Dynamic = callOnLuas('opponentNoteHitPre', [notes.members.indexOf(note), Math.abs(note.noteData), note.noteType, note.isSustainNote]);
		if(result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll) result = callOnHScript('opponentNoteHitPre', [note]);

		if(result == LuaUtils.Function_Stop) return;

		if (songName != 'tutorial')
			camZooming = true;

		var opponentCharacter:Character = getOpponentCharacter();
		if(note.noteType == 'Hey!' && opponentCharacter != null && opponentCharacter.hasAnimation('hey'))
		{
			opponentCharacter.playAnim('hey', true);
			opponentCharacter.specialAnim = true;
			opponentCharacter.heyTimer = 0.6;
		}
		else if(!note.noAnimation)
		{
			var char:Character = getOpponentCharacter();
			var animToPlay:String = singAnimations[Std.int(Math.abs(Math.min(singAnimations.length-1, note.noteData)))] + note.animSuffix;
			if(note.gfNote) char = gf;

			if(char != null)
			{
				var canPlay:Bool = true;
				if(note.isSustainNote)
				{
					var holdAnim:String = animToPlay + '-hold';
					if(char.animation.exists(holdAnim)) animToPlay = holdAnim;
					if(char.getAnimationName() == holdAnim || char.getAnimationName() == holdAnim + '-loop') canPlay = false;
				}

				if(canPlay) char.playAnim(animToPlay, true);
				char.holdTimer = 0;
			}
		}

		getOpponentVocals().volume = 1;
		strumPlayAnim(!note.mustPress, Std.int(Math.abs(note.noteData)), Conductor.stepCrochet * 1.25 / 1000 / playbackRate, note.extraStrumIndex);
		note.hitByOpponent = true;
		// CPU sustain chain: head is invalidated/destroyed here, before
		// Note.update could set wasGoodHit, so sustain pieces checking
		// prevNote.wasGoodHit never fired. Mark it hit now (both modes:
		// opponent CPU and BF CPU in Opponent Mode).
		note.wasGoodHit = true;
		
		stagesFunc(function(stage:BaseStage) stage.opponentNoteHit(note));
		var result:Dynamic = callOnLuas('opponentNoteHit', [notes.members.indexOf(note), Math.abs(note.noteData), note.noteType, note.isSustainNote]);
		if(result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll) callOnHScript('opponentNoteHit', [note]);

		if(note.isSustainNote && Preferences.data.characterNoHoldAnimation)
		{
			if(note.gfNote) { if(gf != null) gf.holdTimer = 0; }
			else { var oc:Character = getOpponentCharacter(); if(oc != null) oc.holdTimer = -1; }
		}
		updateHoldCoverForHit(note);
		if (!note.isSustainNote) invalidateNote(note);
	}

	public function goodNoteHit(note:Note):Void
	{
		if(note.wasGoodHit) return;
		if(cpuControlled && note.ignoreNote) return;

		var isSus:Bool = note.isSustainNote; //GET OUT OF MY HEAD, GET OUT OF MY HEAD, GET OUT OF MY HEAD
		var leData:Int = Math.round(Math.abs(note.noteData));
		var leType:String = note.noteType;

		var result:Dynamic = callOnLuas('goodNoteHitPre', [notes.members.indexOf(note), leData, leType, isSus]);
		if(result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll) result = callOnHScript('goodNoteHitPre', [note]);

		if(result == LuaUtils.Function_Stop) return;

		note.wasGoodHit = true;

		if (note.hitsoundVolume > 0 && !note.hitsoundDisabled)
			FlxG.sound.play(Paths.sound(note.hitsound), note.hitsoundVolume);

		if(!note.hitCausesMiss) //Common notes
		{
			if(!note.noAnimation)
			{
				var animToPlay:String = singAnimations[Std.int(Math.abs(Math.min(singAnimations.length-1, note.noteData)))] + note.animSuffix;

				var char:Character = getPlayerCharacter();
				var animCheck:String = 'hey';
				if(note.gfNote)
				{
					char = gf;
					animCheck = 'cheer';
				}

				if(char != null)
				{
					var canPlay:Bool = true;
					if(note.isSustainNote)
					{
						var holdAnim:String = animToPlay + '-hold';
						if(char.animation.exists(holdAnim)) animToPlay = holdAnim;
						if(char.getAnimationName() == holdAnim || char.getAnimationName() == holdAnim + '-loop') canPlay = false;
					}
	
					if(canPlay) char.playAnim(animToPlay, true);
					char.holdTimer = 0;

					if(note.noteType == 'Hey!')
					{
						if(char.hasAnimation(animCheck))
						{
							char.playAnim(animCheck, true);
							char.specialAnim = true;
							char.heyTimer = 0.6;
						}
					}
				}
			}

			if(!cpuControlled)
			{
				var spr = getPlayerStrums().members[note.noteData];
				if(spr != null) spr.playAnim('confirm', true);
			}
			else strumPlayAnim(!note.mustPress, Std.int(Math.abs(note.noteData)), Conductor.stepCrochet * 1.25 / 1000 / playbackRate, note.extraStrumIndex);
			getPlayerVocals().volume = 1;

			if (!note.isSustainNote)
			{
				comboJudgement++;
				if(comboJudgement > 9999) comboJudgement = 9999;
				if(comboJudgement > maxComboJudgement) maxComboJudgement = comboJudgement;
				maxComboNotesHit++;
				updateMaxComboHud();
				numberScore(note);
			}
			else if(Preferences.data.characterNoHoldAnimation)
			{
				if(note.gfNote) { if(gf != null) gf.holdTimer = 0; }
				else { var pc:Character = getPlayerCharacter(); if(pc != null) pc.holdTimer = 0; }
			}
			var gainHealth:Bool = true; // prevent health gain, *if* sustains are treated as a singular note
			if (guitarHeroSustains && note.isSustainNote) gainHealth = false;
			if (gainHealth) addPlayerHealth(note.hitHealth * healthGain);

		}
		else //Notes that count as a miss if you hit them (Hurt notes for example)
		{
			if(!note.noMissAnimation)
			{
				switch(note.noteType)
				{
					case 'Hurt Note':
						var char:Character = getPlayerCharacter();
						if(char != null && char.hasAnimation('hurt'))
						{
							char.playAnim('hurt', true);
							char.specialAnim = true;
						}
				}
			}

			noteMiss(note);
			if(!note.noteSplashData.disabled && !note.isSustainNote) spawnNoteSplashOnNote(note);
		}

		if(!note.hitCausesMiss) updateHoldCoverForHit(note);
		stagesFunc(function(stage:BaseStage) stage.goodNoteHit(note));
		var result:Dynamic = callOnLuas('goodNoteHit', [notes.members.indexOf(note), leData, leType, isSus]);
		if(result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll) callOnHScript('goodNoteHit', [note]);
		if(!note.isSustainNote) invalidateNote(note);
	}

	public function invalidateNote(note:Note):Void {
		note.kill();
		notes.remove(note, true);
		note.destroy();
	}

	public function spawnNoteSplashOnNote(note:Note) {
		if(note != null) {
			var strum:StrumNote = getPlayerStrums().members[note.noteData];
			if(strum != null)
				spawnNoteSplash(strum.x, strum.y, note.noteData, note, strum);
		}
	}

	public function spawnNoteSplash(x:Float = 0, y:Float = 0, ?data:Int = 0, ?note:Note, ?strum:StrumNote) {
		var splash:NoteSplash = grpNoteSplashes.recycle(NoteSplash);
		splash.babyArrow = strum;
		splash.spawnSplashNote(x, y, data, note);
		grpNoteSplashes.add(splash);
	}

	// ---------- Hold note cover (estilo Friday Night Funkin' / V-Slice) ----------
	// Config vem do JSON de notestyle atual (assets.holdNoteCover) e da
	// opcao existente holdCoverAppear. Sem cover no JSON = nada aparece.

	function holdCoverKey(mustPress:Bool, noteData:Int):String
		return (mustPress ? 'true' : 'false') + '_' + Std.int(Math.abs(noteData)) % 4;

	function updateHoldCoverForHit(note:Note):Void
	{
		if(note == null || !Preferences.data.holdCoverAppear) return;
		var isHeadWithTail:Bool = !note.isSustainNote && note.tail.length > 0;
		if(!note.isSustainNote && !isHeadWithTail) return;

		var key:String = holdCoverKey(note.mustPress, note.noteData);
		var cover:NoteHoldCover = activeHoldCovers.get(key);
		if(cover == null || !cover.alive)
		{
			var strums:FlxTypedGroup<StrumNote> = isPlayerNote(note) ? getPlayerStrums() : getOpponentStrums();
			var strum:StrumNote = strums.members[Std.int(Math.abs(note.noteData)) % 4];
			cover = grpHoldCovers.recycle(NoteHoldCover);
			if(!cover.setupForNote(note, strum))
			{
				cover.stopCover();
				activeHoldCovers.remove(key);
				return;
			}
			grpHoldCovers.add(cover);
			activeHoldCovers.set(key, cover);
			cover.playStart();
		}

		// Ultimo pedaco do sustain: fim completado.
		// Jogador toca a animacao "end"; oponente some na hora (igual FNF).
		if(note.isSustainNote && note.parent != null && note.parent.tail.length > 0
			&& note.parent.tail[note.parent.tail.length - 1] == note)
		{
			activeHoldCovers.remove(key);
			if(isPlayerNote(note)) cover.playEnd();
			else cover.stopCover();
		}
	}

	function stopHoldCover(mustPress:Bool, noteData:Int):Void
	{
		var key:String = holdCoverKey(mustPress, noteData);
		var cover:NoteHoldCover = activeHoldCovers.get(key);
		if(cover != null)
		{
			activeHoldCovers.remove(key);
			cover.stopCover();
		}
	}

	
	#if (mobile || TOUCH_CONTROLS_ALLOWED)
	/** P-Slice-style hitbox setup (camControls + Hitbox). */
	public function addMobileHitbox(defaultDrawTarget:Bool = false):Void
	{
		if (hitbox != null) return;

		var extraMode:ExtraActions = ExtraActions.NONE;
		try {
			if (MobileData.extraActions != null && Preferences.data != null && Reflect.hasField(Preferences.data, 'extraButtons'))
				extraMode = MobileData.extraActions.get(Preferences.data.extraButtons);
		} catch(e:Dynamic) {}

		try {
			hitbox = MobileData.setButtonsColors(new Hitbox(extraMode));
		} catch(e:Dynamic) {
			// Fallback ctor variants across P-Slice / lucas.mobile versions
			try { hitbox = new Hitbox(extraMode); } catch(e2:Dynamic) {
				try { hitbox = new Hitbox(); } catch(e3:Dynamic) {
					trace('[PlayState] Hitbox create failed: ' + e3);
					return;
				}
			}
		}

		camControls = new FlxCamera();
		camControls.bgColor.alpha = 0;
		FlxG.cameras.add(camControls, defaultDrawTarget);
		hitbox.cameras = [camControls];
		hitbox.visible = false;
		add(hitbox);
	}

	public function removeMobileHitbox():Void
	{
		if (hitbox != null)
		{
			try {
				hitbox.onButtonDown.remove(onHintPress);
				hitbox.onButtonUp.remove(onHintRelease);
			} catch(e:Dynamic) {}
			remove(hitbox);
			hitbox = FlxDestroyUtil.destroy(hitbox);
			hitbox = null;
		}
		if (camControls != null)
		{
			FlxG.cameras.remove(camControls);
			camControls = FlxDestroyUtil.destroy(camControls);
			camControls = null;
		}
	}

	public function addMobileTouchPad(DPad:String, Action:String):Void
	{
		if (touchPad != null) return;
		try {
			touchPad = new TouchPad(DPad, Action);
			add(touchPad);
		} catch(e:Dynamic) {
			trace('[PlayState] TouchPad create failed: ' + e);
			touchPad = null;
		}
	}

	public function addMobileTouchPadCamera(defaultDrawTarget:Bool = false):Void
	{
		if (touchPad == null) return;
		tpadCam = new FlxCamera();
		tpadCam.bgColor.alpha = 0;
		FlxG.cameras.add(tpadCam, defaultDrawTarget);
		touchPad.cameras = [tpadCam];
	}

	public function removeMobileTouchPad():Void
	{
		if (touchPad != null)
		{
			remove(touchPad);
			touchPad = FlxDestroyUtil.destroy(touchPad);
			touchPad = null;
		}
		if (tpadCam != null)
		{
			FlxG.cameras.remove(tpadCam);
			tpadCam = FlxDestroyUtil.destroy(tpadCam);
			tpadCam = null;
		}
	}

	/** Map hitbox button -> note key index (P-Slice onHintPress). */
	private function onHintPress(button:TouchButton):Void
	{
		if (button == null || button.IDs == null || button.IDs.length < 1) return;
		var buttonCode:Int = -1;
		try {
			var id0 = Std.string(button.IDs[0]);
			if (id0.startsWith('HITBOX') && button.IDs.length > 1)
				buttonCode = mobileInputIdToNoteIndex(button.IDs[1]);
			else
				buttonCode = mobileInputIdToNoteIndex(button.IDs[0]);
		} catch(e:Dynamic) {}
		if (buttonCode > -1)
			keyPressed(buttonCode);
		callOnScripts('onHintPress', [buttonCode]);
	}

	private function onHintRelease(button:TouchButton):Void
	{
		if (button == null || button.IDs == null || button.IDs.length < 1) return;
		var buttonCode:Int = -1;
		try {
			var id0 = Std.string(button.IDs[0]);
			if (id0.startsWith('HITBOX') && button.IDs.length > 1)
				buttonCode = mobileInputIdToNoteIndex(button.IDs[1]);
			else
				buttonCode = mobileInputIdToNoteIndex(button.IDs[0]);
		} catch(e:Dynamic) {}
		if (buttonCode > -1)
			keyReleased(buttonCode);
		callOnScripts('onHintRelease', [buttonCode]);
	}

	function mobileInputIdToNoteIndex(id:Dynamic):Int
	{
		var s = Std.string(id).toUpperCase();
		if (s.indexOf('LEFT') >= 0 || s.indexOf('NOTE_LEFT') >= 0) return 0;
		if (s.indexOf('DOWN') >= 0 || s.indexOf('NOTE_DOWN') >= 0) return 1;
		if (s.indexOf('UP') >= 0 || s.indexOf('NOTE_UP') >= 0) return 2;
		if (s.indexOf('RIGHT') >= 0 || s.indexOf('NOTE_RIGHT') >= 0) return 3;
		// numeric enums
		try {
			var n:Int = Std.int(id);
			if (n >= 0 && n <= 3) return n;
		} catch(e:Dynamic) {}
		return -1;
	}

	// --- Lua TouchPad helpers (P-Slice) ---
	public function makeLuaTouchPad(DPadMode:String, ActionMode:String):Void
	{
		if (luaTouchPad != null && members.contains(luaTouchPad)) return;
		try {
			luaTouchPad = new TouchPad(DPadMode, ActionMode);
			if (Preferences.data != null && Reflect.hasField(Preferences.data, 'controlsAlpha'))
				luaTouchPad.alpha = Preferences.data.controlsAlpha;
		} catch(e:Dynamic) {
			trace('[PlayState] makeLuaTouchPad failed: ' + e);
		}
	}

	public function addLuaTouchPad():Void
	{
		if (luaTouchPad == null || members.contains(luaTouchPad)) return;
		add(luaTouchPad);
	}

	public function removeLuaTouchPad():Void
	{
		if (luaTouchPad != null)
		{
			luaTouchPad.kill();
			remove(luaTouchPad);
			luaTouchPad = FlxDestroyUtil.destroy(luaTouchPad);
			luaTouchPad = null;
		}
	}
	#end

	override function destroy() {
		if (funkin.modding.scripting.psychlua.CustomSubstate.instance != null)
		{
			closeSubState();
			resetSubState();
		}

		#if LUA_ALLOWED
		for (lua in luaArray)
		{
			lua.call('onDestroy', []);
			lua.stop();
		}
		luaArray = null;
		LuaProgramming.customFunctions.clear();
		#end

		#if HSCRIPT_ALLOWED
		for (script in hscriptArray)
			if(script != null)
			{
				if(script.exists('onDestroy')) script.call('onDestroy');
				script.destroy();
			}

		hscriptArray = null;
		#end
		stagesFunc(function(stage:BaseStage) stage.destroy());

		#if VIDEOS_ALLOWED
		if(videoCutscene != null)
		{
			videoCutscene.destroy();
			videoCutscene = null;
		}
		#end

		FlxG.stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyPress);
		FlxG.stage.removeEventListener(KeyboardEvent.KEY_UP, onKeyRelease);

		FlxG.camera.setFilters([]);

		#if FLX_PITCH FlxG.sound.music.pitch = 1; #end
		FlxG.animationTimeScale = 1;

		Note.globalRgbShaders = [];
		NoteTypesConfig.clearNoteTypesData();

		NoteSplash.configs.clear();
		
		#if (mobile || TOUCH_CONTROLS_ALLOWED)
		removeMobileHitbox();
		removeMobileTouchPad();
		removeLuaTouchPad();
		#end
		instance = null;
		super.destroy();
	}

	var lastStepHit:Int = -1;
	override function stepHit()
	{
		super.stepHit();

		if(curStep == lastStepHit) {
			return;
		}

		lastStepHit = curStep;
		setOnScripts('curStep', curStep);
		callOnScripts('onStepHit');
	}

	var lastBeatHit:Int = -1;

	override function beatHit()
	{
		if(lastBeatHit >= curBeat) {
			//trace('BEAT HIT: ' + curBeat + ', LAST HIT: ' + lastBeatHit);
			return;
		}

		if (generatedMusic)
			notes.sort(FlxSort.byY, Preferences.data.downScroll ? FlxSort.ASCENDING : FlxSort.DESCENDING);

		iconP1.scale.set(1.2, 1.2);
		iconP2.scale.set(1.2, 1.2);

		iconP1.updateHitbox();
		iconP2.updateHitbox();

		characterBopper(curBeat);

		super.beatHit();
		lastBeatHit = curBeat;

		setOnScripts('curBeat', curBeat);
		callOnScripts('onBeatHit');
	}

	public function characterBopper(beat:Int):Void
	{
		// Guard danceEveryNumBeats <= 0 (avoids % 0 and "hair flying" every frame)
		if (gf != null && !gf.getAnimationName().startsWith('sing') && !gf.stunned)
		{
			var gfEvery:Int = Std.int(Math.max(1, Math.round(gfSpeed * Math.max(1, gf.danceEveryNumBeats))));
			if (beat % gfEvery == 0)
				gf.dance();
		}
		if (boyfriend != null && !boyfriend.getAnimationName().startsWith('sing') && !boyfriend.stunned)
		{
			var bfEvery:Int = Std.int(Math.max(1, boyfriend.danceEveryNumBeats));
			if (beat % bfEvery == 0)
				boyfriend.dance();
		}
		if (dad != null && !dad.getAnimationName().startsWith('sing') && !dad.stunned)
		{
			var dadEvery:Int = Std.int(Math.max(1, dad.danceEveryNumBeats));
			if (beat % dadEvery == 0)
				dad.dance();
		}
	}

	public function updateMaxComboHud():Void
	{
		if(!Preferences.data.maxComboAppear) return;
		if(comboHudText != null) comboHudText.text = 'Combo: ' + comboJudgement + ' (Max: ' + maxComboJudgement + ')';
		if(hitsHudText != null) hitsHudText.text = 'Total Notes Hits: ' + maxComboNotesHit + ' / ' + totalChartNotes;
		if(missHudText != null)
		{
			missHudText.text = 'Misses: ' + songMisses;
			missHudText.color = songMisses > 0 ? FlxColor.RED : 0xFF36EAF7;
			missHudText.alpha = songMisses > 0 ? 1 : 0.8;
		}
	}

	public function playerDance():Void
	{
		// Controlled character, plus BF (CPU) in Opponent Mode: BF has isPlayer=true,
		// so Character.update never auto-returns him to idle there.
		var chars:Array<Character> = [getPlayerCharacter()];
		if(!playsAsBF()) chars.push(getOpponentCharacter());
		for (char in chars)
		{
			if(char == null) continue;
			var anim:String = char.getAnimationName();
			if(char.holdTimer > Conductor.stepCrochet * (0.0011 #if FLX_PITCH / FlxG.sound.music.pitch #end) * char.singDuration && anim.startsWith('sing') && !anim.endsWith('miss'))
				char.dance();
		}
	}

	override function sectionHit()
	{
		if (SONG.notes[curSection] != null)
		{
			if (generatedMusic && !endingSong && !isCameraOnForcedPos)
				moveCameraSection();

			if (camZooming && FlxG.camera.zoom < 1.35 && Preferences.data.camZooms)
			{
				FlxG.camera.zoom += 0.015 * camZoomingMult;
				camHUD.zoom += 0.03 * camZoomingMult;
			}

			if (SONG.notes[curSection].changeBPM)
			{
				Conductor.bpm = SONG.notes[curSection].bpm;
				setOnScripts('curBpm', Conductor.bpm);
				setOnScripts('crochet', Conductor.crochet);
				setOnScripts('stepCrochet', Conductor.stepCrochet);
			}
			var sec = SONG.notes[curSection];
			var camFocus:String = 'player';
			try camFocus = Song.resolveSectionCamFocus(sec) catch(e:Dynamic) {
				if(sec.gfCam == true || sec.gfSection == true) camFocus = 'gf';
				else if(sec.opponentCam == true || sec.mustHitSection != true) camFocus = 'opponent';
			}
			setOnScripts('chartMustHitSection', sec.mustHitSection);
			setOnScripts('mustHitSection', sec.mustHitSection == playsAsBF());
			setOnScripts('altAnim', sec.altAnim);
			setOnScripts('gfSection', sec.gfSection);
			setOnScripts('playerCam', camFocus == 'player');
			setOnScripts('opponentCam', camFocus == 'opponent');
			setOnScripts('gfCam', camFocus == 'gf');
			setOnScripts('cameraFocus', camFocus);
		}
		super.sectionHit();

		setOnScripts('curSection', curSection);
		callOnScripts('onSectionHit');
	}

	#if LUA_ALLOWED
	public function startLuasNamed(luaFile:String)
	{
		#if MODS_ALLOWED
		var luaToLoad:String = Paths.modFolders(luaFile);
		if(!FileSystem.exists(luaToLoad))
			luaToLoad = Paths.getSharedPath(luaFile);

		if(FileSystem.exists(luaToLoad))
		#elseif sys
		var luaToLoad:String = Paths.getSharedPath(luaFile);
		if(OpenFlAssets.exists(luaToLoad))
		#end
		{
			for (script in luaArray)
				if(!script.closed && script.scriptName == luaToLoad) return false;

			new LuaProgramming(luaToLoad);
			return true;
		}
		return false;
	}
	#end

	function startWeekScripts()
	{
		var weekFileName:String = WeekData.getWeekFileName();
		if(weekFileName == null || weekFileName.length < 1) return;

		var scriptBase:String = 'scripts/weeks/$weekFileName';
		#if LUA_ALLOWED
		startLuasNamed('$scriptBase.lua');
		#end
		#if HSCRIPT_ALLOWED
		startHScriptsNamed('$scriptBase.hx');
		startHScriptsNamed('$scriptBase.hxc');
		#end
	}

	#if HSCRIPT_ALLOWED
	function modchartsEnabled():Bool
	{
		// Preferences.modcharts (when present) + metadata useModCharts
		try
		{
			var pref:Dynamic = Reflect.field(Preferences.data, 'modcharts');
			if(pref == false) return false;
		}
		catch(e:Dynamic) {}
		return true;
	}

	public function startModchartNamed(scriptBase:String)
	{
		if(!modchartsEnabled()) return;

		#if HSCRIPT_ALLOWED
		startHScriptsNamed('$scriptBase.hx');
		startHScriptsNamed('$scriptBase.hxc');
		#end
		startModchartXmlNamed('$scriptBase.xml');
	}

	public function startModchartXmlNamed(scriptFile:String):Bool
	{
		if(!modchartsEnabled()) return false;

		#if MODS_ALLOWED
		var scriptToLoad:String = Paths.modFolders(scriptFile);
		if(!FileSystem.exists(scriptToLoad))
			scriptToLoad = Paths.getSharedPath(scriptFile);
		#else
		var scriptToLoad:String = Paths.getSharedPath(scriptFile);
		#end

		if(FileSystem.exists(scriptToLoad))
		{
			if(modchartXmlPaths.contains(scriptToLoad)) return false;
			try
			{
				var xml:Xml = Xml.parse(File.getContent(scriptToLoad));
				modchartXmls.push(xml);
				modchartXmlPaths.push(scriptToLoad);
				trace('initialized modchart xml successfully: $scriptToLoad');
				return true;
			}
			catch(e:Dynamic)
			{
				trace('failed to initialize modchart xml: $scriptToLoad - $e');
			}
		}
		return false;
	}

	function callOnModchartXmlPushed(event:EventNote)
	{
		if(!modchartsEnabled()) return;
		if(modchartXmls.length < 1) return;

		for (xml in modchartXmls)
		{
			var root:Xml = firstModchartXmlElement(xml);
			if(root == null) continue;

			for (node in root.elements())
			{
				if(node.nodeName != 'onModChartPushed' && node.nodeName != 'event') continue;
				var eventName:String = modchartXmlAttr(node, 'name', '*');
				if(eventName != '*' && eventName != event.event) continue;

				for (action in node.elements())
					runModchartXmlAction(action, event);
			}
		}
	}

	function runModchartXmlAction(action:Xml, event:EventNote)
	{
		switch(action.nodeName)
		{
			case 'precacheSound':
				var path:String = modchartXmlValue(action, event, 'path', '');
				if(path.length > 0) Paths.sound(path);

			case 'precacheImage':
				var path:String = modchartXmlValue(action, event, 'path', '');
				if(path.length > 0) Paths.image(path);

			case 'trace':
				trace(modchartXmlValue(action, event, 'text', ''));
		}
	}

	function firstModchartXmlElement(xml:Xml):Xml
	{
		if(xml.nodeType == Xml.Element) return xml;
		if(xml.nodeType != Xml.Document) return null;

		for (child in xml)
		{
			var found:Xml = firstModchartXmlElement(child);
			if(found != null) return found;
		}
		return null;
	}

	function modchartXmlAttr(xml:Xml, name:String, fallback:String):String
		return xml.exists(name) ? xml.get(name) : fallback;

	function modchartXmlValue(xml:Xml, event:EventNote, attr:String, fallback:String):String
	{
		var value:String = modchartXmlAttr(xml, attr, fallback);
		if(value == 'name' || value == '$' + 'name') return event.event;
		if(value == 'value1' || value == '$' + 'value1') return event.value1 != null ? event.value1 : '';
		if(value == 'value2' || value == '$' + 'value2') return event.value2 != null ? event.value2 : '';
		if(value == 'strumTime' || value == '$' + 'strumTime') return Std.string(event.strumTime);
		return value;
	}

	public function startHScriptsNamed(scriptFile:String)
	{
		#if MODS_ALLOWED
		var scriptToLoad:String = Paths.modFolders(scriptFile);
		if(!FileSystem.exists(scriptToLoad))
			scriptToLoad = Paths.getSharedPath(scriptFile);
		#else
		var scriptToLoad:String = Paths.getSharedPath(scriptFile);
		#end

		if(FileSystem.exists(scriptToLoad))
		{
			if (Iris.instances.exists(scriptToLoad)) return false;

			initHScript(scriptToLoad);
			return true;
		}
		return false;
	}

	public function startScriptsInFolder(scriptFolder:String)
	{
		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		for (folder in Mods.directoriesWithFile(Paths.getSharedPath(), scriptFolder))
		{
			if(folder == null || !FileSystem.exists(folder) || !FileSystem.isDirectory(folder)) continue;
			for (file in FileSystem.readDirectory(folder))
			{
				var path:String = folder;
				if(!path.endsWith('/') && !path.endsWith('\\')) path += '/';
				path += file;
				if(FileSystem.isDirectory(path)) continue;

				var lower:String = file.toLowerCase();
				#if LUA_ALLOWED
				if(lower.endsWith('.lua'))
					startLuasNamed(scriptFolder + file);
				#end

				#if HSCRIPT_ALLOWED
				if(isHScriptFile(file) && !Iris.instances.exists(path))
					initHScript(path);
				#end
			}
		}
		#end
	}

	inline function isHScriptFile(file:String):Bool
	{
		var lower:String = file.toLowerCase();
		return lower.endsWith('.hx') || lower.endsWith('.hxc');
	}

	function startStateScriptsInFolder(folder:String)
	{
		if(folder == null || !FileSystem.exists(folder) || !FileSystem.isDirectory(folder)) return;

		for (file in FileSystem.readDirectory(folder))
		{
			var path:String = folder;
			if(!path.endsWith('/') && !path.endsWith('\\')) path += '/';
			path += file;

			if(FileSystem.isDirectory(path))
			{
				// notestyle: loaded per-style later; mods: modSettings only (not PlayState scripts)
				var dirName:String = file.toLowerCase();
				if(dirName == 'notestyle' || dirName == 'mods')
					continue;
				startStateScriptsInFolder(path);
				continue;
			}

			var lower:String = file.toLowerCase();
			#if LUA_ALLOWED
			if(lower.endsWith('.lua'))
			{
				var rel:String = StringTools.replace(path, '\\', '/');
				var idx:Int = rel.indexOf('scripts/states/');
				if(idx >= 0) rel = rel.substr(idx);
				else rel = 'scripts/states/' + file;
				startLuasNamed(rel);
			}
			#end

			#if HSCRIPT_ALLOWED
			if(isHScriptFile(file) && !Iris.instances.exists(path))
				initHScript(path);
			#end
		}
	}

	public function initHScript(file:String)
	{
		var newScript:HScriptProgramming = null;
		try
		{
			newScript = new HScriptProgramming(null, file);
			if (newScript.exists('onCreate')) newScript.call('onCreate');
			trace('initialized hscript interp successfully: $file');
			hscriptArray.push(newScript);
		}
		catch(e:IrisError)
		{
			var pos:HScriptInfos = cast {fileName: file, showLine: false};
			Iris.error(Printer.errorToString(e, false), pos);
			var newScript:HScriptProgramming = cast (Iris.instances.get(file), HScriptProgramming);
			if(newScript != null)
				newScript.destroy();
		}
	}
	#end

	public function callOnScripts(funcToCall:String, args:Array<Dynamic> = null, ignoreStops = false, exclusions:Array<String> = null, excludeValues:Array<Dynamic> = null):Dynamic {
		var returnVal:Dynamic = LuaUtils.Function_Continue;
		if(args == null) args = [];
		if(exclusions == null) exclusions = [];
		if(excludeValues == null) excludeValues = [LuaUtils.Function_Continue];

		var result:Dynamic = callOnLuas(funcToCall, args, ignoreStops, exclusions, excludeValues);
		if(result == null || excludeValues.contains(result)) result = callOnHScript(funcToCall, args, ignoreStops, exclusions, excludeValues);
		return result;
	}

	public function callOnLuas(funcToCall:String, args:Array<Dynamic> = null, ignoreStops = false, exclusions:Array<String> = null, excludeValues:Array<Dynamic> = null):Dynamic {
		var returnVal:Dynamic = LuaUtils.Function_Continue;
		#if LUA_ALLOWED
		if(args == null) args = [];
		if(exclusions == null) exclusions = [];
		if(excludeValues == null) excludeValues = [LuaUtils.Function_Continue];

		var arr:Array<LuaProgramming> = [];
		for (script in luaArray)
		{
			if(script.closed)
			{
				arr.push(script);
				continue;
			}

			if(exclusions.contains(script.scriptName))
				continue;

			var myValue:Dynamic = script.call(funcToCall, args);
			if((myValue == LuaUtils.Function_StopLua || myValue == LuaUtils.Function_StopAll) && !excludeValues.contains(myValue) && !ignoreStops)
			{
				returnVal = myValue;
				break;
			}

			if(myValue != null && !excludeValues.contains(myValue))
				returnVal = myValue;

			if(script.closed) arr.push(script);
		}

		if(arr.length > 0)
			for (script in arr)
				luaArray.remove(script);
		#end
		return returnVal;
	}

	public function callOnHScript(funcToCall:String, args:Array<Dynamic> = null, ?ignoreStops:Bool = false, exclusions:Array<String> = null, excludeValues:Array<Dynamic> = null):Dynamic {
		var returnVal:Dynamic = LuaUtils.Function_Continue;

		#if HSCRIPT_ALLOWED
		if(exclusions == null) exclusions = new Array();
		if(excludeValues == null) excludeValues = new Array();
		excludeValues.push(LuaUtils.Function_Continue);

		var len:Int = hscriptArray.length;
		if (len < 1)
			return returnVal;

		for(script in hscriptArray)
		{
			@:privateAccess
			if(script == null || !script.exists(funcToCall) || exclusions.contains(script.origin))
				continue;

			var callValue = script.call(funcToCall, args);
			if(callValue != null)
			{
				var myValue:Dynamic = callValue.returnValue;

				if((myValue == LuaUtils.Function_StopHScript || myValue == LuaUtils.Function_StopAll) && !excludeValues.contains(myValue) && !ignoreStops)
				{
					returnVal = myValue;
					break;
				}

				if(myValue != null && !excludeValues.contains(myValue))
					returnVal = myValue;
			}
		}
		#end

		return returnVal;
	}

	public function setOnScripts(variable:String, arg:Dynamic, exclusions:Array<String> = null) {
		if(exclusions == null) exclusions = [];
		setOnLuas(variable, arg, exclusions);
		setOnHScript(variable, arg, exclusions);
	}

	public function setOnLuas(variable:String, arg:Dynamic, exclusions:Array<String> = null) {
		#if LUA_ALLOWED
		if(exclusions == null) exclusions = [];
		for (script in luaArray) {
			if(exclusions.contains(script.scriptName))
				continue;

			script.set(variable, arg);
		}
		#end
	}

	public function setOnHScript(variable:String, arg:Dynamic, exclusions:Array<String> = null) {
		#if HSCRIPT_ALLOWED
		if(exclusions == null) exclusions = [];
		for (script in hscriptArray) {
			if(exclusions.contains(script.origin))
				continue;

			script.set(variable, arg);
		}
		#end
	}

	function strumPlayAnim(isDad:Bool, id:Int, time:Float, ?extraIndex:Int = -1) {
		var spr:StrumNote = null;
		if(extraIndex != null && extraIndex >= 0)
		{
			var grp = getExtraStrumline(extraIndex);
			if(grp != null) spr = grp.members[id];
		}
		else if(isDad) {
			spr = opponentStrums.members[id];
		} else {
			spr = playerStrums.members[id];
		}

		if(spr != null) {
			spr.playAnim('confirm', true);
			spr.resetAnim = time;
		}
	}

	public var ratingName:String = 'N/A';
	public var ratingPercent:Float;
	public var ratingFC:String;
	public function RecalculateRating(badHit:Bool = false, scoreBop:Bool = true)
	{
		setOnScripts('score', songScore);
		setOnScripts('misses', songMisses);
		setOnScripts('hits', songHits);
		setOnScripts('combo', comboJudgement);
		setOnScripts('comboJudgement', comboJudgement);

		var ret:Dynamic = callOnScripts('onRecalculateRating', null, true);
		if(ret != LuaUtils.Function_Stop)
		{
			ratingName = 'N/A';
			if(totalPlayed != 0) //Prevent divide by 0
			{
				// Accuracy (0.0 - 1.0)
				ratingPercent = Math.min(1, Math.max(0, totalNotesHit / totalPlayed));

				// Rank from Accuracy (letter only, no FC)
				ratingName = Rank.applyToPlayState(ratingPercent, songMisses);
			}
			fullComboFunction();
		}
		setOnScripts('rating', ratingPercent);
		setOnScripts('ratingName', ratingName);
		setOnScripts('ratingFC', ratingFC);
		setOnScripts('totalPlayed', totalPlayed);
		setOnScripts('totalNotesHit', totalNotesHit);
		updateScore(badHit, scoreBop); // score will only update after rating is calculated, if it's a badHit, it shouldn't bounce
		#if DISCORD_ALLOWED
		// Keep Discord stats live (Vs Dave style: Score | Misses | Accuracy | Rank)
		if (autoUpdateRPC && !paused && !isDead)
			resetRPC(Conductor.songPosition > 0);
		#end
	}

	#if ACHIEVEMENTS_ALLOWED
	private function checkForAchievement(achievesToCheck:Array<String> = null)
	{
		if(chartingMode) return;

		var usedPractice:Bool = (Preferences.getGameplaySetting('practice') || Preferences.getGameplaySetting('botplay'));
		if(cpuControlled) return;

		for (name in achievesToCheck) {
			if(!Achievements.exists(name)) continue;

			var unlock:Bool = false;
			var weekFileName:String = WeekData.getWeekFileName();
			if(name == weekFileName + '-beat')
			{
				unlock = isStoryMode && storyPlaylist.length <= 1 && !changedDifficulty && !usedPractice;
			}
			else if(name == weekFileName + '_nomiss')
			{
				if(isStoryMode && campaignMisses + songMisses < 1 && Difficulty.getString().toUpperCase() == 'HARD'
					&& storyPlaylist.length <= 1 && !changedDifficulty && !usedPractice)
					unlock = true;
			}
			else // common achievements
			{
				switch(name)
				{
					case 'ur_bad':
						unlock = (ratingPercent < 0.2 && !practiceMode);

					case 'ur_good':
						unlock = (ratingPercent >= 1 && !usedPractice);

					case 'oversinging':
						unlock = (boyfriend.holdTimer >= 10 && !usedPractice);

					case 'hype':
						unlock = (!boyfriendIdled && !usedPractice);

					case 'two_keys':
						unlock = (!usedPractice && keysPressed.length <= 2);

					case 'pico_opponent_mode':
						unlock = (opponentMode && !usedPractice);

					case 'toastie':
						unlock = (!Preferences.data.cacheOnGPU && !Preferences.data.shaders && Preferences.isLowQuality && !Preferences.data.antialiasing);
					#if BASE_GAME_FILES
					case 'debugger':
						unlock = (songName == 'test' && !usedPractice);
					#end
				}
			}
			if(unlock) Achievements.unlock(name);
		}
	}
	#end

	#if (!flash && sys)
	public var runtimeShaders:Map<String, Array<String>> = new Map<String, Array<String>>();
	#end
	public function createRuntimeShader(shaderName:String):ErrorHandledRuntimeShader
	{
		#if (!flash && sys)
		if(!Preferences.data.shaders) return new ErrorHandledRuntimeShader(shaderName);

		if(!runtimeShaders.exists(shaderName) && !initLuaShader(shaderName))
		{
			FlxG.log.warn('Shader $shaderName is missing!');
			return new ErrorHandledRuntimeShader(shaderName);
		}

		var arr:Array<String> = runtimeShaders.get(shaderName);
		return new ErrorHandledRuntimeShader(shaderName, arr[0], arr[1]);
		#else
		FlxG.log.warn("Platform unsupported for Runtime Shaders!");
		return null;
		#end
	}

	public function initLuaShader(name:String, ?glslVersion:Int = 120)
	{
		if(!Preferences.data.shaders) return false;

		#if (!flash && sys)
		if(runtimeShaders.exists(name))
		{
			FlxG.log.warn('Shader $name was already initialized!');
			return true;
		}

		for (folder in Mods.directoriesWithFile(Paths.getSharedPath(), 'shaders/'))
		{
			var frag:String = folder + name + '.frag';
			var vert:String = folder + name + '.vert';
			var found:Bool = false;
			if(FileSystem.exists(frag))
			{
				frag = File.getContent(frag);
				found = true;
			}
			else frag = null;

			if(FileSystem.exists(vert))
			{
				vert = File.getContent(vert);
				found = true;
			}
			else vert = null;

			if(found)
			{
				runtimeShaders.set(name, [frag, vert]);
				//trace('Found shader $name!');
				return true;
			}
		}
			#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
			addTextToDebug('Missing shader $name .frag AND .vert files!', FlxColor.RED);
			#else
			FlxG.log.warn('Missing shader $name .frag AND .vert files!');
			#end
		#else
		FlxG.log.warn('This platform doesn\'t support Runtime Shaders!');
		#end
		return false;
	}
}