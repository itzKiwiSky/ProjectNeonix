package states.substates;

import flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup;
import flixel.text.FlxText;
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

inline final OVERLAP:Float = 256;
inline final capeSize:Int = 190;
inline final previewSeconds:Int = 20;
inline final PREVIEW_FADE_SECONDS:Float = 0.25;
inline final NEXA_FONT_BOLD_PATH:String = "assets/embed/fonts/nexa_bold.otf";
inline final NEXA_FONT_LIGHT_PATH:String = "assets/embed/fonts/nexa_light.otf";

class LevelSelectSubstate extends MusicSyncedSubstate
{
    var beatCount:Int = 0;
    
    var transitionLeft:TransitionSprite;
    var transitionRight:TransitionSprite;
    var leftBase:FlxSprite;
    var topBase:FlxSprite;
    var musInfo:MusicInfoSprite;
    
    static var currentlySelectedSong:Int = 0;
    
    var songListMenu:SongListMenu;
    
    var canSelect:Bool = false;
    
    var isLeaving:Bool = false;
    
    private static var songTitles:Array<LevelData> = [];
    private static var songList:Array<String> = ["turn_around", "life_is_game"];
    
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
        _parentState.persistentDraw = false;
        _parentState.persistentUpdate = false;
        currentlySelectedSong = Std.int(FlxMath.bound(currentlySelectedSong, 0, songList.length - 1));
        
        transitionLeft = new TransitionSprite();
        transitionRight = new TransitionSprite();
        transitionRight.flipX = true;
        transitionRight.flipY = true;
        
        var minWidth:Float = Std.int(FlxG.width / 2 + OVERLAP);
        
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
        
        musInfo = new MusicInfoSprite(songList);
        add(musInfo);
        
        songTitles = [];
        for (songName in songList)
            songTitles.push(getSongData(songName));
            
        songListMenu = new SongListMenu(songTitles.map(n -> n.meta.title), songTitles, currentlySelectedSong);
        songListMenu.x = FlxG.width * 2;
        add(songListMenu);
        
        isLeaving = false;
        
        openTransition();
    }
    
    function getSongData(levelName:String):LevelData
    {
        var levelData = Level.loadBuiltinPackage(levelName);
        if (levelData == null)
            throw 'Built-in level package "$levelName" has no metadata.';
        return levelData;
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
            
        musInfo.updateText();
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
        
        FlxTween.tween(musInfo, {y: 0}, 0.75, {
            ease: FlxEase.backOut,
        });
        
        FlxTween.tween(leftBase, {x: 0}, 0.5, {
            ease: FlxEase.sineOut,
            onComplete: (_) ->
            {
                FlxTween.tween(songListMenu, {x: 340}, 0.75, {
                    ease: FlxEase.sineOut,
                    onComplete: (_) ->
                    {
                        _parentState.persistentDraw = false;
                        _parentState.persistentUpdate = false;
                        updateSong();
                        canSelect = true;
                    },
                });
            }
        });
    }
    
    function closeTransition()
    {
        final lastBGLeftX:Float = -transitionLeft.width;
        final lastBGRightX:Float = FlxG.width;
        
        FlxTween.tween(musInfo, {y: FlxG.height}, 0.75, {
            ease: FlxEase.backIn,
            onComplete: (_) ->
            {
                FlxTween.tween(topBase, {y: -300}, 0.5, {
                    ease: FlxEase.sineIn,
                });
                
                FlxTween.tween(songListMenu, {x: FlxG.width * 2}, 0.75, {
                    ease: FlxEase.sineIn,
                });
                
                FlxTween.tween(leftBase, {x: -FlxG.width / 2}, 0.5, {
                    ease: FlxEase.sineIn,
                    onComplete: (_) ->
                    {
                        if (FlxG.sound.music != null)
                            FlxG.sound.music.fadeIn(1);
                            
                        _parentState.persistentDraw = true;
                        _parentState.persistentUpdate = true;
                        
                        FlxTween.tween(transitionLeft, {x: lastBGLeftX}, 0.5, {
                            ease: FlxEase.sineIn,
                            onComplete: (_) -> close(),
                        });
                        FlxTween.tween(transitionRight, {x: lastBGRightX}, 0.5, {
                            ease: FlxEase.sineIn,
                        });
                    }
                });
            }
        });
    }
    
    override function update(elapsed:Float)
    {
        if (music != null)
        {
            if (isLeaving)
                return;
                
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
        if (FlxG.keys.justPressed.ESCAPE)
        {
            isLeaving = true;
            canSelect = false;
            cleanupPreview();
            
            FlxG.sound.play("assets/sounds/sfx_back.ogg", UserPreferences.sfxVolume);
            
            closeTransition();
        }
        
        musInfo.currentlySelectedSong = currentlySelectedSong;
        
        if (currentlySelectedSong != previousSong)
        {
            musInfo.updateCape();
            updateSong();
        }
        
        musInfo.y = FlxMath.lerp(musInfo.y, 0, 0.068);
    }
    
    function cleanupPreview():Void
    {
        previewGeneration++;
        if (music != null)
        {
            music.stop();
            music.destroy();
            music = null;
        }
    }
    
    override public function destroy():Void
    {
        cleanupPreview();
        super.destroy();
    }
    
    override function onBeatHit()
    {
        beatCount++;
        musInfo.y += 10;
        musInfo.beatHit();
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
        
        FlxSpriteUtil.drawPolygon(this, vertices, 0xFF120722);
        
        for (v in vertices)
            v.put();
    }
}

class MusicInfoSprite extends FlxTypedSpriteGroup<FlxSprite>
{
    var shakeCape:CapeShake = {
        time: 0,
        duration: 0,
        intensity: 0,
        baseAngle: 0,
    };
    
    var songList:Array<String> = [];
    
    var cape:FlxSprite;
    var capeBorder:FlxSprite;
    var songName:FlxText;
    var songAuthor:FlxText;
    
    public var currentlySelectedSong:Int = 0;
    
    public function new(sl:Array<String>)
    {
        super();
        
        y = FlxG.height;
        
        var pos:Float = 190;
        
        cape = new FlxSprite();
        songList = sl;
        cape.makeGraphic(capeSize, capeSize, FlxColor.WHITE);
        updateCape();
        cape.y = pos;
        add(cape);
        
        capeBorder = new FlxSprite();
        capeBorder.loadGraphic("assets/images/menu/cape_border.png");
        capeBorder.setGraphicSize(capeSize, capeSize);
        capeBorder.updateHitbox();
        capeBorder.x = cape.x;
        capeBorder.y = pos;
        add(capeBorder);
        
        pos += cape.height + 32;
        
        songName = new FlxText();
        songName.font = NEXA_FONT_BOLD_PATH;
        songName.size = 24;
        songName.text = "${text_song_name}";
        songName.updateHitbox();
        songName.x = 64;
        songName.y = pos;
        songName.color = FlxColor.WHITE;
        add(songName);
        
        pos += songName.height + 24;
        
        songAuthor = new FlxText();
        songAuthor.font = NEXA_FONT_LIGHT_PATH;
        songAuthor.size = 16;
        songAuthor.text = "${text_author_music}";
        songAuthor.updateHitbox();
        songAuthor.x = 64;
        songAuthor.y = pos;
        songAuthor.color = FlxColor.WHITE;
        add(songAuthor);
    }
    
    public function updateCape()
    {
        @:privateAccess(LevelselectSubstate)
        cape.loadGraphic('assets/images/menu/capes/${LevelSelectSubstate.songList[LevelSelectSubstate.currentlySelectedSong]}.png');
        cape.setGraphicSize(capeSize, capeSize);
        
        cape.updateHitbox();
        cape.x = 64;
    }
    
    public function updateText()
    {
        @:privateAccess(LevelSelectSubstate) {
            songName.text = LevelSelectSubstate.songTitles[LevelSelectSubstate.currentlySelectedSong].meta.title;
            songName.updateHitbox();
            songAuthor.text = LevelSelectSubstate.songTitles[LevelSelectSubstate.currentlySelectedSong].meta.artist;
            songAuthor.updateHitbox();
        }
    }
    
    public function shakeAngle(duration:Float, intensity:Float)
    {
        shakeCape.duration = duration;
        shakeCape.time = duration;
        shakeCape.intensity = intensity;
    }
    
    public function updateShake(spr:FlxSprite, elapsed:Float)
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
    
    override function update(elapsed:Float)
    {
        super.update(elapsed);
        if (shakeCape.time > 0)
        {
            shakeCape.time -= elapsed;
            var decay = Math.max(shakeCape.time / shakeCape.duration, 0); // 1 -> 0
            cape.angle = shakeCape.baseAngle + FlxG.random.float(-1, 1) * shakeCape.intensity * decay;
        }
        else
            cape.angle = shakeCape.baseAngle;
            
        capeBorder.angle = cape.angle;
    }
    
    public function beatHit()
        shakeAngle(0.25, FlxG.random.float(4, 6));
}
