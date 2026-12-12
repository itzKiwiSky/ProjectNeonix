package states;

import core.save.UserPreferences;
import flixel.util.FlxTimer;
import states.substates.PausedSubstate;
import flixel.FlxObject;
import objects.core.Player;
import states.substates.GameOverSubstate;
import core.shaders.GrayscaleShader;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import openfl.filters.ShaderFilter;
import core.shaders.GlowShader;
import flixel.FlxCamera;
import flixel.util.FlxColor;
import openfl.media.Sound;
import haxe.io.Path;
import core.utils.Paths;
import core.managers.ActorManager;
import core.Conductor;
import core.LevelRuntime;
import core.MusicSyncedState;
import core.level.Level;
import core.level.Level.LevelData;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.math.FlxMath;
import flixel.sound.FlxSound;
import ui.GameUIButton;

class PlayState extends MusicSyncedState
{
    public static var levelName:String = "turn_around";
    public static var needRestart:Bool = false;
    
    var levelPath:String = "";
    var playtestData:Null<LevelData>;
    var playtestMode:Bool = false;
    var playtestStartTime:Float = 0;
    var gameplayStopped:Bool = false;
    var music:Null<FlxSound>;
    var playtestMusicAsset:Null<Sound>;
    var songStartTime:Float = 0;
    var songEndTime:Float = 0;
    var player:Player;
    var platformSprite:FlxSprite;
    var background:FlxSprite;
    var runtime:LevelRuntime;
    var gameCam:FlxCamera;
    var hudCam:FlxCamera;
    var returnButton:GameUIButton;
    var objectEditorButton:GameUIButton;
    var cameraMotionTime:Float = 0;
    var isPaused:Bool = false;
    
    static inline var CAMERA_SWAY_X:Float = 8;
    static inline var CAMERA_SWAY_Y:Float = 4;
    
    var cameraObject:FlxObject;
    
    var grayscale:GrayscaleShader;
    
    public function new(?playtestData:LevelData, ?playtestMusicAsset:Sound, playtestStartTime:Float = 0, ?levelPath:String)
    {
        super();
        this.playtestData = playtestData;
        this.playtestMusicAsset = playtestMusicAsset;
        this.playtestStartTime = playtestStartTime;
        this.levelPath = levelPath == null ? "" : levelPath;
        playtestMode = playtestData != null;
    }
    
    override public function create()
    {
        persistentDraw = persistentUpdate = true;
        
        ActorManager.init();
        ActorManager.randomizePositions = true; // o jogo sempre respeita Random X/Y
        
        cameraObject = new FlxObject();
        cameraObject.screenCenter();
        
        gameCam = new FlxCamera();
        FlxG.cameras.add(gameCam, true);
        
        hudCam = new FlxCamera();
        hudCam.bgColor = FlxColor.TRANSPARENT;
        FlxG.cameras.add(hudCam, false);
        
        platformSprite = new FlxSprite();
        platformSprite.loadGraphic("assets/images/game/platform.png");
        platformSprite.updateHitbox();
        platformSprite.y = (FlxG.height - platformSprite.height * 0.5) + 64;
        platformSprite.immovable = true;
        platformSprite.screenCenter(X);
        platformSprite.cameras = [gameCam];
        
        background = new FlxSprite();
        background.makeGraphic(FlxG.width, FlxG.height, FlxColor.TRANSPARENT);
        background.updateHitbox();
        background.scrollFactor.set(0.5, 0.5);
        background.screenCenter();
        background.cameras = [gameCam];
        
        player = new Player();
        setDefaultPlayerPosition();
        player.cameras = [gameCam];
        player.particleEmitter.cameras = [gameCam];
        
        // os efeitos precisam existir antes do load, é o que registra bg_color, camera_zoom...
        runtime = new LevelRuntime(background, platformSprite, gameCam);
        
        ActorManager.defaultCamera = gameCam;
        
        add(background);
        add(player);
        add(player.particleEmitter);
        add(platformSprite);
        add(runtime.active);
        
        #if EDITOR_ALLOWED
        if (playtestMode)
        {
            returnButton = new GameUIButton(8, 8, "Back to editor", returnToEditor, 144, 28);
            returnButton.cameras = [hudCam];
            returnButton.bg.cameras = [hudCam];
            returnButton.text.cameras = [hudCam];
            returnButton.broadcastButtonEvent = false;
            add(returnButton);
        }
        #end
        
        background.updateHitbox();
        
        FlxG.worldBounds.set(-128, 0, FlxG.width + 256, FlxG.height + 32);
        
        updateCameraTarget();
        
        grayscale = new GrayscaleShader(0);
        gameCam.follow(cameraObject, LOCKON, 1);
        var glow:GlowShader = new GlowShader(0.0025, 0.16, 0.14, 0xFFFFFFFF);
        gameCam.filters = [new ShaderFilter(glow), new ShaderFilter(grayscale)];
        
        player.onKill = () ->
        {
            if (playtestMode)
            {
                gameplayStopped = true;
                player.active = false;
                runtime.active.active = false;
                if (music != null)
                    music.stop();
                return;
            }
            
            if (music == null)
            {
                openSubState(new GameOverSubstate());
                return;
            }
            
            FlxTween.tween(grayscale, {strength: 1}, 0.75, {
                ease: FlxEase.sineOut,
                type: ONESHOT,
            });
            
            final deathTime:Float = music.time;
            music.pause();
            FlxTimer.wait(1, () ->
            {
                if (music == null)
                    return;
                    
                final rewindTo:Float = Math.max(songStartTime, deathTime - 5000);
                music.pitch = 0.5;
                music.play();
                FlxTween.tween(music, {pitch: 3}, 4, {
                    ease: FlxEase.quadIn,
                    type: ONESHOT,
                });
                FlxTween.num(deathTime, rewindTo, 4, {
                    ease: FlxEase.quadIn,
                    onComplete: (t:FlxTween) ->
                    {
                        if (music == null)
                            return;
                            
                        music.time = songStartTime;
                        Conductor.songPosition = songStartTime;
                        needRestart = true;
                    },
                }, (n:Float) ->
                    {
                        music.time = n;
                        Conductor.songPosition = n;
                    });
            });
        }
        
        reloadLevelData();
        
        super.create();
    }
    
    inline function setDefaultPlayerPosition()
    {
        player.screenCenter();
        player.y = platformSprite.y - player.hitbox.height;
        player.hitbox.setPosition(player.x, player.y);
    }
    
    function updateBackground(id:Int)
    {
        background.loadGraphic('assets/images/backgrounds/game_bg${StringTools.lpad(Std.string(id), "0", 2)}.png');
        background.setGraphicSize(FlxG.width * 1.2, FlxG.height * 1.2);
        background.updateHitbox();
        background.screenCenter();
    }
    
    function reloadLevelData()
    {
        var levelDir:String = levelPath == "" ? "" : Path.directory(levelPath);
        var level:LevelData;
        if (playtestData != null)
            level = playtestData;
        else if (levelPath != "")
            level = Level.load(levelPath);
        else
        {
            final packagedLevel:Null<LevelData> = Level.loadBuiltinPackage(levelName);
            if (packagedLevel != null)
            {
                level = packagedLevel;
                levelDir = 'builtin_level:$levelName';
            }
            else
                level = Level.loadJsonData(Paths.loadLevelData('builtin:$levelName.json'), true);
        }
        
        runtime.load(level);
        Conductor.changeBPM(level.meta.bpm ?? 110);
        
        if (level.meta.backgroundID > 0)
            updateBackground(level.meta.backgroundID);
            
        if (playtestMode)
        {
            if (playtestMusicAsset != null)
            {
                music = FlxG.sound.create(playtestMusicAsset);
                music.volume = 0.2;
                configureSongRange(level.meta.songStarting ?? 0, level.meta.songEnding ?? -1);
                var startAt:Float = FlxMath.bound(playtestStartTime, songStartTime, songEndTime);
                Conductor.songPosition = startAt;
                music.play(true, startAt);
            }
            else
                Conductor.songPosition = playtestStartTime;
            return;
        }
        
        var ref:String = Paths.songRef(level.meta.songFilename);
        var sound:Sound = Paths.loadSong(ref, levelDir);
        if (sound != null)
        {
            music = FlxG.sound.create(sound);
            music.volume = UserPreferences.musicVolume;
            configureSongRange(level.meta.songStarting ?? 0, level.meta.songEnding ?? -1);
            Conductor.songPosition = songStartTime;
            music.play(true, songStartTime);
        }
        else if (level.meta.songFilename != null && level.meta.songFilename != "")
            trace('Level audio not found: ref="$ref", searched "${Paths.resolve(ref, levelDir)}".');
    }
    
    function configureSongRange(configuredStart:Float, configuredEnd:Float)
    {
        songStartTime = FlxMath.bound(configuredStart, 0, music.length);
        songEndTime = configuredEnd < 0 ? music.length : FlxMath.bound(configuredEnd, songStartTime, music.length);
    }
    
    override public function update(elapsed:Float)
    {
        if (playtestMode && gameplayStopped)
        {
            super.update(elapsed);
            return;
        }
        
        #if EDITOR_ALLOWED
        player.invencible = playtestMode;
        if (playtestMode)
            updatePlaytestTimeControls(elapsed);
        #end
        
        if (!isPaused)
        {
            if (music != null)
            {
                if (music.time >= songEndTime)
                {
                    music.fadeOut(1, 0, (t:FlxTween) ->
                    {
                        music.pause();
                        music.time = songEndTime;
                    });
                }
                Conductor.songPosition = music.time;
                
                FlxG.watch.add(music, "time", "music time");
                FlxG.watch.add(player.hitbox, "y", "player y");
            }
            else if (!playtestMode)
                Conductor.songPosition = music.time;
                
            runtime.update(Conductor.songPosition);
            
            gameCam.targetOffset.set(runtime.cameraOffsetX, runtime.cameraOffsetY);
        }
        
        super.update(elapsed);
        
        FlxG.collide(player.hitbox, platformSprite);
        
        runtime.collide(player.hitbox);
        
        if (player.hitbox.y > FlxG.height)
        {
            player.damage();
            setDefaultPlayerPosition();
        }
        
        if (runtime.hits(player.hitbox))
            player.damage();
            
        #if EDITOR_ALLOWED
        if (FlxG.keys.justPressed.SEVEN)
        {
            if (music != null)
                music.stop();
            if (playtestMode)
                returnToEditor();
            else
                FlxG.switchState(() -> new EditorState());
        }
        
        if (FlxG.keys.justPressed.ESCAPE && !isPaused #if EDITOR_ALLOWED && !playtestMode #end)
        {
            isPaused = !isPaused;
            openSubState(new PausedSubstate());
        }
        
        if (playtestMode)
        {
            if (FlxG.keys.justPressed.R)
            {
                if (music != null)
                {
                    music.time = songStartTime;
                    Conductor.songPosition = songStartTime;
                }
            }
        }
        #end
        
        #if debug
        if (FlxG.keys.justPressed.Q)
        {
            player.health = 0;
            player.damage();
        }
        #end
        
        // player.updatePlayer(elapsed);
        
        resetLevel();
    }
    
    function updatePlaytestTimeControls(elapsed:Float)
    {
        if (FlxG.keys.justPressed.P && music != null)
        {
            if (music.playing)
                music.pause();
            else
                music.play(true, Conductor.songPosition);
        }
        
        var direction:Float = (FlxG.keys.pressed.RIGHT ? 1 : 0) - (FlxG.keys.pressed.LEFT ? 1 : 0);
        if (direction == 0)
            return;
            
        var speed:Float = FlxG.keys.pressed.SHIFT ? 5000 : (FlxG.keys.pressed.ALT ? 500 : 1000);
        var currentTime:Float = music == null ? Conductor.songPosition : music.time;
        var maximumTime:Float = music == null ? Math.POSITIVE_INFINITY : songEndTime;
        var newTime:Float = Math.max(songStartTime, Math.min(maximumTime, currentTime + direction * speed * elapsed));
        
        if (music != null)
            music.time = newTime;
        Conductor.songPosition = newTime;
    }
    
    public function resetLevel()
    {
        if (needRestart)
        {
            grayscale.strength = 0;
            if (music != null)
            {
                music.time = songStartTime;
                music.pitch = 1;
                Conductor.songPosition = songStartTime;
                music.play(true, songStartTime);
            }
            Conductor.recalculateTimings();
            player.reboot();
            setDefaultPlayerPosition();
            needRestart = false;
        }
    }
    
    function updateCameraTarget()
    {
        var worldCenterX = FlxG.worldBounds.x + FlxG.worldBounds.width * 0.5;
        var worldCenterY = FlxG.worldBounds.y + FlxG.worldBounds.height * 0.5;
        cameraObject.setPosition(worldCenterX - cameraObject.width * 0.5, worldCenterY - cameraObject.height * 0.5);
    }
    
    #if EDITOR_ALLOWED
    function returnToEditor()
    {
        destroyMusic();
        FlxG.switchState(() -> new EditorState());
    }
    #end
    
    function destroyMusic()
    {
        if (music != null)
        {
            music.stop();
            music.destroy();
            music = null;
        }
    }
    
    override public function destroy()
    {
        destroyMusic();
        super.destroy();
    }
    
    override function onBeatHit() {}
}
