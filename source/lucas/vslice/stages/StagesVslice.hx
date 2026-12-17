package lucas.vslice.stages;

import funkin.states.stages.data.week1.*;
import funkin.states.stages.data.week2.*;
import funkin.states.stages.data.week3.*;
import funkin.states.stages.data.week4.*;
import funkin.states.stages.data.week5.*;
import funkin.states.stages.data.week6.*;
import funkin.states.stages.data.week7.*;
import funkin.states.stages.data.weekend1.*;
import funkin.states.stages.data.week1.variation.erect.*;
import funkin.states.stages.data.week1.variation.remix.*;
import funkin.states.stages.data.week2.variation.erect.*;
import funkin.states.stages.data.week3.variation.erect.*;
import funkin.states.stages.data.week3.variation.remix.*;
import funkin.states.stages.data.week4.variation.erect.*;
import funkin.states.stages.data.week5.variation.erect.*;
import funkin.states.stages.data.week6.variation.erect.*;
import funkin.states.stages.data.week7.variation.erect.*;
import funkin.states.stages.data.week7.variation.remix.*;
import funkin.states.stages.data.weekend1.variation.erect.*;
import funkin.states.stages.data.weekspecial.engine.mods.*;
import funkin.states.stages.data.weekspecial.vslice.*;

import funkin.states.stages.components.BaseStage;
import funkin.modding.scripting.LuaProgramming;
import haxe.ds.List;

class StagesVslice extends BaseStage
{
    public static var currentStage:BaseStage = null;

    #if LUA_ALLOWED
    public static function implement(funk:LuaProgramming)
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
                case 'mainStage': new StageWeek1();                         //Week 1
                case 'mainStageErect': new StageWeek1Erect();               //week1 - Erect
                case 'spookyMansion': new StageWeek2();                     //Week 2
                case 'phillyTrain': new StageWeek3();                       //Week 3
                case 'phillyTrainRemix': new StageWeek3Remix();             //Week 3 - Remix
                case 'limoRide': new StageWeek4();					        //Week 4
                case 'mallXmas': new StageWeek5();					        //Week 5
                case 'mallXmasEvil': new StageWeek5Evil();					//Week 5 - Evil
                case 'school': new StageWeek6();						    //Week 6
                case 'schoolEvil': new StageWeek6Evil();				    //Week 6 - Evil
                case 'tankmanBattlefield': new StageWeek7();                //Week 7
                case 'phillyStreets': new StageWeekEnd1();                  //Weekend 1
                case 'phillyStreetsErect': new StageWeekEnd1Erect();        //Weekend 1 - Erect
                case 'phillyBlazin': new StageWeekEnd1Blazin();             //weekend1 - Blazin
                case 'nonsenseRoom': new NonsenseRoom();                    //Extra Stage
                default: null;
        }
    }
}