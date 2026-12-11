package states;

import flixel.util.FlxGradient;
import core.save.UserPreferences;
import openfl.Assets;
import core.Global;
import flixel.FlxSprite;
import flixel.util.FlxColor;
import flixel.FlxG;
import flixel.FlxState;

class CustomizationState extends FlxState
{
    static inline final SPRITE_SIZE:Int = 32;
    static inline final SPRITE_PREVIEW_SIZE:Int = 96;
    static inline final SPRITE_BASE_PATH:String = "assets/images/skins";
    
    var canSelect:Bool = false;
    
    var playerPreview:FlxSprite;
    var gradientDeco:FlxSprite;
    
    // HACK: while idk how to load dynamiclly on html5
    var skinCount:Int = 28;
    
    override function create()
    {
        FlxG.camera.fade(FlxColor.BLACK, 1, true, () -> canSelect = true);
        Global.playDefaultMenuSong();
        
        playerPreview = new FlxSprite();
        playerPreview.loadGraphic('$SPRITE_BASE_PATH/char_${UserPreferences.icon}.png');
        playerPreview.setGraphicSize(SPRITE_PREVIEW_SIZE, SPRITE_PREVIEW_SIZE);
        playerPreview.updateHitbox();
        playerPreview.screenCenter(X);
        playerPreview.y = 96;
        add(playerPreview);
        
        gradientDeco = FlxGradient.createGradientFlxSprite(512, 2, [
            FlxColor.TRANSPARENT,
            FlxColor.WHITE,
            FlxColor.WHITE,
            FlxColor.WHITE,
            FlxColor.TRANSPARENT
        ], 1, 0);
        gradientDeco.updateHitbox();
        gradientDeco.screenCenter(X);
        gradientDeco.y = playerPreview.y + playerPreview.height + 16;
        add(gradientDeco);
        
        super.create();
    }
    
    override function update(elapsed:Float)
    {
        super.update(elapsed);
    }
}
