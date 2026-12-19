package funkin.states.options;

class OptionsMenuState extends MusicBeatState
{
	private var grpOptions:FlxTypedGroup<Alphabet>;
	private static var curSelected:Int = 0;
	public static var menuBG:FlxSprite;
	public static var onPlayState:Bool = false;

	var options:Array<String> = [
		'Note Colors',
		'Controls',
		'Adjust Delay and Combo',
		'Graphics',
		'Visuals',
		'Gameplay',
		'Chart Editor Options'
		#if PICO_ALLOWED , 'Pico Engine Options' #end
		#if VSLICE_ALLOWED , 'V-Slice Options' #end
		#if TRANSLATIONS_ALLOWED , 'Language Options' #end
		#if MODS_ALLOWED , 'Mods Menu' #end
	];

	function openSelectedSubstate(label:String)
	{
		if(label != 'Adjust Delay and Combo' && funnyCam != null)
			funnyCam.visible = persistentUpdate = false;
		switch(label)
		{
			case 'Note Colors': openSubState(new funkin.states.options.data.NotesColorSubState());
			case 'Controls': openSubState(new funkin.states.options.data.ControlsSubState());
			case 'Graphics': openSubState(new funkin.states.options.data.GraphicsSettingsSubState());
			case 'Visuals': openSubState(new funkin.states.options.data.VisualsSettingsSubState());
			case 'Gameplay': openSubState(new funkin.states.options.data.GameplaySettingsSubState());
			case 'Adjust Delay and Combo': MusicBeatState.switchState(new funkin.states.options.data.NoteOffsetState());
			case 'Pico Engine Options': openSubState(new funkin.states.options.data.PicoEngineOptionsSubState());
			case 'V-Slice Options': openSubState(new funkin.states.options.data.VSliceOptionsSubState());
			case 'Language Options': openSubState(new funkin.translations.options.LanguageSubState());
			case 'Chart Editor Options': openSubState(new funkin.states.options.data.ChartEditorOptionsSubState());
			case 'Mods Menu': MusicBeatState.switchState(new funkin.modding.ModsMenuState(null, true));
		}
	}
 
	private var mainCam:FlxCamera;
	public static var funnyCam:FlxCamera;
	private var camFollow:FlxObject;
	private var camFollowPos:FlxObject;
	var selectorLeft:Alphabet;
	var optionsReset:FlxText;
	override function create()
	{
		// P-Slice style: separate camera for the options list, smoothly following selection
		mainCam = initPsychCamera();
		funnyCam = new FlxCamera();
		funnyCam.bgColor.alpha = 0;
		FlxG.cameras.add(funnyCam, false);
		camFollow = new FlxObject(0, 0, 1, 1);
		camFollowPos = new FlxObject(0, 0, 1, 1);
		add(camFollow);
		add(camFollowPos);
		funnyCam.follow(camFollowPos);

		#if DISCORD_ALLOWED
		DiscordClient.changePresence("In Options Menu");
		#end

		var bg:FlxSprite = new FlxSprite().loadGraphic(Paths.image('menus/menuDesat'));
		bg.antialiasing = Preferences.data.antialiasing;
		bg.color = 0xFFea71fd;
		bg.setGraphicSize(Std.int(bg.width * 1.175));
		bg.updateHitbox();
		bg.screenCenter();
		add(bg);

		grpOptions = new FlxTypedGroup<Alphabet>();
		add(grpOptions);

		for (num => option in options)
		{
			var optionText:Alphabet = new Alphabet(0, 0, Language.getPhrase('options_$option', option), true);
			optionText.screenCenter();
			optionText.y += (92 * (num - (options.length / 2))) + 45;
			optionText.cameras = [funnyCam];
			grpOptions.add(optionText);
		}
		selectorLeft = new Alphabet(0, 0, '>', true);
		selectorLeft.cameras = [funnyCam];
		add(selectorLeft);

		changeSelection(0, false);
		optionsReset = new FlxText(0, FlxG.height - 36, FlxG.width, '', 16);
		optionsReset.text = Language.getPhrase('options_reset', 'Press Reset Button To Default Options');
		optionsReset.setFormat(Paths.font('vcr.ttf'), 16, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		optionsReset.borderSize = 1.25;
		optionsReset.scrollFactor.set();
		add(optionsReset);

		Preferences.saveSettings();
		try FlxG.sound.playMusic(Paths.music('menus/options_menu/option-song')) catch(e:Dynamic) {}
		super.create();
	}

	override function closeSubState()
	{
		super.closeSubState();
		Preferences.saveSettings();
		persistentUpdate = true;
		if(funnyCam != null) funnyCam.visible = true;
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		var lerpVal:Float = Math.max(0, Math.min(1, elapsed * 7.5));
		if(camFollowPos != null && camFollow != null)
			camFollowPos.setPosition(635, FlxMath.lerp(camFollowPos.y, camFollow.y, lerpVal));

		if (controls.UI_UP_P)
			changeSelection(-1);
		if (controls.UI_DOWN_P)
			changeSelection(1);

		if (controls.RESET)
		{
			// Restore Preferences to engine defaults (same idea as Psych "Reset to Default")
			try
			{
				if(Reflect.hasField(Preferences, 'loadDefault') || Reflect.hasField(Preferences, 'resetToDefaults'))
				{
					if(Reflect.hasField(Preferences, 'resetToDefaults'))
						Reflect.callMethod(Preferences, Reflect.field(Preferences, 'resetToDefaults'), []);
					else
						Reflect.callMethod(Preferences, Reflect.field(Preferences, 'loadDefault'), []);
				}
				else if(Preferences.defaultData != null)
				{
					// Copy defaultData fields into data
					for (key in Reflect.fields(Preferences.defaultData))
					{
						try Reflect.setField(Preferences.data, key, Reflect.field(Preferences.defaultData, key)) catch(e:Dynamic) {}
					}
				}
				Preferences.saveSettings();
				FlxG.sound.play(Paths.sound('menus/main_menu/confirm_menu_sound'));
				if(optionsReset != null)
				{
					optionsReset.text = Language.getPhrase('options_reset_done', 'Options Reset To Default');
					optionsReset.color = FlxColor.LIME;
				}
			}
			catch(e:Dynamic)
			{
				trace('Reset Default Options Failed' + e);
				FlxG.sound.play(Paths.sound('menus/main_menu/cancel_menu_sound'));
			}
		}
		else if (controls.BACK)
		{
			FlxG.sound.play(Paths.sound('menus/main_menu/cancel_menu_sound'));
			if(onPlayState)
			{
				if(PlayState.SONG != null)
				funkin.states.stages.StageData.loadDirectory(PlayState.SONG);
				LoadingScreenState.loadAndSwitchState(new PlayState());
				if(FlxG.sound.music != null)
					FlxG.sound.music.volume = 0;
			}
			else
			{
				try FlxG.sound.playMusic(Paths.music('menus/main_menu/freakyMenu')) catch(e:Dynamic) {}
				MusicBeatState.switchState(new funkin.states.menus.MainMenuState());
			}
		}
		else if (controls.ACCEPT && options.length > 0)
			openSelectedSubstate(options[curSelected]);
	}
	
	function changeSelection(change:Int = 0, playSound:Bool = true)
	{
		if(options == null || options.length < 1) return;
		curSelected = FlxMath.wrap(curSelected + change, 0, options.length - 1);

		for (num => item in grpOptions.members)
		{
			item.targetY = num - curSelected;
			item.alpha = 0.6;
			if (item.targetY == 0)
			{
				item.alpha = 1;
				if(camFollow != null)
				{
					var thing:Float = grpOptions.members.length > 6 ? grpOptions.members.length * 2 : 0;
					camFollow.setPosition(635, item.y + 100 - thing);
				}
				if(selectorLeft != null)
				{
					selectorLeft.x = item.x - 63;
					selectorLeft.y = item.y;
				}
			}
		}
		if(playSound) FlxG.sound.play(Paths.sound('menus/main_menu/scroll_menu_sound'));
	}

	override function destroy()
	{
		Preferences.loadPrefs();
		super.destroy();
	}
}
