package funkin.states.options.data;

class ChartEditorOptionsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = 'Chart Editor Settings Menu';
		rpcTitle = 'Chart Editor Settings Menu';

		var option:Option = new Option('Enable Chart Auto Save',
			'If checked,\nall charts in the Chart Editor will be saved to the backup folder.',
			'enableAutoSave',
			BOOL);
		addOption(option);

		var option:Option = new Option('Chart Autosave Time:',
			'Change,\nthe time to save a chart in the Chart Editor.',
			'EditorSaveTime',
			PERCENT);
		option.minValue = 0;
		option.maxValue = 30;
		option.changeValue = 1;
		addOption(option);

		var option:Option = new Option('Chart Autosave File Limit:',
			'Change,\nthe time it takes to save a file in the Chart Editor.',
			'EditorSaveLimit',
			PERCENT);
		option.minValue = 0;
		option.maxValue = 50;
		option.changeValue = 1;
		addOption(option);
		super();
	}
}
