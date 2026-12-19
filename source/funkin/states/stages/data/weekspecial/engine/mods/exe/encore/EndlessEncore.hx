package funkin.states.stages.data.weekspecial.engine.mods.exe.encore;

class EndlessEncore extends BaseStage
{
    var bg:BGSprite;
    var bg2:BGSprite;
	override function create()
	{
		bg = new BGSprite('exe/majin/stagefront', -1100, -500);
		add(bg);

		bg2 = new BGSprite('exe/majin/stageback', -1100, -500);
		add(bg2);
	}
}