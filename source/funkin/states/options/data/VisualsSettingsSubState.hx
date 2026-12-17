package funkin.states.options.data;

import funkin.states.options.config.*;
import funkin.utils.windows.Main;

class VisualsSettingsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = Language.getPhrase('visuals_menu', 'Visuals Settings Menu');
		rpcTitle = 'Visuals Settings Menu';

		var option:Option = new Option('Disable Note Splashes',
			'If unchecked,\nhitting "Sick Judgement" notes won\'t show particles.',
			'noteSplashes',
			BOOL);
		addOption(option);

		var option:Option = new Option('Note Splash Opacity',
			'How much transparent should the Note Splashes be.',
			'splashAlpha',
			PERCENT);
		option.scrollSpeed = 1.6;
		option.minValue = 0.0;
		option.maxValue = 1;
		option.changeValue = 0.1;
		option.decimals = 1;
		addOption(option);

		var option:Option = new Option('Hide HUD',
			'If checked, hides most HUD elements.',
			'hideHud',
			BOOL);
		addOption(option);

		var option:Option = new Option('Combo Position:',
			'Changes,\nthe position where the combo should appear on the screen',
			'positonsCombo',
			STRING,
			['Hud', 'Game']);
		addOption(option);

		var option:Option = new Option('Time Bar:',
			'Change,\nthe type of time you want to appear in the Time Ber.',
			'timeBarType',
			STRING,
			['Default', 'Combined', 'Percentage']);
		addOption(option);

		var option:Option = new Option('Disable Flashing Lights',
			"Uncheck this if you're sensitive to flashing lights!",
			'flashing',
			BOOL);
		addOption(option);

		var option:Option = new Option('Disable Camera Zooms',
			"If unchecked,\nthe camera won't zoom in on a beat hit.",
			'camZooms',
			BOOL);
		addOption(option);

		var option:Option = new Option('Score Text Grow on Hit',
			"If unchecked,\nDisables the Score text growing\neverytime you hit a note.",
			'scoreZoom',
			BOOL);
		addOption(option);

		var option:Option = new Option('Health Bar Opacity:',
			'How much transparent should the health bar and icons be.',
			'healthBarAlpha',
			PERCENT);
		option.scrollSpeed = 1.6;
		option.minValue = 0.0;
		option.maxValue = 1;
		option.changeValue = 0.1;
		option.decimals = 1;
		addOption(option);

		#if !mobile
		var option:Option = new Option('Framerate Display:',
			"Choose,\nThe Display Type for the Framerate",
			'FPSDisplay',
			STRING,
			['Disabled', 'FPS Only', 'FPS and Memory', 'Everything']);
		addOption(option);
		option.onChange = onChangeDebugDisplay;

		var option:Option = new Option('Framerate Opacity:',
			'Choose,\nThe Transparency Level for the Framerate Background.',
			'FPSOpacity',
			PERCENT);
		option.scrollSpeed = 1;
		option.minValue = 0;
		option.maxValue = 1;
		option.changeValue = 0.1;
		option.decimals = 1;
		addOption(option);
		option.onChange = onChangeDebugDisplayBG;
		#end

		#if CHECK_FOR_UPDATES
		var option:Option = new Option('Activate Check for Updates',
			'If unchecked,\nit will not notify you when a new version of the engine has been released..',
			'engineUpdate',
			BOOL);
		addOption(option);
		#end

		#if DISCORD_ALLOWED
		var option:Option = new Option('Discord Rich Presence',
			"Uncheck this to prevent accidental leaks, it will hide the Application from your \"Playing\" box on Discord",
			'discordRPC',
			BOOL);
		addOption(option);
		#end

		super();
	}

	override function destroy()
	{
		super.destroy();
	}

	#if !mobile
	function onChangeDebugDisplay()
	{
		if(Main.fpsVar != null)
		{
			Main.fpsVar.visible = (Preferences.data.FPSDisplay != 'Disabled');
			Main.fpsVar.updateDebugType(Preferences.data.FPSDisplay);
		}
	}
	function onChangeDebugDisplayBG()
	{
		if(Main.fpsVar != null)
			Main.fpsVar.updateBackgroundAlpha(Preferences.data.FPSOpacity);
	}
	#end
}