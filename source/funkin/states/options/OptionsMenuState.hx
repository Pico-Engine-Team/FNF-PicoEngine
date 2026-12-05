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
		'Gameplay'
		#if PICO_ALLOWED , 'Pico Engine Options' #end
		#if TRANSLATIONS_ALLOWED , 'Language Options' #end
	];

	function openSelectedSubstate(label:String)
	{
		switch(label)
		{
			case 'Note Colors': openSubState(new funkin.states.options.data.NotesColorSubState());
			case 'Controls': openSubState(new funkin.states.options.data.ControlsSubState());
			case 'Graphics': openSubState(new funkin.states.options.data.GraphicsSettingsSubState());
			case 'Visuals': openSubState(new funkin.states.options.data.VisualsSettingsSubState());
			case 'Gameplay': openSubState(new funkin.states.options.data.GameplaySettingsSubState());
			case 'Adjust Delay and Combo': MusicBeatState.switchState(new funkin.states.options.data.NoteOffsetState());
			case 'Pico Engine Options': openSubState(new funkin.states.options.data.PicoEngineOptionsSubState());
			case 'Language Options': openSubState(new funkin.translations.options.LanguageSubState());
		}
	}
 
	var selectorLeft:Alphabet;
	var optionsReset:FlxText;
	override function create()
	{
		#if DISCORD_ALLOWED
		DiscordClient.changePresence("In Options Menu");
		#end

		var bg:FlxSprite = new FlxSprite().loadGraphic(Paths.image('menus/menuDesat'));
		bg.antialiasing = Preferences.data.antialiasing;
		bg.color = 0xFFea71fd;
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
			grpOptions.add(optionText);
		}
		selectorLeft = new Alphabet(0, 0, '>', true);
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
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);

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
				FlxG.sound.play(Paths.sound('confirmMenu'));
				if(optionsReset != null)
				{
					optionsReset.text = Language.getPhrase('options_reset_done', 'Options Reset To Default');
					optionsReset.color = FlxColor.LIME;
				}
			}
			catch(e:Dynamic)
			{
				trace('Reset Default Options Failed' + e);
				FlxG.sound.play(Paths.sound('cancelMenu'));
			}
		}
		else if (controls.BACK)
		{
			FlxG.sound.play(Paths.sound('cancelMenu'));
			if(onPlayState)
			{
				if(PlayState.SONG != null)
				funkin.states.stages.StageData.loadDirectory(PlayState.SONG);
				LoadingScreenMenuState.loadAndSwitchState(new PlayState());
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
				if(selectorLeft != null)
				{
					selectorLeft.x = item.x - 63;
					selectorLeft.y = item.y;
				}
			}
		}
		if(playSound) FlxG.sound.play(Paths.sound('scrollMenu'));
	}

	override function destroy()
	{
		Preferences.loadPrefs();
		super.destroy();
	}
}