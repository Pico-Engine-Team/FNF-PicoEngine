package lucas.mobile.input;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.util.FlxTimer;

/**
 * Mobile options gear button (FNF base-game style).
 * Atlas: images/mainmenu/optionsButton.png + .xml (prefix "options")
 * Fallback: images/menus/main_menu/menu_options frames, or solid square.
 */
class PicoOptionsButton extends FlxSprite
{
	public var enabled:Bool = true;
	public var confirming:Bool = false;
	public var onConfirm:Void->Void;

	var held:Bool = false;
	var hasAtlas:Bool = false;

	public function new(x:Float = 0, y:Float = 0, ?onConfirm:Void->Void)
	{
		super(x, y);
		this.onConfirm = onConfirm;

		var frames = null;
		for (key in ['mainmenu/optionsButton', 'menus/mainmenu/optionsButton', 'optionsButton', 'menus/main_menu/optionsButton'])
		{
			try
			{
				frames = Paths.getSparrowAtlas(key);
				if (frames != null) break;
			}
			catch (e:Dynamic) {}
		}

		if (frames != null)
		{
			this.frames = frames;
			hasAtlas = true;
			try
			{
				animation.addByIndices('idle', 'options', [0], '', 24, false);
				animation.addByIndices('hold', 'options', [3], '', 24, false);
				animation.addByIndices('confirm', 'options', [4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16], '', 24, false);
			}
			catch (e:Dynamic)
			{
				try
				{
					animation.addByPrefix('idle', 'options', 24, false);
					animation.addByPrefix('hold', 'options', 24, false);
					animation.addByPrefix('confirm', 'options', 24, false);
				}
				catch (e2:Dynamic) {}
			}
			animation.play('idle');
			scale.set(0.7, 0.7);
			updateHitbox();
		}
		else
		{
			makeGraphic(96, 96, 0xFF444444);
		}

		scrollFactor.set();
		antialiasing = true;
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);
		if (!enabled || confirming) return;

		var over = isTouched();
		if (over && justPressed())
		{
			held = true;
			if (hasAtlas && animation.getByName('hold') != null)
				animation.play('hold');
		}
		else if (held && justReleased() && over)
		{
			held = false;
			playConfirm();
		}
		else if (held && !over)
		{
			held = false;
			if (hasAtlas && animation.getByName('idle') != null)
				animation.play('idle');
		}
	}

	function playConfirm():Void
	{
		if (confirming) return;
		confirming = true;
		try { FlxG.sound.play(Paths.sound('confirmMenu')); } catch (e:Dynamic) {}
		if (hasAtlas && animation.getByName('confirm') != null)
		{
			animation.play('confirm');
			new FlxTimer().start(0.4, function(_)
			{
				confirming = false;
				if (onConfirm != null) onConfirm();
			});
		}
		else
		{
			new FlxTimer().start(0.12, function(_)
			{
				confirming = false;
				if (onConfirm != null) onConfirm();
			});
		}
	}

	function isTouched():Bool
	{
		#if mobile
		for (t in FlxG.touches.list)
			if (t.overlaps(this)) return true;
		#end
		return FlxG.mouse.overlaps(this);
	}

	function justPressed():Bool
	{
		#if mobile
		for (t in FlxG.touches.list)
			if (t.justPressed && t.overlaps(this)) return true;
		#end
		return FlxG.mouse.justPressed && FlxG.mouse.overlaps(this);
	}

	function justReleased():Bool
	{
		#if mobile
		for (t in FlxG.touches.list)
			if (t.justReleased && t.overlaps(this)) return true;
		#end
		return FlxG.mouse.justReleased && FlxG.mouse.overlaps(this);
	}

	public function resetState():Void
	{
		confirming = false;
		held = false;
		if (hasAtlas && animation.getByName('idle') != null)
			animation.play('idle');
	}
}
