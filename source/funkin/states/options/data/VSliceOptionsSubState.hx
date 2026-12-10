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

		//var option:Option = new Option('Enable V-Slice health bar',
			//'If Checked,\nit will use the health bar from the base Friday Night Funkin'.',
			//'useVSliceHealthBar',
			//BOOL);
		//addOption(option);

		// var option:Option = new Option('Disable Mouse Skin',
			//'If unchecked,\nit will no longer use the base game Mouse Cursor Skin.',
			//'useMouseSkin',
			//BOOL);
		//addOption(option);

		var option:Option = new Option('Enable Hold Note',
			'If checked,\na "holding" animation will play during a sustained note after it has been pressed.',
			'holdCoverAppear',
			BOOL);
		addOption(option);

		var option:Option = new Option('Disable V-Slice Hold Note Animation',
			'If unchecked,\ncharacters will not perform a Psych Engine animation during a sustained note.',
			'characterNoHoldAnimation',
			BOOL);
		addOption(option);
		super();
	}
}
