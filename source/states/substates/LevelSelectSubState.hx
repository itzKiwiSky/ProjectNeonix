package states.substates;

import flixel.util.FlxSpriteUtil;
import flixel.math.FlxPoint;
import core.MusicSyncedSubstate;
import flixel.util.FlxGradient;
import flixel.util.FlxColor;
import flixel.FlxG;
import flixel.FlxSprite;

class LevelSelectState extends MusicSyncedSubstate
{
    var beatCount:Int = 0;
    
    var transitionLeft:TransitionSprite;
    var transitionRight:TransitionSprite;
    
    override function create()
    {
        super.create();
        
        transitionLeft = new TransitionSprite();
        transitionRight = new TransitionSprite();
        
        // quick reset //
        transitionLeft.screenCenter();
        transitionRight.screenCenter();
        
        transitionLeft.x = -FlxG.width / 2;
        transitionRight.x = FlxG.width;
        
        add(transitionLeft);
        add(transitionRight);
    }
    
    function openTransition() {}
    
    override function update(elapsed:Float)
    {
        super.update(elapsed);
    }
    
    override function onBeatHit()
    {
        beatCount++;
    }
}

class TransitionSprite extends FlxSprite
{
    public function new()
    {
        super();
        
        makeGraphic(FlxG.width, FlxG.height, FlxColor.TRANSPARENT);
        updateHitbox();
        
        final vertices:Array<FlxPoint> = [
            FlxPoint.get(0, 0),
            FlxPoint.get(FlxG.width, 0),
            FlxPoint.get(FlxG.width - 360, FlxG.height),
            FlxPoint.get(0, FlxG.height),
        ];
        
        FlxSpriteUtil.drawPolygon(this, vertices, 0xFF090312);
        
        for (v in vertices)
            v.destroy();
    }
}
