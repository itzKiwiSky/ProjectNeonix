package core;

import flixel.FlxSubState;
import flixel.FlxG;

class MusicSyncedSubstate extends FlxSubState
{
    public static var instance:MusicSyncedState;
    
    var curStep:Int = 0;
    var curBeat:Int = 0;
    
    override function create()
    {
        super.create();
    }
    
    override function update(elapsed:Float)
    {
        var oldStep = curStep;
        updateCurStep();
        updateBeat();
        
        Conductor.crochet = ((60 / Conductor.bpm) * 1000);
        Conductor.stepCrochet = Conductor.crochet / 4;
        
        if (oldStep != curStep && curStep > 0)
            onStepHit();
            
        super.update(elapsed);
    }
    
    inline function updateBeat():Void
        curBeat = Math.floor(curStep / 4);
        
    inline function updateCurStep():Void
        curStep = Math.floor(Conductor.songPosition / Conductor.stepCrochet);
        
    public function onStepHit():Void
        if (curStep % 4 == 0)
            onBeatHit();
            
    public function onBeatHit():Void {}
    
    override function openSubState(SubState:FlxSubState)
    {
        super.openSubState(SubState);
    }
    
    override function closeSubState()
    {
        super.closeSubState();
    }
}
