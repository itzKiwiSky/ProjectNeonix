package states.substates;

import flixel.math.FlxMath;
import flixel.graphics.frames.FlxAtlasFrames;
import core.Conductor;
import core.save.UserPreferences;
import flixel.sound.FlxSound;
import core.Global;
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

typedef CapeShake =
{
    var time:Float;
    var duration:Float;
    var intensity:Float;
    var baseAngle:Float;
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
    
    var shakeCape:CapeShake = {
        time: 0,
        duration: 0,
        intensity: 0,
        baseAngle: 0,
    };
    
    var canSelect:Bool = false;
    
    static inline final OVERLAP:Float = 256;
    static inline final capeSize:Int = 190;
    static inline final previewSeconds:Int = 20;
    static inline final PREVIEW_FADE_SECONDS:Float = 0.25;
    
    var songTitles:Array<LevelData> = [];
    
    var music:FlxSound;
    var loadedSongIndex:Int = -1;
    var previewStartTime:Float = 0;
    var previewEndTime:Float = 0;
    var previewSwitching:Bool = false;
    var previewLoopFading:Bool = false;
    var previewGeneration:Int = 0;
    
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
        
        for (songName in songList)
            songTitles.push(getSongData(songName));
            
        songListMenu = new SongListMenu(songTitles.map(n -> n.meta.title));
        songListMenu.x = FlxG.width * 2;
        add(songListMenu);
        
        openTransition();
    }
    
    function getSongData(levelName:String):LevelData
    {
        var levelData = Level.loadBuiltinPackage(levelName);
        if (levelData == null)
            throw 'Built-in level package "$levelName" has no metadata.';
        return levelData;
    }
    
    function updateCape()
    {
        cape.loadGraphic('assets/images/menu/capes/${songList[currentlySelectedSong]}.png');
        cape.setGraphicSize(capeSize, capeSize);
        
        // FlxSpriteUtil.drawRect(cape, 0, 0, capeSize, capeSize);
        
        cape.updateHitbox();
        cape.x = 64;
    }
    
    function updateSong()
    {
        final currentSong:LevelData = songTitles[currentlySelectedSong];
        Conductor.changeBPM(currentSong.meta.bpm);
        previewStartTime = Math.max(0, currentSong.meta.startPreview ?? 0) * 1000;
        previewLoopFading = false;
        previewSwitching = true;
        Conductor.songPosition = previewStartTime;
        
        final generation:Int = ++previewGeneration;
        if (music != null && music.playing)
        {
            music.fadeOut(PREVIEW_FADE_SECONDS, 0, (_) ->
            {
                if (generation == previewGeneration)
                    loadSelectedPreview(generation);
            });
        }
        else
            loadSelectedPreview(generation);
    }
    
    function loadSelectedPreview(generation:Int):Void
    {
        if (generation != previewGeneration)
            return;
            
        if (music != null && loadedSongIndex != currentlySelectedSong)
        {
            music.stop();
            music.destroy();
            music = null;
        }
        
        if (music == null)
        {
            music = FlxG.sound.create('assets/embed/music/${songList[currentlySelectedSong]}.ogg');
            music.persist = true;
            music.looped = false;
            loadedSongIndex = currentlySelectedSong;
        }
        
        previewStartTime = FlxMath.bound(previewStartTime, 0, music.length);
        previewEndTime = Math.min(previewStartTime + previewSeconds * 1000, music.length);
        startPreviewPlayback(generation);
    }
    
    function startPreviewPlayback(generation:Int):Void
    {
        if (generation != previewGeneration)
            return;
            
        music.stop();
        music.volume = 0;
        music.play(true, previewStartTime, previewEndTime);
        music.fadeIn(PREVIEW_FADE_SECONDS, 0, UserPreferences.musicVolume);
        previewSwitching = false;
        previewLoopFading = false;
        Conductor.songPosition = previewStartTime;
    }
    
    function updatePreviewLoop():Void
    {
        if (previewSwitching || previewLoopFading || previewEndTime <= previewStartTime)
            return;
            
        if (!music.playing)
        {
            startPreviewPlayback(previewGeneration);
            return;
        }
        
        final fadeStartTime:Float = Math.max(previewStartTime, previewEndTime - PREVIEW_FADE_SECONDS * 1000);
        if (music.time < fadeStartTime)
            return;
            
        previewLoopFading = true;
        final generation:Int = previewGeneration;
        music.fadeOut(PREVIEW_FADE_SECONDS, 0, (_) ->
        {
            if (generation == previewGeneration)
                startPreviewPlayback(generation);
        });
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
                    onComplete: (_) ->
                    {
                        updateSong();
                        canSelect = true;
                    },
                });
                FlxTween.tween(songListMenu, {x: 340}, 0.75, {
                    ease: FlxEase.sineOut,
                });
            }
        });
    }
    
    function closeTransition() {}
    
    override function update(elapsed:Float)
    {
        if (music != null)
        {
            if (!previewSwitching)
                Conductor.songPosition = music.time;
            updatePreviewLoop();
        }
            
        super.update(elapsed);
        
        if (!canSelect)
            return;
            
        final previousSong:Int = currentlySelectedSong;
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
        
        if (currentlySelectedSong != previousSong)
        {
            updateCape();
            updateSong();
        }
        
        updateShake(cape, elapsed);
        cape.y = FlxMath.lerp(cape.y, 190, 0.087);
    }
    
    override function onBeatHit()
    {
        beatCount++;
        shakeAngle(0.1, 0.2);
        cape.y += 5;
    }
    
    inline function shakeAngle(duration:Float, intensity:Float)
    {
        shakeCape.duration = duration;
        shakeCape.intensity = intensity;
    }
    
    inline function updateShake(spr:FlxSprite, elapsed:Float)
    {
        if (shakeCape.time > 0)
        {
            shakeCape.time -= elapsed;
            var decay = Math.max(shakeCape.time / shakeCape.duration, 0); // 1 -> 0
            spr.angle = shakeCape.baseAngle + FlxG.random.float(-1, 1) * shakeCape.intensity * decay;
        }
        else
            spr.angle = shakeCape.baseAngle;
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
