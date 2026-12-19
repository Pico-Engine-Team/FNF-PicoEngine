package funkin.states.menus.data;

import funkin.data.WeekData;
import funkin.play.components.Highscore;
import funkin.play.components.SongMeta;
import funkin.play.data.Difficulty;
import funkin.states.stages.StageData;

import funkin.states.menus.components.MenuItem;
import funkin.states.menus.components.MenuCharacter;

import lucas.vslice.VsliceOptions;
import funkin.substates.ResetScoreSubState;

import flixel.group.FlxGroup;
import flixel.graphics.FlxGraphic;

class StoryModeMenuState extends MusicBeatState
{
	private static var lastDifficultyName:String = '';
	public static var weekCompleted:Map<String, Bool> = new Map<String, Bool>();
	private static var lastDifficultyByWeek:Map<String, String> = new Map<String, String>();
	private static var curWeek:Int = 0;

	var levelText:FlxText;
	var curDifficulty:Int = 1;
	var txtWeekTitle:FlxText;
	var bgSprite:FlxSprite;

	var txtTracklist:FlxText;
	var grpWeekText:FlxTypedGroup<MenuItem>;
	var grpWeekCharacters:FlxTypedGroup<MenuCharacter>;
	var grpLocks:FlxTypedGroup<FlxSprite>;

	var difficultySelectors:FlxGroup;
	var sprDifficulty:FlxSprite;
	var leftArrow:FlxSprite;
	var rightArrow:FlxSprite;
	var loadedWeeks:Array<WeekData> = [];
	override function create()
	{
		Paths.clearStoredMemory();
		Paths.clearUnusedMemory();

		persistentUpdate = persistentDraw = true;
		PlayState.isStoryMode = true;
		WeekData.reloadWeekFiles(true);

		#if DISCORD_ALLOWED
		DiscordClient.changePresence("In Story Mode Menu", "Selecting the Week"); // Updating Discord Rich Presence
		#end

		if(WeekData.weeksList.length < 1)
		{
			persistentUpdate = false;
			FlxTransitionableState.skipNextTransIn = true;
			MusicBeatState.switchState(new funkin.states.ErrorState("NO WEEKS ADDED FOR STORY MODE\n\nPress ACCEPT to go to the Week Editor Menu.\nPress BACK to return to Main Menu.",
			function() MusicBeatState.switchState(new funkin.states.editors.data.WeekEditorState()),
			function() MusicBeatState.switchState(new funkin.states.menus.MainMenuState())));
			return;
		}
		if(curWeek >= WeekData.weeksList.length) curWeek = 0;

		levelText = new FlxText(10, 10, 0, Language.getPhrase('levels_score', 'HIGHSCORE: ({1})', [lerpScore]), 36);
		levelText.setFormat(Paths.font("vcr.ttf"), 32);

		txtWeekTitle = new FlxText(FlxG.width * 0.7, 10, 0, "", 32);
		txtWeekTitle.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, RIGHT);
		txtWeekTitle.alpha = 0.7;

		var ui_tex = Paths.getSparrowAtlas('menus/storymode_menu/ui/menu_ui');
		var bgYellow:FlxSprite = new FlxSprite(0, 56).makeGraphic(FlxG.width, 386, 0xFFF9CF51);
		bgSprite = new FlxSprite(0, 56);

		grpWeekText = new FlxTypedGroup<MenuItem>();
		add(grpWeekText);

		var blackBarThingie:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, 56, FlxColor.BLACK);
		add(blackBarThingie);

		grpWeekCharacters = new FlxTypedGroup<MenuCharacter>();

		grpLocks = new FlxTypedGroup<FlxSprite>();
		add(grpLocks);

		var num:Int = 0;
		var itemTargetY:Float = 0;
		for (i in 0...WeekData.weeksList.length)
		{
			var weekFile:WeekData = WeekData.weeksLoaded.get(WeekData.weeksList[i]);
			var isLocked:Bool = weekIsLocked(WeekData.weeksList[i]);
			if(weekFile != null && (!isLocked || !weekFile.hiddenUntilUnlocked))
			{
				loadedWeeks.push(weekFile);
				WeekData.setDirectoryFromWeek(weekFile);
				var weekThing:MenuItem = new MenuItem(0, bgSprite.y + 396, WeekData.weeksList[i]);
				weekThing.y += ((weekThing.height + 20) * num);
				weekThing.ID = num;
				weekThing.targetY = itemTargetY;
				itemTargetY += Math.max(weekThing.height, 110) + 10;
				grpWeekText.add(weekThing);
				weekThing.screenCenter(X);
				if (isLocked)
				{
					var lock:FlxSprite = new FlxSprite(weekThing.width + 10 + weekThing.x);
					lock.antialiasing = Preferences.data.antialiasing;
					if(ui_tex != null)
					{
						lock.frames = ui_tex;
						lock.animation.addByPrefix('lock', 'lock');
						lock.animation.play('lock');
					}
					else
					{
						lock.makeGraphic(32, 32, 0xFF888888);
					}
					lock.ID = num;
					grpLocks.add(lock);
				}
				num++;
			}
		}

		if(loadedWeeks.length < 1)
		{
			persistentUpdate = false;
			FlxTransitionableState.skipNextTransIn = true;
			MusicBeatState.switchState(new funkin.states.ErrorState("NO WEEKS ADDED FOR STORY MODE\n\nPress ACCEPT to go to the Week Editor Menu.\nPress BACK to return to Main Menu.",
			function() MusicBeatState.switchState(new funkin.states.editors.data.WeekEditorState()),
			function() MusicBeatState.switchState(new funkin.states.menus.MainMenuState())));
			return;
		}
		WeekData.setDirectoryFromWeek(loadedWeeks[0]);
		var charArray:Array<String> = loadedWeeks[0].weekCharacters;
		for (char in 0...3)
		{
			var weekCharacterThing:MenuCharacter = new MenuCharacter((FlxG.width * 0.25) * (1 + char) - 150, charArray[char]);
			weekCharacterThing.y += 70;
			grpWeekCharacters.add(weekCharacterThing);
		}

		difficultySelectors = new FlxGroup();
		add(difficultySelectors);

		leftArrow = new FlxSprite(850, grpWeekText.members[0].y + 10);
		leftArrow.antialiasing = Preferences.data.antialiasing;
		if(ui_tex != null)
		{
			leftArrow.frames = ui_tex;
			leftArrow.animation.addByPrefix('idle', "arrow left");
			leftArrow.animation.addByPrefix('press', "arrow push left");
			leftArrow.animation.play('idle');
		}
		else
		{
			leftArrow.makeGraphic(32, 32, 0xFFFFFFFF);
		}
		difficultySelectors.add(leftArrow);

		Difficulty.resetList();
		if(lastDifficultyName == '')
		{
			lastDifficultyName = Difficulty.getDefault();
		}
		curDifficulty = Math.round(Math.max(0, Difficulty.defaultList.indexOf(lastDifficultyName)));
		
		sprDifficulty = new FlxSprite(0, leftArrow.y);
		sprDifficulty.antialiasing = Preferences.data.antialiasing;
		difficultySelectors.add(sprDifficulty);

		rightArrow = new FlxSprite(leftArrow.x + 376, leftArrow.y);
		rightArrow.antialiasing = Preferences.data.antialiasing;
		if(ui_tex != null)
		{
			rightArrow.frames = ui_tex;
			rightArrow.animation.addByPrefix('idle', 'arrow right');
			rightArrow.animation.addByPrefix('press', "arrow push right", 24, false);
			rightArrow.animation.play('idle');
		}
		else
		{
			rightArrow.makeGraphic(32, 32, 0xFFFFFFFF);
		}
		difficultySelectors.add(rightArrow);

		add(bgYellow);
		add(bgSprite);
		add(grpWeekCharacters);

		var tracksSprite:FlxSprite = new FlxSprite(FlxG.width * 0.07 + 100, bgSprite.y + 425).loadGraphic(Paths.image('storyMode/ui/song_tracks_menu'));
		tracksSprite.antialiasing = Preferences.data.antialiasing;
		tracksSprite.x -= tracksSprite.width/2;
		add(tracksSprite);

		txtTracklist = new FlxText(FlxG.width * 0.05, tracksSprite.y + 60, 0, "", 32);
		txtTracklist.alignment = CENTER;
		txtTracklist.font = Paths.font("vcr.ttf");
		txtTracklist.color = 0xFFe55777;
		add(txtTracklist);
		add(levelText);
		add(txtWeekTitle);

		changeWeek();
		changeDifficulty();
		super.create();
	}

	override function closeSubState()
	{
		persistentUpdate = true;
		changeWeek();
		super.closeSubState();
	}

	override function update(elapsed:Float)
	{
		if(WeekData.weeksList.length < 1)
		{
			if (controls.BACK && !movedBack && !selectedWeek)
			{
				FlxG.sound.play(Paths.sound('menus/main_menu/cancel_menu_sound'));
				movedBack = true;
				MusicBeatState.switchState(new funkin.states.menus.MainMenuState());
			}
			super.update(elapsed);
			return;
		}
		if(intendedScore != lerpScore)
		{
			lerpScore = Math.floor(FlxMath.lerp(intendedScore, lerpScore, Math.exp(-elapsed * 30)));
			if(Math.abs(intendedScore - lerpScore) < 10) lerpScore = intendedScore;
		}
		if (!movedBack && !selectedWeek)
		{
			var changeDiff = false;
			if (controls.UI_UP_P)
			{
				changeWeek(-1);
				FlxG.sound.play(Paths.sound('menus/main_menu/scroll_menu_sound'));
				changeDiff = true;
			}

			if (controls.UI_DOWN_P)
			{
				changeWeek(1);
				FlxG.sound.play(Paths.sound('menus/main_menu/scroll_menu_sound'));
				changeDiff = true;
			}

			if(FlxG.mouse.wheel != 0)
			{
				FlxG.sound.play(Paths.sound('menus/main_menu/scroll_menu_sound'), 0.4);
				changeWeek(-FlxG.mouse.wheel);
				changeDifficulty();
			}

			if (controls.UI_RIGHT)
				rightArrow.animation.play('press')
			else
				rightArrow.animation.play('idle');

			if (controls.UI_LEFT)
				leftArrow.animation.play('press');
			else
				leftArrow.animation.play('idle');

			if (controls.UI_RIGHT_P)
				changeDifficulty(1);
			else if (controls.UI_LEFT_P)
				changeDifficulty(-1);
			else if (changeDiff)
				changeDifficulty();

			else if(controls.RESET)
			{
				persistentUpdate = false;
				openSubState(new ResetScoreSubState('', curDifficulty, '', curWeek));
			}
			else if (controls.ACCEPT)
				selectWeek();
		}

		if (controls.BACK && !movedBack && !selectedWeek)
		{
			FlxG.sound.play(Paths.sound('menus/main_menu/cancel_menu_sound'));
			movedBack = true;
			MusicBeatState.switchState(new funkin.states.menus.MainMenuState());
		}

		super.update(elapsed);
		
		if(grpWeekText != null && grpWeekText.length > 0 && curWeek >= 0 && curWeek < grpWeekText.length)
		{
			var offY:Float = grpWeekText.members[curWeek].targetY;
			for (num => item in grpWeekText.members)
				if(item != null)
					item.y = FlxMath.lerp(item.targetY - offY + 480, item.y, Math.exp(-elapsed * 10.2));
		}

		for (num => lock in grpLocks.members)
		{
			if(lock == null) continue;
			var itemIdx:Int = lock.ID;
			if(itemIdx < 0 || itemIdx >= grpWeekText.length) continue;
			var weekItem = grpWeekText.members[itemIdx];
			if(weekItem == null) continue;
			lock.y = weekItem.y + weekItem.height/2 - lock.height/2;
		}
	}

	var movedBack:Bool = false;
	var selectedWeek:Bool = false;
	var stopspamming:Bool = false;

	function selectWeek()
	{
		if (!weekIsLocked(loadedWeeks[curWeek].fileName))
		{
			var songArray:Array<String> = PlayState.buildStoryPlaylist(loadedWeeks[curWeek]);
			if(songArray.length < 1)
			{
				FlxG.sound.play(Paths.sound('menus/main_menu/cancel_menu_sound'));
				return;
			}

			// Nevermind that's stupid lmao
			try
			{
				PlayState.storyPlaylist = songArray;
				PlayState.storyHiddenSongs = WeekData.parseHiddenStorySongs(loadedWeeks[curWeek].hideStorySongs);
				PlayState.isStoryMode = true;
				selectedWeek = true;

				PlayState.storyDifficulty = curDifficulty;

				var firstVar:String = PlayState.getStorySongVariation(PlayState.storyPlaylist[0]);
				var firstHint:Dynamic = firstVar.length > 0 ? { songVariation: firstVar, variation: firstVar, song: PlayState.storyPlaylist[0] } : null;
				PlayState.loadSongWithVariationFallback(PlayState.storyPlaylist[0], cast firstHint, curDifficulty, firstVar.length > 0);
				PlayState.campaignScore = 0;
				PlayState.campaignMisses = 0;
			}
			catch(e:Dynamic)
			{
				trace('ERROR! $e');
				return;
			}
			
			if (stopspamming == false)
			{
				FlxG.sound.play(Paths.sound('menus/main_menu/confirm_menu_sound'));

				grpWeekText.members[curWeek].isFlashing = true;
				for (char in grpWeekCharacters.members)
				{
					if (char.character != '' && char.hasConfirmAnimation)
					{
						char.animation.play('confirm');
					}
				}
				stopspamming = true;
			}

			var directory = StageData.forceNextDirectory;
			LoadingScreenState.loadNextDirectory();
			StageData.forceNextDirectory = directory;

			@:privateAccess
			if(PlayState._lastLoadedModDirectory != Mods.currentModDirectory)
			{
				trace('CHANGED MOD DIRECTORY, RELOADING STUFF');
				Paths.freeGraphicsFromMemory();
			}
			LoadingScreenState.prepareToSong();
			new FlxTimer().start(1, function(tmr:FlxTimer)
			{
				#if !SHOW_LOADING_SCREEN FlxG.sound.music.stop(); #end
				LoadingScreenState.loadAndSwitchState(new PlayState(), true);
				funkin.states.menus.data.FreeplayMenuState.destroyFreeplayVocals();
			});
			
			#if (MODS_ALLOWED && DISCORD_ALLOWED)
			DiscordClient.loadModRPC();
			#end
		}
		else FlxG.sound.play(Paths.sound('menus/main_menu/cancel_menu_sound'));
	}

	function changeDifficulty(change:Int = 0):Void
	{
		curDifficulty += change;

		if (curDifficulty < 0)
			curDifficulty = Difficulty.list.length-1;
		if (curDifficulty >= Difficulty.list.length)
			curDifficulty = 0;

		WeekData.setDirectoryFromWeek(loadedWeeks[curWeek]);

		var diff:String = Difficulty.getString(curDifficulty, false);
		if (Paths.fileExists('images/storymenu/difficulties/' + Paths.formatToSongPath(diff) + ".xml",BINARY))
		{
			var newFrames = Paths.getSparrowAtlas('storymenu/difficulties/' + Paths.formatToSongPath(diff));
			if(newFrames != null)
			{
				sprDifficulty.frames = newFrames;
				sprDifficulty.animation.addByPrefix('idle', 'idle0', 24, true);
			}

			if (VsliceOptions.FLASHBANG)
				sprDifficulty.animation.play('idle');
			else if(sprDifficulty.animation.getByName('idle') != null)
				sprDifficulty.animation.play('idle');
			sprDifficulty.x = leftArrow.x + 60;
			sprDifficulty.x += (308 - sprDifficulty.width) / 3;
			sprDifficulty.alpha = 0;
			sprDifficulty.y = leftArrow.y - sprDifficulty.height + 50;

			FlxTween.cancelTweensOf(sprDifficulty);
			FlxTween.tween(sprDifficulty, {y: sprDifficulty.y + 30, alpha: 1}, 0.07);
		}
		else
		{
			var newImage:FlxGraphic = Paths.image('storymenu/difficulties/' + Paths.formatToSongPath(diff));
			if (newImage == null)
			{
				// Fallback: blank / hide rather than HaxeFlixel logo
				sprDifficulty.makeGraphic(1, 1, 0x00000000);
				sprDifficulty.alpha = 0;
			}
			else if (sprDifficulty.graphic != newImage)
			{
				sprDifficulty.loadGraphic(newImage);
				sprDifficulty.x = leftArrow.x + 60;
				sprDifficulty.x += (308 - sprDifficulty.width) / 3;
				sprDifficulty.alpha = 0;
				sprDifficulty.y = leftArrow.y - sprDifficulty.height + 50;

				FlxTween.cancelTweensOf(sprDifficulty);
				FlxTween.tween(sprDifficulty, {y: sprDifficulty.y + 30, alpha: 1}, 0.07);
			}
		}
		lastDifficultyName = diff;
		lastDifficultyByWeek.set(loadedWeeks[curWeek].fileName, diff);

		#if !switch
		intendedScore = Highscore.getWeekScore(loadedWeeks[curWeek].fileName, curDifficulty);
		#end
	}

	var lerpScore:Int = 49324858;
	var intendedScore:Int = 0;
	function changeWeek(change:Int = 0):Void
	{
		curWeek += change;

		if (curWeek >= loadedWeeks.length)
			curWeek = 0;
		if (curWeek < 0)
			curWeek = loadedWeeks.length - 1;

		var leWeek:WeekData = loadedWeeks[curWeek];
		WeekData.setDirectoryFromWeek(leWeek);

		var leName:String = Language.getPhrase('storyname_${leWeek.fileName}', leWeek.storyName);
		txtWeekTitle.text = leName.toUpperCase();
		txtWeekTitle.x = FlxG.width - (txtWeekTitle.width + 10);

		var unlocked:Bool = !weekIsLocked(leWeek.fileName);
		for (num => item in grpWeekText.members)
		{
			item.alpha = 0.6;
			if (num - curWeek == 0 && unlocked)
				item.alpha = 1;
		}

		bgSprite.visible = true;
		var assetName:String = leWeek.weekBackground;
		if(assetName == null || assetName.length < 1) {
			bgSprite.visible = false;
		} else {
			bgSprite.loadGraphic(Paths.image('storymenu/backgrounds/menu_' + assetName));
		}
		PlayState.storyWeek = curWeek;

		Difficulty.loadFromWeek(leWeek, false);
		// Story Mode: songStoryDifficulties from first song's metadata
		try
		{
			var storySongs:Array<String> = PlayState.buildStoryPlaylist(leWeek);
			if(storySongs.length > 0)
			{
				var storyMeta = SongMeta.load(Paths.formatToSongPath(storySongs[0]));
				if(storyMeta != null)
				{
					var storyDiffs:Array<String> = storyMeta.getStoryDifficulties();
					if(storyDiffs != null && storyDiffs.length > 0) Difficulty.list = storyDiffs;
				}
			}
		}
		catch(e:Dynamic) {}
		difficultySelectors.visible = unlocked;

		curDifficulty = getWeekDifficultyIndex(leWeek);
		// Force difficulty art + score refresh (index alone does not update sprDifficulty)
		changeDifficulty(0);
		updateText();
	}

	function getWeekDifficultyIndex(week:WeekData):Int
	{
		var saved:String = lastDifficultyByWeek.get(week.fileName);
		var savedIndex:Int = getDifficultyIndex(saved);
		if(savedIndex > -1)
			return savedIndex;

		var lastIndex:Int = getDifficultyIndex(lastDifficultyName);
		if(lastIndex > -1)
			return lastIndex;

		var defaultIndex:Int = getDifficultyIndex(Difficulty.getDefault());
		return defaultIndex > -1 ? defaultIndex : 0;
	}

	function getDifficultyIndex(?name:String):Int
	{
		if(name == null || name.length < 1)
			return -1;

		var cleanName:String = Difficulty.getSuffixName(name);
		for (i in 0...Difficulty.list.length)
			if(Difficulty.getSuffixName(Difficulty.list[i]) == cleanName)
				return i;
		return -1;
	}

	function weekIsLocked(name:String):Bool {
		if(name == null) return false;
		var leWeek:WeekData = WeekData.weeksLoaded.get(name);
		if(leWeek == null) return false;
		var before:String = leWeek.weekBefore;
		if(before == null) before = '';
		return (!leWeek.startUnlocked && before.length > 0 && (!weekCompleted.exists(before) || !weekCompleted.get(before)));
	}

	function updateText()
	{
		var weekArray:Array<String> = loadedWeeks[curWeek].weekCharacters;
		for (i in 0...grpWeekCharacters.length) {
			grpWeekCharacters.members[i].changeCharacter(weekArray[i]);
		}

		var leWeek:WeekData = loadedWeeks[curWeek];
		var stringThing:Array<String> = WeekData.visibleStorySongNames(leWeek);

		txtTracklist.text = '';
		for (i in 0...stringThing.length)
		{
			txtTracklist.text += stringThing[i] + '\n';
		}
		txtTracklist.text = txtTracklist.text.toUpperCase();
		txtTracklist.screenCenter(X);
		txtTracklist.x -= FlxG.width * 0.35;

		#if !switch
		intendedScore = Highscore.getWeekScore(loadedWeeks[curWeek].fileName, curDifficulty);
		#end
	}
}