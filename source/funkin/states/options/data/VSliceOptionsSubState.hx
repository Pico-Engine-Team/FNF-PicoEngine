package funkin.states.options.data;

class VSliceOtionsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = Language.getPhrase("vslice_setting_menu", "V-Slice Settings Menu (W.I.P)");
		rpcTitle = "V-Slice Settings Menu";

		//var option:Option = new Option('Disable Results Screen',
			//'If Unchecked,\nthe use of the Results Screen will not appear at the end of each song.',
			//'useResultsScreen',
			//BOOL);
		//addOption(option);

		//var option:Option = new Option('Disable Stickers',
			//'If unchecked,\nthe use of a sticker does not appear during a transition.',
			//'useStickers',
			//BOOL);
		//addOption(option);

		// var option:Option = new Option('Enable V-Slice health bar',
			//'If unchecked,\nit will not use the health bar from the base game of Friday Night Funkin'.',
			//'useVSliceHealthBar',
			//BOOL);
		//addOption(option);

		var option:Option = new Option('Enable Hold Note',
			'If enabled,\n An Animation showing a "hold" action will appear during a Sustained Note.',
			'holdCoverAppear',
			BOOL);
		addOption(option);

		var option:Option = new Option('V-Slice Hold Note Animation',
			'If unchecked,\nCharacters do not perform a V-Slice Style animation.',
			'characterNoHoldAnimation',
			BOOL);
		addOption(option);

		super();
	}
}