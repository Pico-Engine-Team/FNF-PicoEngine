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
			['Both', 'Player', 'Opponent']);
		addOption(option);

		var option:Option = new Option('Enable Max Combo',
			'If unchecked,\nthe Max Combo does not appear on screen during gameplay.',
			'maxComboAppear',
			BOOL);
		addOption(option);

		var option:Option = new Option('Enable Hold Note',
			'If checked,\nDuring a sustained note the character will not play an animation for it.',
			'holdCoverAppear',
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