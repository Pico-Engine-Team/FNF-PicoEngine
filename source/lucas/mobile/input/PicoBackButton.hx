package lucas.mobile.input;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;

/**
 * Mobile back button (FNF base-game style).
 * Atlas: images/backButton.png + .xml (anim prefixes: back idle/hold/confirm)
 * Fallback: solid rounded rect label "BACK".
 */
class PicoBackButton extends FlxSprite
{
	public var enabled:Bool = true;
	public var confirming:Bool = false;
	public var restingOpacity:Float = 0.35;
	public var onConfirm:Void->Void;

	var held:Bool = false;
	var hasAtlas:Bool = false;

	public function new(x:Float = 0, y:Float = 0, ?color:FlxColor, ?onConfirm:Void->Void, restingOpacity:Float = 0.35)
	{
		super(x, y);
		this.onConfirm = onConfirm;
		this.restingOpacity = restingOpacity;
		if (color != null) this.color = color;

		var frames = null;
		try { frames = Paths.getSparrowAtlas('backButton'); } catch (e:Dynamic) {}
		if (frames == null)
			try { frames = Paths.getSparrowAtlas('menus/backButton'); } catch (e:Dynamic) {}
		if (frames == null)
			try { frames = Paths.getSparrowAtlas('menus/main_menu/backButton'); } catch (e:Dynamic) {}

		if (frames != null)
		{
			this.frames = frames;
			hasAtlas = true;
			try
			{
				animation.addByIndices('idle', 'back', [0], '', 24, false);
				animation.addByIndices('hold', 'back', [5], '', 24, false);
				animation.addByIndices('confirm', 'back', [6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22], '', 24, false);
			}
			catch (e:Dynamic)
			{
				try
				{
					animation.addByPrefix('idle', 'back', 24, false);
					animation.addByPrefix('hold', 'back', 24, false);
					animation.addByPrefix('confirm', 'back', 24, false);
				}
				catch (e2:Dynamic) {}
			}
			animation.play('idle');
			scale.set(0.7, 0.7);
			updateHitbox();
		}
		else
		{
			makeGraphic(120, 56, 0xFF333333);
			// visual fallback only
		}

		alpha = restingOpacity;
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
			alpha = 1;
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
			alpha = restingOpacity;
			if (hasAtlas && animation.getByName('idle') != null)
				animation.play('idle');
		}
	}

	function playConfirm():Void
	{
		if (confirming) return;
		confirming = true;
		alpha = 1;
		try { FlxG.sound.play(Paths.sound('menus/main_menu/cancel_menu_sound')); } catch (e:Dynamic) {}
		if (hasAtlas && animation.getByName('confirm') != null)
		{
			animation.play('confirm');
			new FlxTimer().start(0.35, function(_)
			{
				confirming = false;
				if (onConfirm != null) onConfirm();
			});
		}
		else
		{
			new FlxTimer().start(0.15, function(_)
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
		alpha = restingOpacity;
		if (hasAtlas && animation.getByName('idle') != null)
			animation.play('idle');
	}
}