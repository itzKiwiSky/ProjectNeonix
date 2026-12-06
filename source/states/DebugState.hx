package states;

import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.math.FlxPoint;
import flixel.util.FlxSpriteUtil;
import flixel.util.FlxColor;
import flixel.util.FlxGradient;
import flixel.FlxSprite;
import ui.composite.GameUIColorPicker;
import flixel.FlxG;
import objects.core.Terminal;
import flixel.FlxState;

class DebugState extends FlxState
{
    var transitionLeft:TransitionSprite;
    var transitionRight:TransitionSprite;
    var capeHolder:FlxSprite;
    
    static inline var OVERLAP:Float = 256;
    
    override function create()
    {
        super.create();
        
        transitionLeft = new TransitionSprite();
        transitionRight = new TransitionSprite();
        transitionRight.flipX = true;
        transitionRight.flipY = true;
        
        var minWidth = Std.int(FlxG.width / 2 + OVERLAP);
        for (spr in [transitionLeft, transitionRight])
        {
            if (spr.width < minWidth || spr.height < FlxG.height)
            {
                spr.setGraphicSize(Std.int(Math.max(spr.width, minWidth)), Std.int(Math.max(spr.height, FlxG.height)));
                spr.updateHitbox();
            }
            spr.screenCenter(Y);
            add(spr);
        }
        transitionLeft.x = -transitionLeft.width;
        transitionRight.x = FlxG.width;
        
        capeHolder = new FlxSprite();
        
        add(capeHolder);
        openTransition();
    }
    
    function openTransition()
    {
        FlxTween.tween(transitionLeft, {x: FlxG.width / 2 - transitionLeft.width + OVERLAP}, 1.4, {
            ease: FlxEase.sineOut,
        });
        FlxTween.tween(transitionRight, {x: FlxG.width / 2 - OVERLAP}, 1.4, {
            ease: FlxEase.sineOut,
        });
    }
    
    override function update(elapsed:Float)
    {
        super.update(elapsed);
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
