package funkin.states.stages.components.objects.levels.week1;

class DadBattleFog extends FlxSpriteGroup
{
	public function new()
	{
		super();
		alpha = 0;
		blend = ADD;

		var offsetX = 200;
		var smoke:BGSprite = new BGSprite('', -1550 + offsetX, 660 + FlxG.random.float(-20, 20), 1.2, 1.05);
		smoke.loadGraphic(Paths.image('smoke', 'week1'));
		smoke.setGraphicSize(Std.int(smoke.width * FlxG.random.float(1.1, 1.22)));
		smoke.updateHitbox();
		smoke.velocity.x = FlxG.random.float(15, 22);
		smoke.active = true;
		smoke.antialiasing = Preferences.data.antialiasing;
		add(smoke);

		var smoke:BGSprite = new BGSprite('', 1550 + offsetX, 660 + FlxG.random.float(-20, 20), 1.2, 1.05);
		smoke.loadGraphic(Paths.image('smoke', 'week1'));
		smoke.setGraphicSize(Std.int(smoke.width * FlxG.random.float(1.1, 1.22)));
		smoke.updateHitbox();
		smoke.velocity.x = FlxG.random.float(-15, -22);
		smoke.active = true;
		smoke.flipX = true;
		smoke.antialiasing = Preferences.data.antialiasing;
		add(smoke);
	}
}