package funkin.utils.engines.pico.stages;

#if PICO_ALLOWED
import funkin.states.stages.data.weekspecial.engine.standard.*;
import funkin.states.stages.data.weekspecial.engine.mods.*;
import funkin.states.stages.data.weekspecial.engine.retake.*;
import funkin.states.stages.data.weekspecial.engine.mods.exe.*;
import funkin.states.stages.data.weekspecial.engine.mods.exe.encore.*;
import funkin.states.stages.data.weekspecial.engine.mods.funkadelix.*;

import funkin.states.stages.components.BaseStage;
import funkin.modding.scripting.FunkinLuaProgramming;
import haxe.ds.List;

class StagesPicoEnigne extends BaseStage
{
    public static var currentStage:BaseStage = null;

    #if LUA_ALLOWED
    public static function implement(funk:FunkinLuaProgramming)
    {
        var lua:State = funk.lua;
        funk.set('versionPS', MainMenuState.picoEngineVersion.trim());
    }
   #end

        public static function addstage(name:String)
        {
            currentStage = null;
            currentStage = switch (name)
            {
                case "endlessEncore": new EndlessEncore();         //Vs Majin (Pico Mix)
                case 'castleBowser': new BowserCastle();           //Vs Bowser (Pico Mix)
                case 'matt-arena': new Arenanew();                 //Vs Matt (Pico Mix)
                case 'stageSky': new SkyRetake();                  //Reteke Sky (Pico Mix)
                case 'tankReteke': new TankReteke();			   //Week 7 Retake
                case 'ron-night': new RonStage();			       //Vs Ron (Pico Mix)
                case 'whittyAlley': new WhittyAlley();             //Vs Whitty (Pico Mix)
                case 'execlassic': new ExeClassic();               //Vs Mario Mdness (Pico Mix)
                default: null;
        }
    }
}
#end