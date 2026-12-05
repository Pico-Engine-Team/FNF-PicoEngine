package funkin.states.options.data;

class PicoEngineOptionsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = Language.getPhrase("pico_menu", "Pico Engine Settings Menu");
		rpcTitle = "Pico Engine Settings Menu";

		var option:Option = new Option('Enable Max Combo',
			'If unchecked,\nthe Max Combo does not appear on screen during gameplay.',
			'maxComboAppear',
			BOOL);
		addOption(option);

		//var option:Option = new Option('Enable V-Slice Hub',
			//'If unchecked, the base game's health bar will no longer be used.',
			//'SliceHub',
			//BOOL);
		//addOption(option);

		var option:Option = new Option('Enable Hold Note',
			'If checked,\nDuring a sustained note the character will not play an animation for it.',
			'holdCoverAppear',
			BOOL);
		addOption(option);

		var option:Option = new Option('V-Slice Hold Note Animation',
			'If unchecked,\nCharacters do not perform a V-Slice-style animation.',
			'characterNoHoldAnimation',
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