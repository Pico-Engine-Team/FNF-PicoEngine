package funkin.utils.engines.pico;

import openfl.utils.Assets as OpenFlAssets;
import openfl.utils.AssetType;
using StringTools;

/**
 * Boot / menu asset preload controlled by Preferences.data.assetPreload.
 *
 * Off  → skip
 * Song → only used during song LoadingScreen (see LoadingScreenState)
 * Full → also precache common menu/UI on first TitleState
 *
 * Call from TitleState.create() (once):
 *   funkin.utils.engines.pico.AssetBootPreload.runIfEnabled();
 */
class AssetBootPreload
{
	static var didBootPreload:Bool = false;

	public static function isOff():Bool
	{
		try
		{
			var v:String = Std.string(Reflect.field(Preferences.data, 'assetPreload'));
			if(v == null) return false;
			v = v.toLowerCase();
			return v == 'off' || v == 'disabled' || v == 'none';
		}
		catch(e:Dynamic) return false;
	}

	public static function isFull():Bool
	{
		try
		{
			var v:String = Std.string(Reflect.field(Preferences.data, 'assetPreload'));
			return v != null && v.toLowerCase() == 'full';
		}
		catch(e:Dynamic) return false;
	}

	/** Song load preload allowed (Song or Full). */
	public static function allowSongPreload():Bool
	{
		return !isOff();
	}

	static var didFullAssetsPreload:Bool = false;
	static var fullAssetsModSignature:String = null;

	/** Graphics Settings > Preload Assets (Preferences.preloadAssets). */
	public static function preloadAssetsEnabled():Bool
	{
		try return Reflect.field(Preferences.data, 'preloadAssets') == true
		catch(e:Dynamic) return false;
	}

	static function modSignature():String
	{
		#if MODS_ALLOWED
		try return Mods.parseList().enabled.join('|') + '#' + Mods.currentModDirectory
		catch(e:Dynamic) return '';
		#else
		return '';
		#end
	}

	/**
	 * Preload Assets ligado: preload de todas as pastas de assets da build
	 * (shared, pico_assets, week_assets/base_game ja renomeados pra assets/,
	 * songs) uma vez por sessao/mod, reusando o cache do Paths.
	 * Fora, de proposito: videos e o audio de todas as musicas
	 * (assets/songs/**/Inst/Voices) - decodificar tudo estouraria a RAM;
	 * o Inst/Voices da musica atual continua carregando no PlayState.
	 */
	public static function preloadAllAssets():Void
	{
		if(!preloadAssetsEnabled()) return;
		var sig:String = modSignature();
		if(didFullAssetsPreload && sig == fullAssetsModSignature) return;
		didFullAssetsPreload = true;
		fullAssetsModSignature = sig;

		var images:Int = 0;
		var sounds:Int = 0;
		var texts:Int = 0;
		try
		{
			for (path in OpenFlAssets.list(AssetType.IMAGE))
			{
				if(path == null || !path.startsWith('assets/')) continue;
				if(path.contains('/videos/')) continue;
				if(Paths.preloadBitmapFile(path)) images++;
			}
		}
		catch(e:Dynamic) trace('[AssetBootPreload] image list: ' + e);
		try
		{
			for (path in OpenFlAssets.list(AssetType.SOUND))
			{
				if(path == null || !path.startsWith('assets/')) continue;
				// Audio de todas as musicas fica fora (RAM); sons/musicas de
				// menu e UI entram.
				if(path.startsWith('assets/songs/')) continue;
				if(Paths.preloadSoundFile(path)) sounds++;
			}
		}
		catch(e:Dynamic) trace('[AssetBootPreload] sound list: ' + e);
		try
		{
			for (path in OpenFlAssets.list(AssetType.TEXT))
			{
				if(path == null || !path.startsWith('assets/')) continue;
				var low:String = path.toLowerCase();
				if(!(low.endsWith('.json') || low.endsWith('.xml') || low.endsWith('.txt'))) continue;
				if(Paths.preloadTextFile(path)) texts++;
			}
		}
		catch(e:Dynamic) trace('[AssetBootPreload] text list: ' + e);
		trace('[AssetBootPreload] Preload Assets: ' + images + ' imagens, '
			+ sounds + ' sons, ' + texts + ' textos em cache');
	}

	public static function runIfEnabled():Void
	{
		// Preload Assets (Graphics) vale independente do assetPreload antigo.
		preloadAllAssets();
		if(didBootPreload) return;
		if(!isFull()) return;
		didBootPreload = true;

		try
		{
			preloadImage('logo');
			preloadImage('mainmenu/menuBG');
			preloadImage('mainmenu/menuDesat');
			preloadImage('mainmenu/menuBGMagenta');
			preloadMusic('menus/main_menu/freakyMenu');
			preloadSound('mmenus_main_menu/confirm_menu_sound');
			preloadSound('menus/main_menu/cancel_menu_sound');
			preloadSound('menus/main_menu/scroll_menu_sound');
			trace('[AssetBootPreload] Full boot preload done');
		}
		catch(e:Dynamic)
		{
			trace('[AssetBootPreload] ' + e);
		}
	}

	static function preloadImage(key:String):Void
	{
		if(key == null || key.length < 1) return;
		try Paths.image(key) catch(e:Dynamic) {}
	}

	static function preloadMusic(key:String):Void
	{
		if(key == null || key.length < 1) return;
		try Paths.music(key) catch(e:Dynamic) {}
	}

	static function preloadSound(key:String):Void
	{
		if(key == null || key.length < 1) return;
		try Paths.sound(key) catch(e:Dynamic) {}
	}
}
