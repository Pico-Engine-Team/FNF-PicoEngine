package funkin.utils.api;

#if DISCORD_ALLOWED
import Sys.sleep;
import sys.thread.Thread;
import lime.app.Application;

import hxdiscord_rpc.Discord;
import hxdiscord_rpc.Types;
import flixel.util.FlxStringUtil;

/** Alias so `import funkin.utils.api.DiscordAPI` resolves. Prefer DiscordClient. */
typedef DiscordAPI = DiscordClient;

class DiscordClient
{
	public static var isInitialized:Bool = false;
	private inline static final _defaultID:String = "1399999583391715359";
	public static var clientID(default, set):String = _defaultID;
	private static var presence:DiscordPresence = new DiscordPresence();
	// hides this field from scripts and reflection in general
	@:unreflective private static var __thread:Thread;

	public static function check()
	{
		var enabled:Bool = false;
		try
		{
			if (Preferences.data != null)
				enabled = Preferences.data.discordRPC == true;
		}
		catch (e:Dynamic) {}

		if (enabled)
			initialize();
		else if (isInitialized)
			shutdown();
	}

	public static function prepare()
	{
		var enabled:Bool = false;
		try
		{
			if (Preferences.data != null)
				enabled = Preferences.data.discordRPC == true;
		}
		catch (e:Dynamic) {}

		if (!isInitialized && enabled)
			initialize();

		try
		{
			if (Application.current != null && Application.current.window != null)
			{
				Application.current.window.onClose.add(function() {
					if (isInitialized) shutdown();
				});
			}
		}
		catch (e:Dynamic) {}
	}

	public dynamic static function shutdown()
	{
		if (!isInitialized)
		{
			isInitialized = false;
			return;
		}
		isInitialized = false;
		try
		{
			Discord.Shutdown();
		}
		catch (e:Dynamic)
		{
			trace('Discord: Shutdown error → ' + e);
		}
	}

	private static function onReady(request:cpp.RawConstPointer<DiscordUser>):Void
	{
		try
		{
			if (request == null)
			{
				changePresence();
				return;
			}

			final user = cast (request[0].username, String);
			final discriminator = cast (request[0].discriminator, String);

			var message = '(Discord) Connected to User ';
			if (discriminator != null && discriminator != '0') // Old discriminators
				message += '($user#$discriminator)';
			else // New Discord IDs/Discriminator system
				message += '($user)';

			trace(message);
		}
		catch (e:Dynamic)
		{
			trace('Discord: onReady error → ' + e);
		}
		changePresence();
	}

	private static function onError(errorCode:Int, message:cpp.ConstCharStar):Void
	{
		try
		{
			trace('Discord: Error ($errorCode: ${cast(message, String)})');
		}
		catch (e:Dynamic)
		{
			trace('Discord: Error ($errorCode)');
		}
	}

	private static function onDisconnected(errorCode:Int, message:cpp.ConstCharStar):Void
	{
		try
		{
			trace('Discord: Disconnected ($errorCode: ${cast(message, String)})');
		}
		catch (e:Dynamic)
		{
			trace('Discord: Disconnected ($errorCode)');
		}
	}

	public static function initialize()
	{
		try
		{
			var discordHandlers:DiscordEventHandlers = DiscordEventHandlers.create();
			discordHandlers.ready = cpp.Function.fromStaticFunction(onReady);
			discordHandlers.disconnected = cpp.Function.fromStaticFunction(onDisconnected);
			discordHandlers.errored = cpp.Function.fromStaticFunction(onError);
			Discord.Initialize(clientID != null ? clientID : _defaultID, cpp.RawPointer.addressOf(discordHandlers), 1, null);
		}
		catch (e:Dynamic)
		{
			trace('Discord: Initialize failed → ' + e);
			isInitialized = false;
			return;
		}

		if (!isInitialized) trace("Discord Client initialized");

		if (__thread == null)
		{
			__thread = Thread.create(() ->
			{
				while (true)
				{
					try
					{
						if (isInitialized)
						{
							#if DISCORD_DISABLE_IO_THREAD
							Discord.UpdateConnection();
							#end
							Discord.RunCallbacks();
						}
					}
					catch (e:Dynamic) {}

					// Wait 1 second until the next loop...
					Sys.sleep(1.0);
				}
			});
		}
		isInitialized = true;
	}

	/**
	 * Vs Dave / Psych-style gameplay stats line for Discord state.
	 * Format: Score: 0 | Misses: 0 | Accuracy: 0% | Rank: ?
	 */
	public static function formatGameplayStats(?score:Int = 0, ?misses:Int = 0, ?accuracy:Float = 0, ?rank:String = '?'):String
	{
		var accPct:Float = accuracy;
		// Accept 0-1 (PlayState.ratingPercent) or already 0-100
		if (accPct >= 0 && accPct <= 1.0001)
			accPct *= 100;

		var accStr:String = FlxStringUtil.formatMoney(accPct, true, false);
		// formatMoney may add decimals; keep one decimal max like engines often do
		if (accStr.indexOf('.') >= 0)
		{
			var parts = accStr.split('.');
			if (parts.length > 1 && parts[1].length > 1)
				accStr = parts[0] + '.' + parts[1].substr(0, 1);
		}

		var rankStr:String = (rank != null && rank.length > 0) ? rank : '?';
		if (rankStr == 'N/A') rankStr = '?';

		return 'Score: ' + score + ' | Misses: ' + misses + ' | Accuracy: ' + accStr + '% | Rank: ' + rankStr;
	}

	/**
	 * Build full Discord state for a song (display name + difficulty + stats).
	 */
	public static function formatSongState(songDisplay:String, difficulty:String, ?score:Int = 0, ?misses:Int = 0, ?accuracy:Float = 0, ?rank:String = '?'):String
	{
		var head:String = songDisplay != null ? songDisplay : 'Unknown';
		if (difficulty != null && difficulty.length > 0)
			head += ' (' + difficulty + ')';
		return head + '\n' + formatGameplayStats(score, misses, accuracy, rank);
	}

	/**
	 * Pico Engine hover text for the large Discord image.
	 * Format: Engine Version: {picoEngineVersion} ({funkinVersion})
	 * Example: Engine Version: 2.26.8 Pre Release (0.8.6)
	 *
	 * Only uses picoEngineVersion + funkinVersion (no psychEngineVersion / funkinBaseVersion).
	 */
	public static function getEngineVersionText():String
	{
		var picoVer:String = 'unknown';
		var funkinVer:String = 'unknown';
		try
		{
			picoVer = funkin.states.menus.MainMenuState.picoEngineVersion;
		}
		catch (e:Dynamic) {}
		try
		{
			funkinVer = funkin.states.menus.MainMenuState.funkinVersion;
		}
		catch (e:Dynamic) {}
		if (picoVer == null || picoVer.length < 1) picoVer = 'unknown';
		if (funkinVer == null || funkinVer.length < 1) funkinVer = 'unknown';
		return 'Engine Version: ' + picoVer + ' (' + funkinVer + ')';
	}

	/** Lowercase + strip path so Discord asset keys match. Empty -> null. */
	public static function normalizeDiscordImageKey(?key:String):String
	{
		if (key == null) return null;
		var k:String = StringTools.trim(Std.string(key));
		if (k.length < 1) return null;
		k = StringTools.replace(k, '\\', '/');
		if (k.indexOf('/') >= 0)
			k = k.substr(k.lastIndexOf('/') + 1);
		var lower:String = k.toLowerCase();
		if (StringTools.endsWith(lower, '.png') || StringTools.endsWith(lower, '.jpg'))
			k = k.substr(0, k.length - 4);
		k = k.toLowerCase();
		var out:StringBuf = new StringBuf();
		for (i in 0...k.length)
		{
			var c:String = k.charAt(i);
			var code:Int = k.charCodeAt(i);
			var ok:Bool = (code >= 97 && code <= 122) || (code >= 48 && code <= 57) || c == '_' || c == '-';
			if (ok) out.add(c);
			else if (c == ' ') out.add('_');
		}
		var result:String = out.toString();
		if (result.length < 1) return null;
		return result;
	}

	/**
	 * P-Slice / Psych presence update.
	 * largeImageText = "Engine Version: {picoEngineVersion} ({funkinVersion})".
	 */
	public static function changePresence(details:String = 'In the Menus', ?state:String, ?smallImageKey:String, ?hasStartTimestamp:Bool, ?endTimestamp:Float, largeImageKey:String = 'icon', ?smallImageText:String)
	{
		if (details == null) details = 'In the Menus';
		if (largeImageKey == null || largeImageKey.length < 1) largeImageKey = 'icon';

		var smallKey:String = normalizeDiscordImageKey(smallImageKey);
		var smallText:String = smallImageText;
		if (smallText == null || smallText.length < 1)
			smallText = (smallKey != null) ? smallKey : null;

		var startTimestamp:Float = 0;
		if (hasStartTimestamp == true) startTimestamp = Date.now().getTime();

		var endTs:Float = 0;
		if (endTimestamp != null && endTimestamp > 0)
			endTs = startTimestamp + endTimestamp;

		presence.state = state;
		presence.details = details;
		presence.smallImageKey = smallKey;
		presence.smallImageText = smallText;
		presence.largeImageKey = largeImageKey;
		// Pico Engine: Engine Version: {picoEngineVersion} ({funkinVersion})
		presence.largeImageText = getEngineVersionText();

		presence.startTimestamp = Std.int(startTimestamp / 1000);
		presence.endTimestamp = Std.int(endTs / 1000);
		updatePresence();
	}

	public static function changePresenceGameplay(details:String, songDisplay:String, difficulty:String, score:Int, misses:Int, accuracy:Float, rank:String, ?smallImageKey:String, ?hasStartTimestamp:Bool, ?endTimestamp:Float, largeImageKey:String = 'icon', ?smallImageText:String):Void
	{
		var stateLine:String = formatSongState(songDisplay, difficulty, score, misses, accuracy, rank);
		var tip:String = (smallImageText != null && smallImageText.length > 0) ? smallImageText : smallImageKey;
		changePresence(details, stateLine, smallImageKey, hasStartTimestamp, endTimestamp, largeImageKey, tip);
	}

	public static function updatePresence()
	{
		if (!isInitialized) return;
		try
		{
			Discord.UpdatePresence(cpp.RawConstPointer.addressOf(presence.__presence));
		}
		catch (e:Dynamic)
		{
			trace('Discord: UpdatePresence failed → ' + e);
		}
	}

	inline public static function resetClientID()
	{
		clientID = _defaultID;
	}

	private static function set_clientID(newID:String)
	{
		if (newID == null || newID.length < 1)
			newID = _defaultID;

		var change:Bool = (clientID != newID);
		clientID = newID;

		if (change && isInitialized)
		{
			shutdown();
			initialize();
			updatePresence();
		}
		return newID;
	}

	#if MODS_ALLOWED
	public static function loadModRPC()
	{
		try
		{
			var pack:Dynamic = Mods.getPack();
			if (pack != null)
			{
				var rpc:Dynamic = Reflect.field(pack, 'discordRPC');
				if (rpc != null)
				{
					var id:String = Std.string(rpc);
					if (id.length > 0 && id != clientID)
						clientID = id;
				}
			}
		}
		catch (e:Dynamic)
		{
			trace('Discord: loadModRPC failed → ' + e);
		}
	}
	#end

	#if LUA_ALLOWED
	public static function addLuaCallbacks(lua:State)
	{
		if (lua == null) return;
		Lua_helper.add_callback(lua, "changeDiscordPresence", changePresence);
		Lua_helper.add_callback(lua, "changeDiscordClientID", function(?newID:String) {
			if (newID == null || newID.length < 1) newID = _defaultID;
			clientID = newID;
		});
		Lua_helper.add_callback(lua, "formatDiscordGameplayStats", function(?score:Int, ?misses:Int, ?accuracy:Float, ?rank:String) {
			return formatGameplayStats(score, misses, accuracy, rank);
		});
		Lua_helper.add_callback(lua, "getDiscordEngineVersionText", getEngineVersionText);
	}
	#end
}

@:allow(funkin.utils.api.DiscordClient)
private final class DiscordPresence
{
	public var state(get, set):String;
	public var details(get, set):String;
	public var smallImageKey(get, set):String;
	public var smallImageText(get, set):String;
	public var largeImageKey(get, set):String;
	public var largeImageText(get, set):String;
	public var startTimestamp(get, set):Int;
	public var endTimestamp(get, set):Int;

	@:noCompletion private var __presence:DiscordRichPresence;

	public function new()
	{
		__presence = DiscordRichPresence.create();
	}

	public function toString():String
	{
		return FlxStringUtil.getDebugString([
			LabelValuePair.weak("state", state),
			LabelValuePair.weak("details", details),
			LabelValuePair.weak("smallImageKey", smallImageKey),
			LabelValuePair.weak("smallImageText", smallImageText),
			LabelValuePair.weak("largeImageKey", largeImageKey),
			LabelValuePair.weak("largeImageText", largeImageText),
			LabelValuePair.weak("startTimestamp", startTimestamp),
			LabelValuePair.weak("endTimestamp", endTimestamp)
		]);
	}

	@:noCompletion inline function get_state():String
	{
		return __presence.state;
	}

	@:noCompletion inline function set_state(value:String):String
	{
		return __presence.state = value;
	}

	@:noCompletion inline function get_details():String
	{
		return __presence.details;
	}

	@:noCompletion inline function set_details(value:String):String
	{
		return __presence.details = value;
	}

	@:noCompletion inline function get_smallImageKey():String
	{
		return __presence.smallImageKey;
	}

	@:noCompletion inline function set_smallImageKey(value:String):String
	{
		return __presence.smallImageKey = value;
	}

	@:noCompletion inline function get_smallImageText():String
	{
		return __presence.smallImageText;
	}

	@:noCompletion inline function set_smallImageText(value:String):String
	{
		return __presence.smallImageText = value;
	}

	@:noCompletion inline function get_largeImageKey():String
	{
		return __presence.largeImageKey;
	}

	@:noCompletion inline function set_largeImageKey(value:String):String
	{
		return __presence.largeImageKey = value;
	}

	@:noCompletion inline function get_largeImageText():String
	{
		return __presence.largeImageText;
	}

	@:noCompletion inline function set_largeImageText(value:String):String
	{
		return __presence.largeImageText = value;
	}

	@:noCompletion inline function get_startTimestamp():Int
	{
		return __presence.startTimestamp;
	}

	@:noCompletion inline function set_startTimestamp(value:Int):Int
	{
		return __presence.startTimestamp = value;
	}

	@:noCompletion inline function get_endTimestamp():Int
	{
		return __presence.endTimestamp;
	}

	@:noCompletion inline function set_endTimestamp(value:Int):Int
	{
		return __presence.endTimestamp = value;
	}
}
#end