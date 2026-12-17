package funkin.states.options.data;

class PicoEngineOptionsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = Language.getPhrase("pico_setting_menu", "Pico Engine Settings Menu");
		rpcTitle = "Pico Engine Settings Menu";

		var option:Option = new Option('Characters Note Skins',
			"Change\nthe Characters Note Skins",
			'useCharactersNoteSkins',
			STRING,
			['Both', 'Player', 'Opponent', 'Disabled']);
		addOption(option);

		//var option:Option = new Option('Disable Pop Up Score',
			//'If unchecked,\nthe use of Pop Up Score will not appear on the screen (Caution: Use this if your PC is low-end or does not have a video card).',
			//'disablePopUpScore',
			//BOOL);
		//addOption(option);

		//var option:Option = new Option('Disable Misses On Shit Judgement',
			//'If unchecked,\nhitting a "shit" note will not result in a miss.',
			//'disableShitMisses',
			//BOOL);
		//addOption(option);

		//var option:Option = new Option('Framerate Skin:',
			//'Somewhat Self-Explanatory',
			//'FPSSkin',
			//STRING);
			//['Default', 'FNF Base Game', 'Psych Engine']);
		//addOption(option);

		var option:Option = new Option('Enable Max Combo',
			'If unchecked,\nthe Max Combo does not appear on screen during gameplay.',
			'maxComboAppear',
			BOOL);
		addOption(option);

		var option:Option = new Option('Time Bar Color',
			'If checked,\nThe time bar uses the opponent character color.',
			'addTimeBarColor',
			BOOL);
		addOption(option);

		var option:Option = new Option('Enable Developer Mode',
			'If Unchecked,\nIt will no longer be possible to use editors within the engine.',
			'useDevMode',
			BOOL);
		addOption(option);
		super();
	}
}