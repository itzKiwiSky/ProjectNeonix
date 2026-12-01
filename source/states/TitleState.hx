package states;

import flixel.util.FlxGradient;
import flixel.util.FlxColor;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.math.FlxMath;
import core.MusicSyncedState;
import flixel.FlxObject;
import core.Conductor;
import flixel.FlxG;
import flixel.FlxSprite;

class TitleState extends MusicSyncedState
{
    var logo:FlxSprite;
    var sun:FlxSprite;
    var grid:FlxSprite;
    var pressText:FlxSprite;
    
    var logoScale:Float = 1;
    var beats:Int = 0;
    
    var camObj:FlxObject;
    
    var alreadyHitEnter:Bool = false;
    
    var timer:Float = 0;
    var startY:Float = 200;
    var amplitude:Float = 10; // How high/low it moves in pixels
    var frequency:Float = 3; // How fast it oscillates
    
    override function create()
    {
        FlxG.camera.bgColor = 0xFF090312;
        
        sun = new FlxSprite();
        sun.loadGraphic("assets/images/menu/sun.png");
        sun.updateHitbox();
        sun.screenCenter(X);
        sun.y = 96;
        sun.scrollFactor.set(0.45, 0.45);
        add(sun);
        
        logo = new FlxSprite();
        logo.loadGraphic("assets/images/menu/logo.png");
        logo.updateHitbox();
        logo.screenCenter(X);
        logo.y = 96;
        logo.scrollFactor.set(0.95, 0.95);
        add(logo);
        
        grid = new FlxSprite();
        grid.loadGraphic("assets/images/menu/grid.png");
        grid.updateHitbox();
        grid.screenCenter(X);
        grid.y = FlxG.height - grid.height;
        grid.scrollFactor.set(0.5, 0.5);
        add(grid);
        
        pressText = new FlxSprite();
        pressText.loadGraphic("assets/images/menu/title_text.png");
        pressText.updateHitbox();
        pressText.screenCenter(X);
        pressText.y = 400;
        pressText.scrollFactor.set(0.90, 0.90);
        add(pressText);
        
        final gradientSprite:FlxSprite = FlxGradient.createGradientFlxSprite(1, 96, [FlxColor.BLACK, FlxColor.TRANSPARENT]);
        gradientSprite.scale.set(FlxG.width, 1);
        gradientSprite.updateHitbox();
        gradientSprite.y = FlxG.height - gradientSprite.height;
        gradientSprite.flipY = true;
        add(gradientSprite);
        
        final blackObject:FlxSprite = new FlxSprite();
        blackObject.makeGraphic(1, 1, FlxColor.BLACK);
        blackObject.setGraphicSize(FlxG.width, FlxG.height * 2);
        blackObject.updateHitbox();
        blackObject.y = FlxG.height;
        add(blackObject);
        
        if (FlxG.sound.music == null)
        {
            FlxG.sound.music = FlxG.sound.create("assets/embed/music/future_base.ogg");
            FlxG.sound.music.persist = true;
            FlxG.sound.music.looped = true;
            FlxG.sound.music.play();
        }
        
        camObj = new FlxObject();
        camObj.screenCenter();
        startY = camObj.y;
        add(camObj);
        
        FlxG.camera.follow(camObj, null, 0.4);
        
        Conductor.changeBPM(91);
        
        super.create();
    }
    
    override function update(elapsed:Float)
    {
        if (FlxG.sound.music != null)
            Conductor.songPosition = FlxG.sound.music.time;
            
        if (!alreadyHitEnter)
        {
            timer += elapsed;
            camObj.y = startY + Math.sin(timer * frequency) * amplitude;
        }
        
        super.update(elapsed);
        
        logo.scale.set(logoScale, logoScale);
        if (logoScale > 1)
            logoScale = FlxMath.lerp(logoScale, 1, 0.0745);
            
        if (FlxG.keys.justPressed.ENTER && !alreadyHitEnter)
        {
            alreadyHitEnter = true;
            FlxG.camera.flash(FlxColor.WHITE, 1, () ->
            {
                FlxTween.tween(camObj, {y: FlxG.height * 2}, 2, {
                    ease: FlxEase.backIn,
                    onComplete: (t:FlxTween) -> FlxG.switchState(() -> new MainMenuState())
                });
            });
        }
    }
    
    override function onBeatHit()
    {
        beats++;
        
        if (beats < 16 || beats > 30)
        {
            if (beats % 2 == 0)
                logoScale = 1.07;
        }
        else
            logoScale = 1.05;
    }
}
