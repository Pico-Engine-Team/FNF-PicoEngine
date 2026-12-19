package funkin.data.objects.game.note.data;

import funkin.Preferences;
import funkin.data.objects.game.note.NoteState as NoteData;
import funkin.data.objects.game.note.config.StrumNote;
import funkin.utils.Paths;

/**
 * Hold note cover (efeito do Friday Night Funkin' oficial / V-Slice):
 * brilho que aparece sobre a strum enquanto o jogador segura um sustain.
 *
 * Fluxo igual ao FNF: animacao "start" ao comecar a segurar, "hold" em loop
 * enquanto segura, "end" ao completar o sustain (so lado do jogador);
 * se soltar/missar, o cover some na hora, sem animacao de fim.
 *
 * A configuracao vem do JSON de notestyle que a Pico ja le
 * (assets.holdNoteCover: enabled, assetPath/scale/offsets/isPixel e
 * data.left/down/up/right com assetPath + start/hold/end).
 * Nenhum campo novo e exigido: JSON sem holdNoteCover = sem cover.
 * Tambem respeita a opcao existente Preferences.data.holdCoverAppear.
 */
class NoteHoldCover extends FlxSprite
{
	public var babyArrow:StrumNote;
	public var noteData:Int = 0;
	public var mustPress:Bool = true;

	var coverState:String = '';
	var coverOffsets:Array<Float> = [0, 0];
	var centerOnStrum:Bool = true;

	public function new()
	{
		super(0, 0);
		visible = false;
	}

	/**
	 * Prepara o cover para a nota dada. Retorna false (sem mostrar nada)
	 * quando a opcao esta desligada, o notestyle nao tem cover habilitado
	 * ou a imagem nao existe.
	 */
	public function setupForNote(note:Note, strum:StrumNote):Bool
	{
		if(note == null || strum == null) return false;
		if(Preferences.data == null || !Preferences.data.holdCoverAppear) return false;

		noteData = Std.int(Math.abs(note.noteData)) % 4;
		mustPress = note.mustPress;
		babyArrow = strum;

		var style:String = NoteData.notestyles.songStyle(mustPress);
		if(!NoteData.notestyles.holdNoteCoverEnabled(style)) return false;

		var asset:String = NoteData.notestyles.holdNoteCover(style, noteData);
		if(asset == null || asset.length < 1) return false;

		var isPixel:Bool = NoteData.notestyles.holdNoteCoverIsPixel(style);
		coverOffsets = NoteData.notestyles.holdNoteCoverOffset(style);
		centerOnStrum = NoteData.notestyles.holdNoteCoverCenterOnStrum(style);

		// Reciclado: limpa animacoes do uso anterior antes de trocar o atlas
		animation.destroyAnimations();
		frames = null;

		if(isPixel)
		{
			var graphic = Paths.image(asset);
			if(graphic == null) return false;
			var columns:Int = NoteData.notestyles.holdNoteCoverColumns(style);
			var rows:Int = NoteData.notestyles.holdNoteCoverRows(style);
			if(columns < 1) columns = 1;
			if(rows < 1) rows = 1;
			loadGraphic(graphic, true, Math.floor(graphic.width / columns), Math.floor(graphic.height / rows));
		}
		else
		{
			try frames = Paths.getSparrowAtlas(asset) catch(e:Dynamic) frames = null;
			if(frames == null) return false;
		}

		var config = NoteData.notestyles.config(style);
		var hasStart:Bool = Note.addHoldNoteCoverAnimation(animation, 'start', config, noteData, 'start');
		var hasHold:Bool = Note.addHoldNoteCoverAnimation(animation, 'hold', config, noteData, 'hold');
		var hasEnd:Bool = Note.addHoldNoteCoverAnimation(animation, 'end', config, noteData, 'end');
		if(!hasHold && !hasStart) return false;

		var coverScale:Float = NoteData.notestyles.holdNoteCoverScale(style);
		if(coverScale <= 0) coverScale = 1;
		scale.set(coverScale, coverScale);
		updateHitbox();
		antialiasing = !isPixel && Preferences.data.antialiasing;
		alpha = 1;
		coverState = '';
		return true;
	}

	public function playStart():Void
	{
		revive();
		visible = true;
		alpha = 1;
		coverState = 'start';
		followStrum();
		if(animation.exists('start'))
			animation.play('start', true);
		else
			playHold();
	}

	public function playHold():Void
	{
		coverState = 'hold';
		if(animation.exists('hold'))
			animation.play('hold');
	}

	/** Fim do sustain completado (jogador): toca "end" e some ao terminar. */
	public function playEnd():Void
	{
		if(coverState == 'end' || !alive) return;
		coverState = 'end';
		if(animation.exists('end'))
			animation.play('end', true);
		else
			stopCover();
	}

	/** Soltou/missou: some na hora, igual ao FNF. */
	public function stopCover():Void
	{
		coverState = '';
		visible = false;
		kill();
	}

	function followStrum():Void
	{
		if(babyArrow == null) return;
		var offX:Float = coverOffsets != null && coverOffsets.length > 0 ? coverOffsets[0] : 0;
		var offY:Float = coverOffsets != null && coverOffsets.length > 1 ? coverOffsets[1] : 0;
		if(centerOnStrum)
		{
			x = babyArrow.x + (babyArrow.width - width) / 2 + offX;
			y = babyArrow.y + (babyArrow.height - height) / 2 + offY;
		}
		else
		{
			x = babyArrow.x + offX;
			y = babyArrow.y + offY;
		}
	}

	override public function update(elapsed:Float):Void
	{
		super.update(elapsed);
		if(!alive || !visible) return;

		// Acompanha a strum (middle scroll, modchart, etc.)
		followStrum();

		if(animation.finished)
		{
			if(coverState == 'start')
				playHold();
			else if(coverState == 'end')
				stopCover();
		}
	}
}
