package funkin.play.data;

class Rank
{
	public static var ratingStuff:Array<Dynamic> = [
		['P+', 1.0],
		['P',  0.90],
		['E',  0.80],
		['G',  0.70],
		['L',  0.0]
	];

	/** Letter rank from accuracy (0.0 - 1.0). Empty/invalid → N/A */
	public static function getRank(accuracy:Float, ?misses:Int = -1, ?fullCombo:Bool = false):String
	{
		if (accuracy < 0 || Math.isNaN(accuracy))
			return 'N/A';

		if (accuracy <= 0)
			return 'N/A';

		var clamped:Float = Math.max(0, Math.min(1, accuracy));
		var rank:String = 'L';

		for (i in 0...ratingStuff.length)
		{
			var entry:Dynamic = ratingStuff[i];
			if(entry == null) continue;
			var name:String = Std.string(entry[0]);
			var minAcc:Float = Std.parseFloat(Std.string(entry[1]));
			if (Math.isNaN(minAcc)) minAcc = 0;
			if (clamped >= minAcc)
			{
				rank = name;
				break;
			}
		}
		return rank;
	}

	public static function getRatingName(accuracy:Float):String
	{
		return getRank(accuracy);
	}

	public static function formatAccuracy(accuracy:Float, decimals:Int = 2):String
	{
		if (accuracy < 0 || Math.isNaN(accuracy))
			return '0';

		var percent:Float = Math.max(0, Math.min(1, accuracy)) * 100;
		var factor:Float = Math.pow(10, decimals);
		var value:Float = Math.floor(percent * factor) / factor;
		return Std.string(value);
	}

	/**
	 * HUD Accuracy block: Accuracy (98.5% P+)
	 */
	public static function formatAccuracyWithRank(accuracy:Float, ?misses:Int = -1):String
	{
		var accStr:String = formatAccuracy(accuracy);
		var rank:String = getRank(accuracy, misses);
		return 'Accuracy (' + accStr + '% ' + rank + ')';
	}

	/**
	 * Freeplay score line (Psych-style + Rank):
	 *   Score: 0 (0.00, ?)
	 * Difficulty stays on diffText below scoreBG.
	 */
	public static function formatFreeplayBox(score:Int, accuracy:Float, misses:Int, ?difficulty:String = null, ?showOpponentMod:Bool = true):String
	{
		return formatFreeplayScoreLine(score, accuracy, misses);
	}

	/**
	 * Single-line freeplay highscore (Psych PERSONAL BEST layout + Rank).
	 * Not played: Score: 0 (?%, N/A)
	 * Played:     Score: 2,000 (100%, P+)
	 */
	public static function formatFreeplayScoreLine(score:Int, accuracy:Float, ?misses:Int = -1):String
	{
		var noPlay:Bool = (score <= 0 && (accuracy <= 0 || Math.isNaN(accuracy)));
		if (noPlay)
			return 'Score: 0 (?%, N/A)';

		var rank:String = getRank(accuracy, misses);
		if (rank == null || rank.length < 1 || rank == '?' || rank == 'N/A')
			rank = getRank(accuracy, misses);

		// Accuracy as whole percent when close to int, else 1 decimal (e.g. 98.5%)
		var pct:Float = Math.max(0, Math.min(1, accuracy)) * 100;
		var accStr:String;
		if (Math.abs(pct - Math.round(pct)) < 0.05)
			accStr = Std.string(Math.round(pct));
		else
		{
			var value:Float = Math.floor(pct * 10 + 0.00001) / 10;
			accStr = Std.string(value);
			if (accStr.indexOf('.') < 0) accStr += '.0';
		}
		return 'Score: ' + formatScoreComma(score) + ' (' + accStr + '%, ' + rank + ')';
	}

	public static function formatScoreComma(score:Int):String
	{
		var n:Int = score;
		var neg:Bool = n < 0;
		if(neg) n = -n;
		var s:String = Std.string(n);
		var out:String = '';
		var i:Int = s.length;
		while(i > 3)
		{
			out = ',' + s.substr(i - 3, 3) + out;
			i -= 3;
		}
		out = s.substr(0, i) + out;
		return neg ? ('-' + out) : out;
	}


	public static function formatShort(accuracy:Float, ?misses:Int = -1):String
	{
		return formatAccuracy(accuracy) + '% ' + getRank(accuracy, misses);
	}

	public static function getRankColor(rank:String):Int
	{
		var clean:String = rank;
		if (clean.indexOf(' ') > -1)
			clean = clean.split(' ')[0];
		// strip accidental (FC) if old data remains
		if (clean.indexOf('(') > -1)
			clean = clean.split('(')[0].trim();

		return switch (clean)
		{
			case 'P+': 0xFFFF66FF; // Perfect +
			case 'P':  0xFFFF99FF; // Perfect
			case 'E':  0xFFFFFF00; // Excellent
			case 'G':  0xFF00FF88; // Great
			case 'L':  0xFFFF3333; // Low / Loss
			case 'N/A', '?': 0xFFAAAAAA;
			default:   0xFFFFFFFF;
		};
	}

	// PlayState.RecalculateRating → ratingName Rank letter only (no FC).
	public static function applyToPlayState(accuracy:Float, songMisses:Int = 0):String
	{
		return getRank(accuracy, songMisses, false);
	}
}