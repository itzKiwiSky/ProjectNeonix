package states.substates;

import objects.menu.SongListMenu;
import core.level.Level;
import core.utils.Paths;
import openfl.media.Sound;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxSpriteUtil;
import flixel.math.FlxPoint;
import core.MusicSyncedSubstate;
import flixel.util.FlxGradient;
import flixel.util.FlxColor;
import flixel.FlxG;
import flixel.FlxSprite;

typedef BounceCape =
{
    var angle:Float;
    var scale:Float;
    var maxScale:Float;
}

class LevelSelectSubstate extends MusicSyncedSubstate
{
    var beatCount:Int = 0;
    
    var transitionLeft:TransitionSprite;
    var transitionRight:TransitionSprite;
    var leftBase:FlxSprite;
    var topBase:FlxSprite;
    var cape:FlxSprite;
    
    var currentlySelectedSong:Int = 0;
    
    var songList:Array<String> = ["turn_around", "life_is_game",];
    
    var songListMenu:SongListMenu;
    
    var capeBounce:BounceCape = {
        angle: 0,
        scale: 1,
        maxScale: 1.06,
    }
    
    static inline var OVERLAP:Float = 256;
    static inline var capeSize:Int = 190;
    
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
        
        leftBase = new FlxSprite();
        leftBase.loadGraphic("assets/images/menu/levelselect/left_base.png");
        leftBase.updateHitbox();
        leftBase.x = -FlxG.width / 2;
        add(leftBase);
        
        topBase = new FlxSprite();
        topBase.loadGraphic("assets/images/menu/levelselect/top_base.png");
        topBase.updateHitbox();
        topBase.y = -300;
        add(topBase);
        
        cape = new FlxSprite();
        cape.makeGraphic(capeSize, capeSize, FlxColor.WHITE);
        updateCape();
        cape.y = FlxG.height + 128;
        add(cape);
        
        var songTitles:Array<String> = [];
        for (songName in songList)
            songTitles.push(getSongTitle(songName));
            
        songListMenu = new SongListMenu(songTitles);
        add(songListMenu);
        
        // var ref:String = Paths.songRef(level.meta.songFilename);
        // var sound:Sound = Paths.loadSong(ref, levelDir);
        
        openTransition();
    }
    
    function getSongTitle(levelName:String):String
    {
        var levelData = Level.loadBuiltinPackage(levelName);
        if (levelData == null)
            throw 'Built-in level package "$levelName" has no metadata.';
            
        var title = levelData.meta.title;
        return title == null || title == "" ? levelName : title;
    }
    
    function updateCape()
    {
        cape.loadGraphic('assets/images/menu/capes/${songList[currentlySelectedSong]}.png');
        cape.setGraphicSize(capeSize, capeSize);
        
        // FlxSpriteUtil.drawRect(cape, 0, 0, capeSize, capeSize);
        
        cape.updateHitbox();
        cape.x = 64;
    }
    
    function openTransition()
    {
        FlxTween.tween(transitionLeft, {x: FlxG.width / 2 - transitionLeft.width + OVERLAP}, 0.5, {
            ease: FlxEase.sineOut,
        });
        FlxTween.tween(transitionRight, {x: FlxG.width / 2 - OVERLAP}, 0.5, {
            ease: FlxEase.sineOut,
        });
        
        FlxTween.tween(topBase, {y: 0}, 0.5, {
            ease: FlxEase.sineOut,
        });
        
        FlxTween.tween(leftBase, {x: 0}, 0.5, {
            ease: FlxEase.sineOut,
            onComplete: (_) ->
            {
                _parentState.persistentDraw = false;
                _parentState.persistentUpdate = false;
                FlxTween.tween(cape, {y: 190}, 0.75, {
                    ease: FlxEase.backOut,
                });
            }
        });
    }
    
    function closeTransition() {}
    
    override function update(elapsed:Float)
    {
        super.update(elapsed);
        
        if (FlxG.keys.anyJustPressed([DOWN, S]))
        {
            songListMenu.selectDown();
            currentlySelectedSong = songListMenu.selectedIndex;
        }
        if (FlxG.keys.anyJustPressed([UP, W]))
        {
            songListMenu.selectUp();
            currentlySelectedSong = songListMenu.selectedIndex;
        }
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
            v.put();
    }
}
