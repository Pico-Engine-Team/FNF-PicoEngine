package funkin.states.options.data;

class GameplaySettingsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = Language.getPhrase('gameplay_menu', 'Gameplay Settings');
		rpcTitle = 'Gameplay Settings Menu'; //for Discord Rich Presence

		//I'd suggest using "Downscroll" as an example for making your own option since it is the simplest here
		var option:Option = new Option('Enable Downscroll', //Name
			'If checked,\nNotes Go Down instead of Up, simple enough.', //Description
			'downScroll', //Save data variable name
			BOOL); //Variable type
		addOption(option);

		var option:Option = new Option('Enable Middlescroll',
			'If checked,\nYour Notes get Centered.',
			'middleScroll',
			BOOL);
		addOption(option);

		var option:Option = new Option('Disable Opponent Notes',
			'If unchecked,\nOpponent Notes Get Hidden.',
			'opponentStrums',
			BOOL);
		addOption(option);

		var option:Option = new Option('Disable Ghost Tapping',
			"If checked,\nyou won't get misses from pressing keys\nwhile there are no notes able to be hit.",
			'ghostTapping',
			BOOL);
		addOption(option);
		
		var option:Option = new Option('Game Auto Pause',
			"If checked,\nthe Game Automatically pauses if the screen isn't on focus.",
			'gameAutoPuase',
			BOOL);
		addOption(option);
		option.onChange = onChangeGameAutoPuase;

		var option:Option = new Option('Disable Reset Button',
			"If unchecked,\nthe Reset Button will cause you to die during a song..",
			'noReset',
			BOOL);
		addOption(option);

		var option:Option = new Option('Sustains As One Note',
			"If checked,\nHold Notes can't be pressed if you miss,\nand count as a single Hit/Miss.\nUncheck this if you prefer the old Input System.",
			'guitarHeroSustains',
			BOOL);
		addOption(option);

		var option:Option = new Option('Use Marvelous Judgement',
			'If checked,\n add Marvelous as a bonus judgement above Sick.',
			'useEpicRankings',
			BOOL);
		addOption(option);

		var option:Option = new Option('Accuracy Style',
			"Changes,\nAccuracy Type In Socre Text",
			'changeAccuracy',
			STRING,
			['Both', 'Accuracy', 'Rank']);
		addOption(option);

		var option:Option = new Option('Hitsound Volume',
			'Funny notes does \"Tick!\" when you hit them.',
			'hitsoundVolume',
			PERCENT);
		addOption(option);
		option.scrollSpeed = 1.6;
		option.minValue = 0.0;
		option.maxValue = 1;
		option.changeValue = 0.1;
		option.decimals = 1;
		option.onChange = onChangeHitsoundVolume;

		var option:Option = new Option('Rating Offset',
			'Changes,\nhow late/early you have to hit for a "Sick"\nHigher values mean you have to hit later.',
			'ratingOffset',
			INT);
		option.displayFormat = '%vms';
		option.scrollSpeed = 20;
		option.minValue = -30;
		option.maxValue = 30;
		addOption(option);

		var option:Option = new Option('Marvelous! Hit Window',
			'Changes,\nthe amount of time you have\nfor hitting a "Marvelous" in milliseconds.',
			'marvelousWindow',
			FLOAT);
		option.displayFormat = '%vms';
		option.scrollSpeed = 15;
		option.minValue = 15.0;
		option.maxValue = 45.0;
		option.changeValue = 0.1;
		addOption(option);

		var option:Option = new Option('Sick! Hit Window',
			'Changes,\nthe amount of time you have\nfor hitting a "Sick" in milliseconds.',
			'sickWindow',
			FLOAT);
		option.displayFormat = '%vms';
		option.scrollSpeed = 15;
		option.minValue = 15.0;
		option.maxValue = 45.0;
		option.changeValue = 0.1;
		addOption(option);

		var option:Option = new Option('Good Hit Window',
			'Changes,\nthe amount of time you have\nfor hitting a "Good" in milliseconds.',
			'goodWindow',
			FLOAT);
		option.displayFormat = '%vms';
		option.scrollSpeed = 30;
		option.minValue = 15.0;
		option.maxValue = 90.0;
		option.changeValue = 0.1;
		addOption(option);

		var option:Option = new Option('Bad Hit Window',
			'Changes,\nthe amount of time you have\nfor hitting a "Bad" in milliseconds.',
			'badWindow',
			FLOAT);
		option.displayFormat = '%vms';
		option.scrollSpeed = 60;
		option.minValue = 15.0;
		option.maxValue = 135.0;
		option.changeValue = 0.1;
		addOption(option);

		var option:Option = new Option('Safe Frames',
			'Changes,\nhow many frames you have for\nhitting a note earlier or late.',
			'safeFrames',
			FLOAT);
		option.scrollSpeed = 5;
		option.minValue = 2;
		option.maxValue = 10;
		option.changeValue = 0.1;
		addOption(option);
		super();
	}

	function onChangeHitsoundVolume()
	{
		var vol:Float = Preferences.data != null ? Preferences.data.hitsoundVolume : 1;
		try FlxG.sound.play(Paths.sound('hitsound'), vol) catch(e:Dynamic) {}
	}

	function onChangeGameAutoPuase()
		FlxG.autoPause = Preferences.data.gameAutoPuase;
}