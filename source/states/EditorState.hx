#if EDITOR_ALLOWED
package states;

import core.utils.Paths;
import flash.events.KeyboardEvent;
import ui.GameUINumericStepper;
import ui.composite.GameUIColorPicker;
import core.level.Level.LevelColorChannel;
import haxe.io.Path;
import core.LevelRuntime;
import core.managers.EffectManager;
import ui.GameUIInputText;
import ui.GameUICheckbox;
import ui.GameUIDropdownMenu;
import editor.EchoCollisionOverlay;
import haxe.Json;
import sys.FileSystem;
import sys.io.File;
import ui.GameUIBox;
import flixel.FlxBasic;
import openfl.media.Sound;
import flixel.sound.FlxSound;
import lime.ui.FileDialogType;
import lime.ui.FileDialog;
import ui.GameUIButton;
import editor.EditorTimeline;
import flixel.util.FlxColor;
import flixel.FlxObject;
import flixel.FlxCamera;
import flixel.FlxSprite;
import core.managers.ActorManager;
import core.level.Level;
import flixel.math.FlxMath;
import core.Conductor;
import flixel.FlxG;
import flixel.text.FlxText;
import core.MusicSyncedState;
import core.managers.Timeline.TimelineEvent;
import ui.GameUIEventController.EngineUIEvent;

typedef EditorPlaytestSession =
{
    var levelData:LevelData;
    var currentLevelDir:String;
    var loadedMusicPath:String;
    var cursorMusicTime:Float;
    var musicTime:Float;
    var musicVolume:Float;
    var musicWasPlaying:Bool;
    var musicAsset:Null<Sound>;
    var selectedEvent:Null<TimelineEvent>;
    var selectedEvents:Array<TimelineEvent>;
    var editContexts:Array<EditorEditContext>;
    var activeTimelineEvents:Array<TimelineEvent>;
    var activeEventContainer:Array<TimelineEvent>;
    var activeEventTimeOffsets:Map<TimelineEvent, Float>;
    var activeContainerTimeOffset:Float;
    var activeLaneOverrides:Array<Null<Int>>;
}

typedef EditorEditContext =
{
    var focusEvent:TimelineEvent;
    var container:Array<TimelineEvent>;
    var visibleEvents:Array<TimelineEvent>;
    var containerTimeOffset:Float;
    var laneOverrides:Array<Null<Int>>;
    var selectedEvent:Null<TimelineEvent>;
    var selectedEvents:Array<TimelineEvent>;
    var cursorMusicTime:Float;
    var musicTime:Float;
    var musicVolume:Float;
    var musicWasPlaying:Bool;
}

class EditorState extends MusicSyncedState implements EngineUIEvent
{
    public static var playtestSession:Null<EditorPlaytestSession>;
    
    var timeText:FlxText;
    
    var runtime:LevelRuntime; // atores em janela de tempo + efeitos: o mesmo código do jogo
    var cursorMusicTime:Float = 0; // the music cursor, the truth source
    var music:Null<FlxSound>;
    var musicAsset:Null<Sound>;
    var levelData:LevelData;
    var hudCam:FlxCamera;
    var editorGameCamera:FlxCamera;
    var cameraPreviewTarget:FlxObject;
    var editorTimeline:EditorTimeline;
    
    // decoration objects
    var platformSprite:FlxSprite;
    var background:FlxSprite;
    
    // ui //
    var btnLoadLevel:GameUIButton;
    var btnSaveLevel:GameUIButton;
    var btnLoadSong:GameUIButton;
    var echoCollisionCheckbox:GameUICheckbox;
    var echoCollisionOverlay:EchoCollisionOverlay;
    var enterHandledByTextInput:Bool = false;
    
    var boxCurrentSelectedEvent:GameUIBox;
    var boxConfig:GameUIBox;
    
    var loadedMusicPath:String = "";
    
    var eventWidgets:Array<FlxSprite> = [];
    var eventWidgetBaseYs:Map<FlxSprite, Float> = [];
    var levelDataWidgets:Array<FlxSprite> = [];
    var levelWidgetBaseYs:Map<FlxSprite, Float> = [];
    var levelPanelScroll:Float = 0;
    var levelPanelContentHeight:Float = 0;
    
    public var selectedEvent(default, null):Null<TimelineEvent>;
    
    var selectedEvents:Array<TimelineEvent> = [];
    var activeTimelineEvents:Array<TimelineEvent> = [];
    var activeEventContainer:Array<TimelineEvent> = [];
    var activeEventTimeOffsets:Map<TimelineEvent, Float> = [];
    var activeContainerTimeOffset:Float = 0;
    var editContexts:Array<EditorEditContext> = [];
    var activeRuntimeData:LevelData;
    
    var isEventUIDirty:Bool = false; // set if the ui need to be rebuilt
    
    var lastCopiedEvents:Array<TimelineEvent> = [];
    var eventPanelScroll:Float = 0;
    var eventPanelContentHeight:Float = 0;
    
    var currentLevelDir:String = ""; // pasta do level aberto; vazio enquanto não foi salvo ou aberto
    
    var rootFields:Array<FieldDef> = [
        {
            key: "time",
            label: "Time",
            kind: FieldKind.Number,
            target: FieldTarget.Root,
            step: 10
        },
        {
            key: "lead",
            label: "Lead",
            kind: FieldKind.Number,
            target: FieldTarget.Root,
            step: 10,
            defaultValue: 0
        }
    ];
    
    override function create()
    {
        persistentDraw = persistentUpdate = true;
        
        cameraWorldConfig();
        
        hudCam = new FlxCamera();
        hudCam.bgColor = FlxColor.TRANSPARENT;
        hudCam.zoom = 1;
        
        editorGameCamera = FlxG.camera; // a câmera padrão passa a ser a do jogo
        editorGameCamera.bgColor = FlxColor.BLACK;
        cameraPreviewTarget = new FlxObject(FlxG.width * 0.5, FlxG.height * 0.5);
        editorGameCamera.follow(cameraPreviewTarget, LOCKON, 1);
        
        FlxG.cameras.add(hudCam, false);
        
        ActorManager.init();
        ActorManager.randomizePositions = false; // as opções Random X/Y também valem no preview
        
        FlxG.cameras.setDefaultDrawTarget(editorGameCamera, true);
        
        ActorManager.defaultCamera = editorGameCamera;
        
        createPreviewSprites();
        
        // os efeitos precisam existir antes de qualquer load: é o que registra bg_color, camera_offset...
        runtime = new LevelRuntime(background, platformSprite, editorGameCamera);
        add(runtime.active);
        
        echoCollisionOverlay = new EchoCollisionOverlay();
        echoCollisionOverlay.cameras = [editorGameCamera];
        echoCollisionOverlay.visible = false;
        add(echoCollisionOverlay);
        
        editorTimeline = new EditorTimeline();
        editorTimeline.cameras = [hudCam];
        add(editorTimeline);
        
        // timeline for editor //
        if (playtestSession == null)
            resetEditor();
        else
        {
            var session = playtestSession;
            playtestSession = null;
            restorePlaytestSession(session);
        }
        
        // for debug //
        timeText = new FlxText();
        timeText.size = 18;
        timeText.setPosition(10, FlxG.height - 30);
        timeText.cameras = [hudCam];
        add(timeText);
        
        createEventUI();
        createLevelConfigUI();
        
        rebuildLevelUI();
        rebuildEventUI();
        
        addUI();
        
        super.create();
    }
    
    function createEventUI()
    {
        boxCurrentSelectedEvent = new GameUIBox(FlxG.width - 260, 10, 256, cast(FlxG.height - editorTimeline.height) + 24);
        
        setUICamera(boxCurrentSelectedEvent, hudCam);
        add(boxCurrentSelectedEvent);
        
        boxCurrentSelectedEvent.visible = true;
    }
    
    function createLevelConfigUI()
    {
        boxConfig = new GameUIBox(0, 0, 480, FlxG.height - 128);
        boxConfig.screenCenter();
        setUICamera(boxConfig, hudCam);
        boxConfig.visible = boxConfig.active = false; // abre pelo botão "Level settings"
        add(boxConfig);
    }
    
    // invisível não basta: o box continuaria recebendo clique
    function toggleLevelSettings()
    {
        var open = !boxConfig.visible;
        boxConfig.visible = boxConfig.active = open;
    }
    
    function addLevelWidget(w:FlxSprite)
    {
        bindInputEnter(w);
        setUICamera(w, hudCam);
        boxConfig.add(w);
        levelDataWidgets.push(w);
        levelWidgetBaseYs.set(w, w.y);
        levelPanelContentHeight = Math.max(levelPanelContentHeight, w.y + w.height);
    }
    
    function clearLevelUI()
    {
        for (w in levelDataWidgets)
        {
            boxConfig.remove(w, true);
            if (Std.isOfType(w, GameUIInputText) && GameUIInputText.focusOn == cast(w, GameUIInputText))
                GameUIInputText.focusOn = null;
            if (Std.isOfType(w, GameUIColorPicker))
                cast(w, GameUIColorPicker).blur();
            w.destroy();
        }
        levelDataWidgets = [];
        levelWidgetBaseYs = [];
        levelPanelScroll = 0;
        levelPanelContentHeight = 0;
    }
    
    // recria o painel a partir do levelData; chame depois de carregar ou criar um level
    function rebuildLevelUI()
    {
        clearLevelUI();
        
        // level antigo sem cores no meta: elas viram explícitas, assim o arquivo salvo já carrega o estado inicial
        var meta:LevelMetaData = levelData.meta;
        meta.backgroundColor = meta.backgroundColor ?? LevelRuntime.DEFAULT_BG.copy();
        meta.platformColor = meta.platformColor ?? LevelRuntime.DEFAULT_PLATFORM.copy();
        meta.actorsColor = meta.actorsColor ?? LevelRuntime.DEFAULT_ACTORS.copy();
        var colorChannels = Level.ensureColorChannels(meta);
        meta.songStarting = meta.songStarting ?? 0;
        meta.songEnding = meta.songEnding ?? -1;
        runtime.applyMeta();
        
        var rowY:Float = 16;
        addLabeledInputText(rowY, "Title", meta.title, (t:String) -> levelData.meta.title = t);
        rowY += 36;
        addLabeledInputText(rowY, "Artist", meta.artist, (t:String) -> levelData.meta.artist = t);
        rowY += 36;
        addLabeledInputText(rowY, "Song", meta.songFilename, (t:String) ->
        {
            levelData.meta.songFilename = t;
            loadSongFromMeta(); // só troca quando o nome existe; enquanto você digita, falha em silêncio
        });
        rowY += 36;
        addLabeledNumericStepper(rowY, "BPM", 1, meta.bpm, 0, 999, 2, (v:Float) ->
        {
            levelData.meta.bpm = v;
            if (v > 0)
                Conductor.changeBPM(v);
        });
        rowY += 52;
        addLabeledNumericStepper(rowY, "Song start (ms)", 100, meta.songStarting, 0, 9999999, 0, (v:Float) -> levelData.meta.songStarting = v);
        rowY += 36;
        addLabeledNumericStepper(rowY, "Song end (ms)", 100, meta.songEnding, -9999999, 9999999, 0, (v:Float) -> levelData.meta.songEnding = v);
        rowY += 52;
        addColorRow("Background", colorChannel(Level.BACKGROUND_CHANNEL).color, rowY);
        rowY += 36;
        addColorRow("Platform", colorChannel(Level.PLATFORM_CHANNEL).color, rowY);
        rowY += 36;
        addColorRow("Actors", colorChannel(Level.ACTOR_COLOR_CHANNEL).color, rowY);
        rowY += 36;
        
        for (channel in colorChannels)
        {
            if (channel.id == Level.BACKGROUND_CHANNEL || channel.id == Level.PLATFORM_CHANNEL || channel.id == Level.ACTOR_COLOR_CHANNEL)
                continue;
            addCustomColorChannelRow(channel, rowY);
            rowY += 36;
        }
        
        addLevelWidget(new GameUIButton(8, rowY, "Add color channel", () ->
        {
            var nextId:Int = 1;
            var channelID:String = "";
            var idExists:Bool = true;
            while (idExists)
            {
                channelID = 'custom_$nextId';
                nextId++;
                idExists = false;
                for (channel in colorChannels)
                    if (channel.id == channelID)
                    {
                        idExists = true;
                        break;
                    }
            }
            colorChannels.push({id: channelID, name: "Color channel", color: [255, 255, 255]});
            runtime.applyMeta();
            rebuildLevelUI();
            rebuildEventUI();
        }, 150, 24));
        levelPanelContentHeight = Math.max(levelPanelContentHeight, rowY + 24);
        applyLevelPanelScroll();
    }
    
    function applyLevelPanelScroll()
    {
        var maxScroll:Float = Math.max(0, levelPanelContentHeight - boxConfig.bg.height);
        levelPanelScroll = FlxMath.bound(levelPanelScroll, 0, maxScroll);
        for (widget in levelDataWidgets)
        {
            var baseY:Null<Float> = levelWidgetBaseYs.get(widget);
            if (baseY == null)
                continue;
            widget.y = baseY - levelPanelScroll;
            var visible:Bool = widget.y + widget.height >= 0 && widget.y <= boxConfig.bg.height;
            if (!visible)
            {
                if (Std.isOfType(widget, GameUIInputText) && GameUIInputText.focusOn == cast(widget, GameUIInputText))
                    GameUIInputText.focusOn = null;
                if (Std.isOfType(widget, GameUIColorPicker))
                    cast(widget, GameUIColorPicker).blur();
            }
            widget.visible = widget.active = visible;
        }
    }
    
    function colorChannel(id:String):LevelColorChannel
    {
        for (channel in Level.ensureColorChannels(levelData.meta))
            if (channel.id == id)
                return channel;
        throw 'Missing required color channel "$id".';
    }
    
    function addLabeledInputText(posY:Float, text:String = "", initial:String = "", changed:String->Void)
    {
        addLevelWidget(new FlxText(8, posY, 100, text, 18));
        
        var input:GameUIInputText = new GameUIInputText(120, posY + 4, 220, null, 14);
        input.text = initial ?? "";
        input.onChange = (old:String, cur:String) -> changed(cur); // depois de preencher o texto, senão dispara na criação
        addLevelWidget(input);
    }
    
    function addLabeledNumericStepper(posY:Float, text:String = "", step:Float, defValue:Float, min:Float, max:Float, decimals:Int, onChange:Float->Void)
    {
        addLevelWidget(new FlxText(8, posY, 256, text, 18));
        
        var numeric:GameUINumericStepper = new GameUINumericStepper(200, posY + 4, step, defValue, min, max, decimals);
        numeric.onValueChange = () -> onChange(numeric.value);
        addLevelWidget(numeric);
    }
    
    // uma cor RGB com um quadradinho de prévia; altera o array do próprio meta
    function addColorRow(label:String, rgb:Array<Int>, rowY:Float)
    {
        addLevelWidget(new FlxText(8, rowY, 110, label, 16));
        addLevelWidget(new GameUIColorPicker(112, rowY, rgb, (color:Array<Int>) ->
        {
            for (i in 0...3)
                rgb[i] = color[i];
            runtime.applyMeta();
        }));
    }
    
    function addCustomColorChannelRow(channel:LevelColorChannel, rowY:Float)
    {
        var nameInput:GameUIInputText = new GameUIInputText(8, rowY + 4, 94, channel.name, 12);
        nameInput.onChange = (oldValue:String, newValue:String) -> channel.name = newValue;
        addLevelWidget(nameInput);
        
        addLevelWidget(new GameUIColorPicker(110, rowY, channel.color, (color:Array<Int>) ->
        {
            channel.color = color;
            runtime.applyMeta();
        }));
        
        addLevelWidget(new GameUIButton(400, rowY + 3, "Remove", () ->
        {
            var laneByEvent:Map<TimelineEvent, Null<Int>> = currentLaneMap();
            removeColorChannel(channel.id);
            selectEvents([
                for (event in selectedEvents)
                    if (findEventContainer(event, levelData.events) != null) event
            ]);
            if (editContexts.length > 0)
                rebuildActiveEditTimeline(laneByEvent);
            else
            {
                activeTimelineEvents = levelData.events;
                activeEventTimeOffsets = [];
                editorTimeline.setEvents(activeTimelineEvents, [for (event in activeTimelineEvents) laneByEvent.get(event)]);
                editorTimeline.setEventTimeOffsets(activeEventTimeOffsets);
            }
            runtime.applyMeta();
            onEventsChanged();
            rebuildLevelUI();
            rebuildEventUI();
        }, 64, 24));
    }
    
    function removeColorChannel(channelID:String)
    {
        var channels = Level.ensureColorChannels(levelData.meta);
        for (i in 0...channels.length)
            if (channels[i].id == channelID)
            {
                channels.splice(i, 1);
                break;
            }
            
        function clean(events:Array<TimelineEvent>)
        {
            var index:Int = 0;
            while (index < events.length)
            {
                var event:TimelineEvent = events[index];
                if (event.object == "color_channel" && event.params != null && Reflect.field(event.params, "channel") == channelID)
                {
                    events.splice(index, 1);
                    continue;
                }
                
                if (event.params != null)
                {
                    if (Reflect.field(event.params, "colorChannel") == channelID)
                        Reflect.setField(event.params, "colorChannel", Level.ACTOR_COLOR_CHANNEL);
                    var children:Dynamic = Reflect.field(event.params, "children");
                    if (event.object == "actor_group" && Std.isOfType(children, Array))
                        clean(cast children);
                }
                index++;
            }
        }
        clean(levelData.events);
    }
    
    inline function setUICamera(obj:FlxBasic, camera:FlxCamera)
        obj.cameras = [camera];
        
    inline function pauseSong()
        if (music != null)
            music.pause();
            
    inline function stopSong()
        if (music != null)
            music.stop();
            
    function replaceMusic(sound:Sound)
    {
        destroyMusic();
        musicAsset = sound;
        music = FlxG.sound.load(sound);
    }
    
    function destroyMusic()
    {
        if (music != null)
        {
            music.stop();
            music.destroy();
            music = null;
        }
        musicAsset = null;
    }
    
    function addUI()
    {
        var padding:Float = 8;
        var space:Float = padding;
        
        btnLoadLevel = new GameUIButton(space, 8, "Load Level", () ->
        {
            pauseSong();
            var dialog:FileDialog = new FileDialog();
            dialog.onSelect.add((path:String) -> loadLevel(path));
            dialog.browse(FileDialogType.OPEN, "json", null, "Load Level");
        });
        
        space = padding + btnLoadLevel.x + btnLoadLevel.width;
        
        btnSaveLevel = new GameUIButton(space, 8, "Save Level", () ->
        {
            pauseSong();
            var dialog:FileDialog = new FileDialog();
            dialog.onSelect.add((path:String) -> saveLevel(path));
            dialog.browse(FileDialogType.SAVE, "json", "myLevel.json", "Save Level Package");
        });
        
        space = padding + btnSaveLevel.x + btnSaveLevel.width;
        
        btnLoadSong = new GameUIButton(space, 8, "Load song", () ->
        {
            var dialog:FileDialog = new FileDialog();
            dialog.onSelect.add((path:String) ->
            {
                loadedMusicPath = path;
                levelData.meta.songFilename = ""; // música nova: o Save vai copiar para audio.ogg
                replaceMusic(loadAudio(path));
                rebuildLevelUI(); // o campo Song passa a mostrar vazio
            });
            
            dialog.browse(FileDialogType.OPEN, "ogg", null, "Load audio");
        });
        
        space = padding + btnLoadSong.x + btnLoadSong.width;
        
        var btnCreateLevel:GameUIButton = new GameUIButton(space, 8, "Create level", () -> createEmptyLevel());
        
        space = padding + btnCreateLevel.x + btnCreateLevel.width;
        var btnLevelSettings:GameUIButton = new GameUIButton(space, 8, "Level settings", () -> toggleLevelSettings());
        
        space = padding + btnLevelSettings.x + btnLevelSettings.width;
        var btnPlayLevel:GameUIButton = new GameUIButton(space, 8, "Playtest", startPlaytest);
        space = padding + btnPlayLevel.x + btnPlayLevel.width;
        echoCollisionCheckbox = new GameUICheckbox(space, 8, "Echo collisions", 110, (enabled:Bool) ->
        {
            echoCollisionOverlay.visible = enabled;
            if (!enabled)
                echoCollisionOverlay.clearShapes();
        });
        
        setUICamera(btnLoadLevel, hudCam);
        setUICamera(btnSaveLevel, hudCam);
        setUICamera(btnLoadSong, hudCam);
        setUICamera(btnCreateLevel, hudCam);
        setUICamera(btnLevelSettings, hudCam);
        setUICamera(btnPlayLevel, hudCam);
        setUICamera(echoCollisionCheckbox, hudCam);
        
        add(btnLoadLevel);
        add(btnSaveLevel);
        add(btnLoadSong);
        add(btnCreateLevel);
        add(btnLevelSettings);
        add(btnPlayLevel);
        add(echoCollisionCheckbox);
    }
    
    function startPlaytest()
    {
        var playtestData:LevelData = levelData;
        playtestSession = {
            levelData: levelData,
            currentLevelDir: currentLevelDir,
            loadedMusicPath: loadedMusicPath,
            cursorMusicTime: cursorMusicTime,
            musicTime: music == null ? cursorMusicTime : music.time,
            musicVolume: music == null ? 1 : music.volume,
            musicWasPlaying: music != null && music.playing,
            musicAsset: musicAsset,
            selectedEvent: selectedEvent,
            selectedEvents: selectedEvents.copy(),
            editContexts: editContexts.copy(),
            activeTimelineEvents: activeTimelineEvents,
            activeEventContainer: activeEventContainer,
            activeEventTimeOffsets: activeEventTimeOffsets,
            activeContainerTimeOffset: activeContainerTimeOffset,
            activeLaneOverrides: editorTimeline.getLaneOverrides()
        };
        
        if (music != null)
        {
            music.pause();
            music.destroy();
            music = null;
        }
        
        FlxG.switchState(() -> new PlayState(playtestData, musicAsset, cursorMusicTime));
    }
    
    function restorePlaytestSession(session:EditorPlaytestSession)
    {
        levelData = session.levelData;
        currentLevelDir = session.currentLevelDir;
        loadedMusicPath = session.loadedMusicPath;
        cursorMusicTime = session.cursorMusicTime;
        musicAsset = session.musicAsset;
        music = musicAsset == null ? null : FlxG.sound.load(musicAsset);
        
        editContexts = session.editContexts;
        activeTimelineEvents = session.activeTimelineEvents;
        activeEventContainer = session.activeEventContainer;
        activeEventTimeOffsets = session.activeEventTimeOffsets;
        activeContainerTimeOffset = session.activeContainerTimeOffset;
        activeRuntimeData = levelData;
        if (editContexts.length == 0)
            runtime.load(levelData);
        else
            refreshPreviewRuntime();
        Conductor.changeBPM(levelData.meta.bpm ?? 110);
        
        if (levelData.meta.backgroundID > 0)
            updateBackground(levelData.meta.backgroundID);
            
        var laneOverrides:Array<Null<Int>> = editContexts.length == 0 ? (levelData.editorMeta == null ? null : levelData.editorMeta.eventLanes) : session.activeLaneOverrides;
        editorTimeline.setEvents(activeTimelineEvents, laneOverrides);
        editorTimeline.setEventTimeOffsets(activeEventTimeOffsets);
        editorTimeline.cursorMusicTime = timelineCursorTime();
        Conductor.songPosition = cursorMusicTime;
        selectEvents(session.selectedEvents ?? (session.selectedEvent == null ? [] : [session.selectedEvent]), session.selectedEvent);
        
        if (music != null)
        {
            music.volume = session.musicVolume;
            if (session.musicWasPlaying)
                music.play(true, session.musicTime);
            else
                music.time = session.musicTime;
        }
    }
    
    inline function cameraWorldConfig()
        FlxG.worldBounds.set(0, 0, FlxG.width * 2, FlxG.height * 1.5);
        
    // will create the platform and the spritebg //
    function createPreviewSprites()
    {
        platformSprite = new FlxSprite();
        platformSprite.loadGraphic("assets/images/game/platform.png");
        platformSprite.updateHitbox();
        platformSprite.y = (FlxG.height - platformSprite.height * 0.5) + 64;
        platformSprite.immovable = true;
        platformSprite.screenCenter(X);
        platformSprite.color = 0xFFFFFFFF;
        
        background = new FlxSprite();
        background.loadGraphic("assets/images/backgrounds/game_bg07.png");
        background.setGraphicSize(FlxG.width * 1.2, FlxG.height * 1.2);
        background.scrollFactor.set(0.75, 0.75);
        background.updateHitbox();
        background.screenCenter();
        background.color = 0xFF6784D3;
        
        add(background);
        add(platformSprite);
    }
    
    override function update(elapsed:Float)
    {
        if (music != null && music.playing)
            cursorMusicTime = music.time;
            
        editorTimeline.cursorMusicTime = timelineCursorTime();
        Conductor.songPosition = cursorMusicTime;
        editorGameCamera.targetOffset.set(runtime.cameraOffsetX, runtime.cameraOffsetY);
        hudCam.scroll.set(0, 0);
        hudCam.zoom = 1;
        hudCam.angle = 0;
        
        var mouseHud = FlxG.mouse.getViewPosition(hudCam);
        var mouseHudX:Float = mouseHud.x;
        var mouseHudY:Float = mouseHud.y;
        
        var overTimeline = mouseHudY >= editorTimeline.y;
        var scrollLanes = overTimeline && FlxG.keys.pressed.SHIFT && FlxG.mouse.wheel != 0;
        if (scrollLanes)
            editorTimeline.scrollLanes(-FlxG.mouse.wheel);
            
        var overLevelConfig = boxConfig != null
            && boxConfig.visible
            && mouseHudX >= boxConfig.x
            && mouseHudX <= boxConfig.x + boxConfig.bg.width
            && mouseHudY >= boxConfig.y
            && mouseHudY <= boxConfig.y + boxConfig.bg.height;
        if (overLevelConfig && FlxG.mouse.wheel != 0)
        {
            levelPanelScroll -= FlxG.mouse.wheel * 32;
            applyLevelPanelScroll();
        }
        
        var overEventPanel = boxCurrentSelectedEvent != null
            && boxCurrentSelectedEvent.visible
            && mouseHudX >= boxCurrentSelectedEvent.x
            && mouseHudX <= boxCurrentSelectedEvent.x + boxCurrentSelectedEvent.bg.width
            && mouseHudY >= boxCurrentSelectedEvent.y
            && mouseHudY <= boxCurrentSelectedEvent.y + boxCurrentSelectedEvent.bg.height;
        if (overEventPanel && !scrollLanes && FlxG.mouse.wheel != 0)
        {
            eventPanelScroll = FlxMath.bound(eventPanelScroll - FlxG.mouse.wheel * 32, 0, Math.max(0, eventPanelContentHeight - boxCurrentSelectedEvent.bg.height + 8));
            applyEventPanelScroll();
        }
        
        // arrows and wheel, move the time //
        var wheel = scrollLanes || overEventPanel ? 0 : FlxG.mouse.wheel;
        var dir:Float = (FlxG.keys.pressed.RIGHT || wheel > 0 ? 1 : 0) - (FlxG.keys.pressed.LEFT || wheel < 0 ? 1 : 0);
        if (dir != 0)
        {
            var speed = 1000; // ms por segundo
            if (FlxG.keys.pressed.SHIFT)
                speed = 5000;
            else if (FlxG.keys.pressed.ALT)
                speed = 500;
            setSongTime(cursorMusicTime + dir * speed * elapsed);
        }
        
        // pause or play //
        if (music != null && FlxG.keys.justPressed.SPACE)
        {
            if (music.playing)
                music.pause();
            else
                music.play(true, cursorMusicTime);
        }
        
        // atalhos não valem enquanto você digita num campo de texto //
        if (GameUIInputText.focusOn == null)
        {
            if (FlxG.keys.justPressed.N)
                createEventAtCursor();
            if (FlxG.keys.justPressed.G)
                groupSelectedEvents();
            if (FlxG.keys.justPressed.ENTER
                && !enterHandledByTextInput
                && selectedEvent != null
                && selectedEvent.object == "actor_group")
                enterObjectEdit(selectedEvent);
            if (FlxG.keys.justPressed.ESCAPE && editContexts.length > 0)
                exitObjectEdit();
            if (FlxG.keys.justPressed.DELETE)
                deleteSelected();
            if (FlxG.keys.justPressed.C && selectedEvents.length > 0)
            {
                lastCopiedEvents = [for (e in selectedEvents) cloneEvent(e)];
                for (i in 0...lastCopiedEvents.length)
                    lastCopiedEvents[i].time += eventTimeOffset(selectedEvents[i]);
            }
            if (FlxG.keys.justPressed.V)
                createEventCopyAtCursor();
            if (FlxG.keys.justPressed.X)
                createExactEventCopy();
            if (FlxG.keys.justPressed.T)
                moveSelectedEventsToCursor(FlxG.keys.pressed.CONTROL);
            if (FlxG.keys.justPressed.END)
                goToLastEvent();
            if (FlxG.keys.justPressed.HOME)
                setSongTime(0);
            if (FlxG.keys.justPressed.UP)
                for (e in selectedEvents)
                    editorTimeline.moveEventToLane(e, -1);
            if (FlxG.keys.justPressed.DOWN)
                for (e in selectedEvents)
                    editorTimeline.moveEventToLane(e, 1);
        }
        enterHandledByTextInput = false;
        
        // select event //
        if (FlxG.mouse.justPressed && mouseHudY >= editorTimeline.y)
        {
            var hit = editorTimeline.eventAt(mouseHudX, mouseHudY);
            if (FlxG.keys.pressed.CONTROL)
            {
                if (hit == null)
                    selectEvents([]);
                else
                {
                    var selection = selectedEvents.copy();
                    if (selection.indexOf(hit) >= 0)
                        selection.remove(hit);
                    else
                        selection.push(hit);
                    selectEvents(selection, hit);
                }
            }
            else if (hit != null)
                selectEvents([hit], hit);
        }
        
        if (isEventUIDirty && boxCurrentSelectedEvent != null)
            rebuildEventUI();
            
        runtime.update(cursorMusicTime); // janela de atores + efeitos, igual ao jogo
        
        var editStatus:String = editContexts.length == 0 ? " | G: group | Enter: edit" : " | Editing: "
            + editContexts[editContexts.length - 1].focusEvent.object + " [Enter: edit, Esc: back]";
        timeText.text = 'CurrentTime:${Math.round(cursorMusicTime)} | step: $curStep | playing: ${music != null && music.playing} | Copied events: ${lastCopiedEvents.length}${editStatus}';
        
        super.update(elapsed);
        
        if (echoCollisionCheckbox.checked)
        {
            var shapes:Array<echo.Shape> = [];
            for (actor in runtime.active.members)
                if (actor != null)
                    for (shape in actor.allCollisionShapes())
                        shapes.push(shape);
            echoCollisionOverlay.renderShapes(shapes);
        }
    }
    
    // the only way to move on the time //
    function setSongTime(time:Float)
    {
        if (music == null)
            return;
            
        cursorMusicTime = FlxMath.bound(time, 0, music.length);
        
        if (music.playing)
            music.time = cursorMusicTime;
            
        music.time = cursorMusicTime;
        Conductor.songPosition = cursorMusicTime;
    }
    
    function goToLastEvent()
    {
        if (activeTimelineEvents.length == 0)
            return;
            
        var lastEventTime:Float = eventDisplayTime(activeTimelineEvents[0]);
        for (event in activeTimelineEvents)
            if (eventDisplayTime(event) > lastEventTime)
                lastEventTime = eventDisplayTime(event);
                
        setSongTime(lastEventTime + activeContainerTimeOffset);
    }
    
    inline function snapTime(t:Float):Float
        return Math.round(t / Conductor.stepCrochet) * Conductor.stepCrochet;
        
    function createEventAtCursor()
    {
        final type:String = "pulse_square";
        var e:TimelineEvent = {
            time: snapTime(timelineCursorTime()),
            object: type,
            lead: 750,
            params: ActorManager.defaultParams(type)
        };
        
        pushEvents([e]);
    }
    
    function pushEvents(events:Array<TimelineEvent>)
    {
        if (events.length == 0)
            return;
            
        var laneByEvent:Null<Map<TimelineEvent, Null<Int>>> = isEditingGroup() ? currentLaneMap() : null;
        for (e in events)
        {
            if (activeEventContainer.indexOf(e) < 0)
                activeEventContainer.push(e);
            if (laneByEvent != null)
                laneByEvent.set(e, null);
            else
            {
                if (activeTimelineEvents != activeEventContainer && activeTimelineEvents.indexOf(e) < 0)
                    activeTimelineEvents.push(e);
                activeEventTimeOffsets.set(e, activeContainerTimeOffset);
                editorTimeline.addEvent(e, false);
            }
            rebuildActor(e);
        }
        if (laneByEvent != null)
            rebuildActiveEditTimeline(laneByEvent);
        else
            editorTimeline.relayout();
        selectEvents(events, events[events.length - 1]);
        onEventsChanged();
    }
    
    inline function cloneEvent(e:TimelineEvent):TimelineEvent
        return Json.parse(Json.stringify(e));
        
    function createExactEventCopy()
    {
        if (lastCopiedEvents.length == 0)
            return;
            
        var copies:Array<TimelineEvent> = [for (e in lastCopiedEvents) cloneEvent(e)];
        pushEvents(copies);
    }
    
    function moveSelectedEventsToCursor(alignAll:Bool)
    {
        if (selectedEvents.length == 0)
            return;
            
        var cursorTime:Float = timelineCursorTime();
        if (selectedEvents.length > 1 && !alignAll)
        {
            var earliestTime:Float = eventDisplayTime(selectedEvents[0]);
            for (e in selectedEvents)
                earliestTime = Math.min(earliestTime, eventDisplayTime(e));
                
            var delta:Float = cursorTime - earliestTime;
            for (e in selectedEvents)
            {
                e.time += delta;
                rebuildActor(e);
            }
        }
        else
        {
            for (e in selectedEvents)
            {
                e.time = cursorTime - eventTimeOffset(e);
                rebuildActor(e);
            }
        }
        editorTimeline.relayout();
        onEventsChanged();
    }
    
    function createEventCopyAtCursor()
    {
        if (lastCopiedEvents.length == 0)
            return;
            
        var earliestTime:Float = lastCopiedEvents[0].time;
        for (e in lastCopiedEvents)
            if (e.time < earliestTime)
                earliestTime = e.time;
                
        var offset = snapTime(timelineCursorTime()) - earliestTime;
        var copies:Array<TimelineEvent> = [];
        for (source in lastCopiedEvents)
        {
            var copy = cloneEvent(source);
            copy.time += offset;
            copies.push(copy);
        }
        pushEvents(copies);
    }
    
    function deleteSelected()
    {
        if (selectedEvents.length == 0)
            return;
            
        var laneByEvent:Null<Map<TimelineEvent, Null<Int>>> = isEditingGroup() ? currentLaneMap() : null;
        var deletesFocus:Bool = editContexts.length > 0 && selectedEvents.indexOf(editContexts[editContexts.length - 1].focusEvent) >= 0;
        
        for (e in selectedEvents.copy())
        {
            removeActorOf(e);
            editorTimeline.removeEvent(e);
            removeEventFromContainer(e);
            activeTimelineEvents.remove(e);
            activeEventTimeOffsets.remove(e);
        }
        selectEvents([]);
        if (deletesFocus)
        {
            exitObjectEdit();
            return;
        }
        if (laneByEvent != null)
            rebuildActiveEditTimeline(laneByEvent);
        onEventsChanged();
    }
    
    // o runtime é dono dos atores e dos efeitos; o editor só avisa quando o dado muda
    function rebuildActor(e:TimelineEvent)
    {
        if (editContexts.length == 0)
            runtime.rebuildActor(e);
    }
    
    function removeActorOf(e:TimelineEvent)
    {
        if (editContexts.length == 0)
            runtime.removeActorOf(e);
    }
    
    function onEventsChanged()
    {
        if (editContexts.length == 0)
            runtime.eventsChanged();
        else
            refreshPreviewRuntime();
    }
    
    function groupSelectedEvents()
    {
        if (selectedEvents.length == 0)
            return;
        if (editContexts.length > 0 && editContexts[editContexts.length - 1].focusEvent.object != "actor_group")
            return;
            
        var container:Null<Array<TimelineEvent>> = findEventContainer(selectedEvents[0], levelData.events);
        if (container == null)
            return;
        for (event in selectedEvents)
            if (findEventContainer(event, levelData.events) != container)
                return;
                
        var selectedInOrder:Array<TimelineEvent> = [for (event in container) if (selectedEvents.indexOf(event) >= 0) event];
        if (selectedInOrder.length == 0)
            return;
            
        var earliestTime:Float = selectedInOrder[0].time;
        var pivotX:Float = 0;
        var pivotY:Float = 0;
        for (event in selectedInOrder)
        {
            earliestTime = Math.min(earliestTime, event.time);
            pivotX += ActorManager.posX(event);
            pivotY += ActorManager.posY(event);
        }
        pivotX /= selectedInOrder.length;
        pivotY /= selectedInOrder.length;
        
        var childEvents:Array<TimelineEvent> = [];
        for (event in selectedInOrder)
        {
            var child:TimelineEvent = cloneEvent(event);
            child.time -= earliestTime;
            childEvents.push(child);
        }
        
        var params:Dynamic = ActorManager.defaultParams("actor_group");
        Reflect.setField(params, "children", childEvents);
        Reflect.setField(params, "x", pivotX);
        Reflect.setField(params, "y", pivotY);
        var group:TimelineEvent = {
            time: earliestTime,
            object: "actor_group",
            id: nextGroupID(),
            lead: 0,
            params: params
        };
        
        var laneByEvent:Map<TimelineEvent, Null<Int>> = currentLaneMap();
        
        for (event in selectedInOrder)
            container.remove(event);
        container.push(group);
        
        if (editContexts.length == 0)
        {
            activeEventContainer = levelData.events;
            activeTimelineEvents = levelData.events;
            activeContainerTimeOffset = 0;
            activeEventTimeOffsets = [];
            var lanes:Array<Null<Int>> = [for (event in activeTimelineEvents) laneByEvent.get(event)];
            editorTimeline.setEvents(activeTimelineEvents, lanes);
            editorTimeline.setEventTimeOffsets(activeEventTimeOffsets);
            runtime.load(levelData);
        }
        else
        {
            rebuildActiveEditTimeline(laneByEvent);
            refreshPreviewRuntime();
        }
        selectEvents([group], group);
    }
    
    function enterObjectEdit(focusEvent:TimelineEvent)
    {
        if (focusEvent.object != "actor_group")
            return;
        var owner:Null<Array<TimelineEvent>> = findEventContainer(focusEvent, levelData.events);
        if (owner == null)
            return;
            
        persistActiveGroupLanes();
        var absoluteTime:Float = absoluteEventTime(focusEvent);
        var container:Array<TimelineEvent> = focusEvent.object == "actor_group" ? groupChildren(focusEvent) : owner;
        if (container == null)
            return;
            
        var context:EditorEditContext = {
            focusEvent: focusEvent,
            container: activeEventContainer,
            visibleEvents: activeTimelineEvents.copy(),
            containerTimeOffset: activeContainerTimeOffset,
            laneOverrides: editorTimeline.getLaneOverrides(),
            selectedEvent: selectedEvent,
            selectedEvents: selectedEvents.copy(),
            cursorMusicTime: cursorMusicTime,
            musicTime: music == null ? cursorMusicTime : music.time,
            musicVolume: music == null ? 1 : music.volume,
            musicWasPlaying: music != null && music.playing};
        editContexts.push(context);
        
        activeEventContainer = container;
        activeContainerTimeOffset = focusEvent.object == "actor_group" ? absoluteTime : absoluteTime - focusEvent.time;
        refreshActiveEditTimeline();
        editorTimeline.setEvents(activeTimelineEvents, focusEvent.object == "actor_group" ? groupLaneOverrides(focusEvent) : null);
        editorTimeline.setEventTimeOffsets(activeEventTimeOffsets);
        selectEvents([]);
        
        if (music != null && music.playing)
            music.pause();
        cursorMusicTime = music == null ? Math.max(0, absoluteTime) : FlxMath.bound(absoluteTime, 0, music.length);
        if (music != null)
            music.time = cursorMusicTime;
        editorTimeline.cursorMusicTime = timelineCursorTime();
        Conductor.songPosition = cursorMusicTime;
        refreshPreviewRuntime();
    }
    
    function exitObjectEdit()
    {
        if (editContexts.length == 0)
            return;
            
        persistActiveGroupLanes();
        var context:EditorEditContext = editContexts.pop();
        activeEventContainer = context.container;
        activeContainerTimeOffset = context.containerTimeOffset;
        cursorMusicTime = context.cursorMusicTime;
        Conductor.songPosition = cursorMusicTime;
        
        var laneByEvent:Map<TimelineEvent, Null<Int>> = [];
        for (i in 0...context.visibleEvents.length)
            laneByEvent.set(context.visibleEvents[i], i < context.laneOverrides.length ? context.laneOverrides[i] : null);
        if (editContexts.length == 0)
        {
            activeEventContainer = levelData.events;
            activeTimelineEvents = levelData.events;
            activeEventTimeOffsets = [];
            activeContainerTimeOffset = 0;
        }
        else
            refreshActiveEditTimeline();
        var restoredLanes:Array<Null<Int>> = [for (event in activeTimelineEvents) laneByEvent.get(event)];
        editorTimeline.setEvents(activeTimelineEvents, restoredLanes);
        editorTimeline.setEventTimeOffsets(activeEventTimeOffsets);
        var restoredSelection:Array<TimelineEvent> = [
            for (event in context.selectedEvents)
                if (findEventContainer(event, levelData.events) != null) event
        ];
        var restoredPrimary:Null<TimelineEvent> = context.selectedEvent != null
            && restoredSelection.indexOf(context.selectedEvent) >= 0 ? context.selectedEvent : null;
        selectEvents(restoredSelection, restoredPrimary);
        
        if (editContexts.length == 0)
        {
            activeRuntimeData = levelData;
            runtime.load(levelData);
        }
        else
            refreshPreviewRuntime();
            
        if (music != null)
        {
            music.volume = context.musicVolume;
            if (context.musicWasPlaying)
                music.play(true, context.musicTime);
            else
            {
                if (music.playing)
                    music.pause();
                music.time = context.musicTime;
            }
        }
    }
    
    function refreshActiveEditTimeline()
    {
        if (editContexts.length == 0)
            return;
            
        var focusEvent:TimelineEvent = editContexts[editContexts.length - 1].focusEvent;
        var container:Null<Array<TimelineEvent>> = focusEvent.object == "actor_group" ? groupChildren(focusEvent) : findEventContainer(focusEvent, levelData.events);
        if (container == null)
            return;
            
        activeEventContainer = container;
        var absoluteTime:Float = absoluteEventTime(focusEvent);
        activeContainerTimeOffset = focusEvent.object == "actor_group" ? absoluteTime : absoluteTime - focusEvent.time;
        
        var visibleEvents:Array<TimelineEvent> = focusEvent.object == "actor_group" ? container.copy() : [focusEvent];
        for (event in relatedEvents(focusEvent))
            if (visibleEvents.indexOf(event) < 0)
                visibleEvents.push(event);
                
        activeTimelineEvents = visibleEvents;
        activeEventTimeOffsets = [];
        for (event in visibleEvents)
            activeEventTimeOffsets.set(event, (findEventTimeOffset(event, levelData.events) ?? 0) - activeContainerTimeOffset);
    }
    
    function isEditingGroup():Bool
        return editContexts.length > 0 && editContexts[editContexts.length - 1].focusEvent.object == "actor_group";
        
    function currentLaneMap():Map<TimelineEvent, Null<Int>>
    {
        var laneByEvent:Map<TimelineEvent, Null<Int>> = [];
        var lanes:Array<Null<Int>> = editorTimeline.getLaneOverrides();
        for (i in 0...activeTimelineEvents.length)
            laneByEvent.set(activeTimelineEvents[i], i < lanes.length ? lanes[i] : null);
        return laneByEvent;
    }
    
    function rebuildActiveEditTimeline(laneByEvent:Map<TimelineEvent, Null<Int>>)
    {
        refreshActiveEditTimeline();
        var lanes:Array<Null<Int>> = [for (event in activeTimelineEvents) laneByEvent.get(event)];
        editorTimeline.setEvents(activeTimelineEvents, lanes);
        editorTimeline.setEventTimeOffsets(activeEventTimeOffsets);
    }
    
    function refreshPreviewRuntime()
    {
        if (editContexts.length == 0)
        {
            activeRuntimeData = levelData;
            runtime.load(levelData);
            return;
        }
        
        var focusEvent:TimelineEvent = editContexts[editContexts.length - 1].focusEvent;
        var previewEvents:Array<TimelineEvent> = [previewEvent(focusEvent)];
        for (event in relatedEvents(focusEvent))
            previewEvents.push(previewEvent(event));
            
        activeRuntimeData = {
            meta: levelData.meta,
            events: previewEvents,
            editorMeta: levelData.editorMeta
        };
        runtime.load(activeRuntimeData);
    }
    
    function previewEvent(event:TimelineEvent):TimelineEvent
    {
        var params:Dynamic = null;
        if (event.params != null)
        {
            params = {};
            for (key in Reflect.fields(event.params))
                Reflect.setField(params, key, Reflect.field(event.params, key));
        }
        return {
            time: absoluteEventTime(event),
            object: event.object,
            id: event.id,
            persistent: event.persistent,
            lead: event.lead,
            params: params,
            tracks: event.tracks
        };
    }
    
    function relatedEvents(focusEvent:TimelineEvent):Array<TimelineEvent>
    {
        var ids:Array<String> = [];
        collectActorIDs(focusEvent, ids);
        var descendants:Array<TimelineEvent> = [];
        collectDescendants(focusEvent, descendants);
        var related:Array<TimelineEvent> = [];
        for (event in collectAllEvents(levelData.events))
        {
            if (event == focusEvent || descendants.indexOf(event) >= 0 || event.params == null)
                continue;
            var target:Dynamic = Reflect.field(event.params, "target");
            if (Std.isOfType(target, String) && ids.indexOf(target) >= 0)
                related.push(event);
        }
        return related;
    }
    
    function collectActorIDs(event:TimelineEvent, ids:Array<String>)
    {
        if (event.id != null && event.id != "" && ids.indexOf(event.id) < 0)
            ids.push(event.id);
        for (child in groupChildren(event) ?? [])
            collectActorIDs(child, ids);
    }
    
    function collectDescendants(event:TimelineEvent, result:Array<TimelineEvent>)
    {
        for (child in groupChildren(event) ?? [])
        {
            result.push(child);
            collectDescendants(child, result);
        }
    }
    
    function collectAllEvents(events:Array<TimelineEvent>):Array<TimelineEvent>
    {
        var result:Array<TimelineEvent> = [];
        for (event in events)
        {
            result.push(event);
            result = result.concat(collectAllEvents(groupChildren(event) ?? []));
        }
        return result;
    }
    
    function groupChildren(event:TimelineEvent):Null<Array<TimelineEvent>>
    {
        if (event.object != "actor_group" || event.params == null)
            return null;
        var children:Dynamic = Reflect.field(event.params, "children");
        if (children == null)
            return [];
        if (!Std.isOfType(children, Array))
            throw 'Invalid actor_group "${event.id}": "children" must be an array.';
        return cast children;
    }
    
    function groupLaneOverrides(event:TimelineEvent):Null<Array<Null<Int>>>
    {
        if (event.id == null || levelData.editorMeta == null || levelData.editorMeta.groupEventLanes == null)
            return null;
        var lanes:Dynamic = Reflect.field(levelData.editorMeta.groupEventLanes, event.id);
        return Std.isOfType(lanes, Array) ? cast lanes : null;
    }
    
    function persistActiveGroupLanes()
    {
        if (editContexts.length == 0)
            return;
        var group:TimelineEvent = editContexts[editContexts.length - 1].focusEvent;
        if (group.object != "actor_group" || group.id == null)
            return;
        if (levelData.editorMeta == null)
            levelData.editorMeta = Level.emptyEditorMetadata();
        if (levelData.editorMeta.groupEventLanes == null)
            levelData.editorMeta.groupEventLanes = {};
        Reflect.setField(levelData.editorMeta.groupEventLanes, group.id, editorTimeline.getLaneOverrides());
    }
    
    function findEventContainer(target:TimelineEvent, events:Array<TimelineEvent>):Null<Array<TimelineEvent>>
    {
        for (event in events)
        {
            if (event == target)
                return events;
            var children:Array<TimelineEvent> = groupChildren(event) ?? [];
            var result:Null<Array<TimelineEvent>> = findEventContainer(target, children);
            if (result != null)
                return result;
        }
        return null;
    }
    
    function findEventTimeOffset(target:TimelineEvent, events:Array<TimelineEvent>, parentOffset:Float = 0):Null<Float>
    {
        for (event in events)
        {
            if (event == target)
                return parentOffset;
            var children:Array<TimelineEvent> = groupChildren(event) ?? [];
            var result:Null<Float> = findEventTimeOffset(target, children, parentOffset + event.time);
            if (result != null)
                return result;
        }
        return null;
    }
    
    inline function eventTimeOffset(event:TimelineEvent):Float
        return activeEventTimeOffsets.get(event) ?? findEventTimeOffset(event, levelData.events) ?? 0;
        
    inline function eventDisplayTime(event:TimelineEvent):Float
        return event.time + eventTimeOffset(event);
        
    inline function absoluteEventTime(event:TimelineEvent):Float
        return event.time + (findEventTimeOffset(event, levelData.events) ?? 0);
        
    inline function timelineCursorTime():Float
        return cursorMusicTime - activeContainerTimeOffset;
        
    function removeEventFromContainer(event:TimelineEvent)
    {
        var container:Null<Array<TimelineEvent>> = findEventContainer(event, levelData.events);
        if (container != null)
            container.remove(event);
        clearGroupLaneOverrides(event);
    }
    
    function clearGroupLaneOverrides(event:TimelineEvent)
    {
        if (event.object != "actor_group")
            return;
        if (event.id != null && levelData.editorMeta != null && levelData.editorMeta.groupEventLanes != null)
            Reflect.deleteField(levelData.editorMeta.groupEventLanes, event.id);
        for (child in groupChildren(event) ?? [])
            clearGroupLaneOverrides(child);
    }
    
    function nextGroupID():String
    {
        var suffix:Int = 1;
        var ids:Array<String> = [for (event in collectAllEvents(levelData.events)) if (event.id != null) event.id];
        while (ids.indexOf('group_${suffix}') >= 0)
            suffix++;
        return 'group_${suffix}';
    }
    
    function resetEditor()
    {
        // if there's any music playing, stop now //
        stopSong();
        editContexts = [];
        
        // we set the level data as empty level
        levelData = Level.emptyLevel();
        activeTimelineEvents = levelData.events;
        activeEventContainer = levelData.events;
        activeEventTimeOffsets = [];
        activeContainerTimeOffset = 0;
        activeRuntimeData = levelData;
        runtime.load(levelData);
        
        // clear the selected one //
        selectEvents([]);
        cursorMusicTime = 0;
        
        // we clear the song preloaded cuz we destroy it too //
        loadedMusicPath = "";
        
        destroyMusic();
        
        // and update the timeline to remove all the sprites//
        editorTimeline.destroyEventSprites();
        
        // predefined bpm //
        Conductor.changeBPM(100);
    }
    
    inline function loadAudio(path:String):Sound
        return Sound.fromFile(path);
        
    // carregar e criar um level vazio passam pelo mesmo caminho
    function applyLevel(data:LevelData, levelDir:String = "")
    {
        resetEditor();
        
        currentLevelDir = levelDir;
        levelData = data;
        activeTimelineEvents = levelData.events;
        activeEventContainer = levelData.events;
        activeEventTimeOffsets = [];
        activeContainerTimeOffset = 0;
        editContexts = [];
        activeRuntimeData = levelData;
        runtime.load(levelData);
        Conductor.changeBPM(levelData.meta.bpm ?? 110);
        
        var bgID:Int = levelData.meta.backgroundID;
        if (bgID > 0)
            updateBackground(bgID);
            
        var laneOverrides:Array<Null<Int>> = levelData.editorMeta == null ? null : levelData.editorMeta.eventLanes;
        editorTimeline.setEvents(activeTimelineEvents, laneOverrides);
        editorTimeline.setEventTimeOffsets(activeEventTimeOffsets);
        
        trace(currentLevelDir);
        
        if (!loadSongFromMeta() && levelDir != "")
        {
            var ref = Paths.songRef(levelData.meta.songFilename);
            trace('Música não encontrada: ref="$ref", procurei em "${Paths.resolve(ref, levelDir)}"');
        }
        
        rebuildLevelUI();
    }
    
    inline function loadLevel(path:String)
        applyLevel(Level.load(path), Path.directory(path));
        
    inline function createEmptyLevel()
        applyLevel(Level.emptyLevel());
        
    function updateBackground(id:Int)
    {
        background.loadGraphic('assets/images/backgrounds/game_bg${StringTools.lpad(Std.string(id), "0", 2)}.png');
        background.setGraphicSize(FlxG.width * 1.2, FlxG.height * 1.2);
        background.updateHitbox();
        background.screenCenter();
    }
    
    function saveLevel(path:String)
    {
        final selectedName:String = Path.withoutDirectory(path).toLowerCase();
        var packageDir:String = selectedName == "meta.json" ? Path.directory(path) : Path.withoutExtension(path);
        if (packageDir == "")
            packageDir = ".";
        if (!FileSystem.exists(packageDir))
            FileSystem.createDirectory(packageDir);
            
        final songRef:String = levelData.meta.songFilename ?? "";
        final songScheme:Null<String> = Paths.split(songRef).scheme;
        if (loadedMusicPath != "" && songScheme == null)
        {
            final target:String = Path.join([packageDir, "audio.ogg"]);
            if (Path.normalize(loadedMusicPath) != Path.normalize(target))
                File.copy(loadedMusicPath, target);
            levelData.meta.songFilename = "audio.ogg";
        }
        else if (songScheme == "builtin")
            levelData.meta.songFilename = Paths.canonicalSongRef(songRef);
            
        if (levelData.editorMeta == null)
            levelData.editorMeta = Level.emptyEditorMetadata();
        persistActiveGroupLanes();
        levelData.editorMeta.eventLanes = editContexts.length == 0 ? editorTimeline.getLaneOverrides() : editContexts[0].laneOverrides;
        
        currentLevelDir = packageDir;
        trace(currentLevelDir);
        Level.savePackage(Path.join([packageDir, "meta.json"]), levelData);
        if (loadedMusicPath != "" && songScheme == null)
            loadedMusicPath = Path.join([packageDir, "audio.ogg"]);
    }
    
    function rebuildEventUI()
    {
        isEventUIDirty = false;
        clearEventUI();
        eventPanelScroll = 0;
        
        if (selectedEvent == null)
            return;
            
        boxCurrentSelectedEvent.visible = true;
        
        createFieldWidgets();
        createTypeDropdown();
    }
    
    function clearEventUI()
    {
        for (w in eventWidgets)
        {
            boxCurrentSelectedEvent.remove(w, true);
            if (Std.isOfType(w, GameUIInputText) && GameUIInputText.focusOn == cast(w, GameUIInputText))
                GameUIInputText.focusOn = null;
            if (Std.isOfType(w, GameUIColorPicker))
                cast(w, GameUIColorPicker).blur();
            w.destroy();
        }
        eventWidgets = [];
        eventWidgetBaseYs = [];
        boxCurrentSelectedEvent.visible = false;
    }
    
    function holderOf(f:FieldDef):Dynamic
    {
        if (selectedEvent == null)
            return null;
        if (f.target == FieldTarget.Root)
            return selectedEvent;
        if (selectedEvent.params == null)
            selectedEvent.params = {};
        return selectedEvent.params;
    }
    
    function getValue(f:FieldDef):Dynamic
    {
        var holder = holderOf(f);
        var v:Dynamic = holder == null ? null : Reflect.field(holder, f.key);
        if (f.target == FieldTarget.Root && f.key == "time" && v != null && selectedEvent != null)
            v += eventTimeOffset(selectedEvent);
        if (v == null && holder != null && f.key == "noDamage" && selectedEvent != null && selectedEvent.object == "shape")
        {
            var oldSolid:Bool = Reflect.field(holder, "solid") == true;
            var oldCircle:Bool = Reflect.field(holder, "circle") == true;
            v = oldSolid && !oldCircle;
        }
        else if (v == null && holder != null && f.key == "useRandomX")
            v = Reflect.field(holder, "randomX");
        else if (v == null && holder != null && f.key == "useRandomY")
            v = Reflect.field(holder, "randomY");
        else if (v == null && holder != null && f.kind == FieldKind.Color && selectedEvent != null)
        {
            var red:Dynamic = Reflect.field(holder, "r");
            var green:Dynamic = Reflect.field(holder, "g");
            var blue:Dynamic = Reflect.field(holder, "b");
            if ((Std.isOfType(red, Int) || Std.isOfType(red, Float))
                && (Std.isOfType(green, Int) || Std.isOfType(green, Float))
                && (Std.isOfType(blue, Int) || Std.isOfType(blue, Float)))
                v = [red, green, blue];
        }
        return v ?? f.defaultValue;
    }
    
    function setValue(f:FieldDef, value:Dynamic)
    {
        for (e in selectedEvents)
        {
            var holder:Dynamic = f.target == FieldTarget.Root ? e : e.params;
            if (holder == null && f.target != FieldTarget.Root)
            {
                holder = {};
                e.params = holder;
            }
            if (holder != null)
            {
                var storedValue:Dynamic = value;
                if (f.kind == FieldKind.Color && Std.isOfType(value, Array))
                    storedValue = (cast value : Array<Int>).copy();
                if (f.target == FieldTarget.Root && f.key == "time")
                    storedValue = value - eventTimeOffset(e);
                Reflect.setField(holder, f.key, storedValue);
                if (f.key == "property" && e.object == "transform_actor")
                {
                    if (value == "scale_x" || value == "scale_y")
                    {
                        var currentValue:Dynamic = Reflect.field(holder, "value");
                        if (currentValue == null
                            || ((Std.isOfType(currentValue, Int) || Std.isOfType(currentValue, Float)) && currentValue <= 0))
                            Reflect.setField(holder, "value", 0.01);
                    }
                    isEventUIDirty = true;
                }
                rebuildActor(e); // o ator guarda cópias dos valores
            }
        }
        for (e in selectedEvents)
            editorTimeline.refreshEvent(e);
        editorTimeline.relayout(); // time, duration ou outro mudam a largura e a linha
        onEventsChanged();
    }
    
    function createFieldWidgets()
    {
        var ROW_HEIGHT:Float = 32;
        var rowY:Float = 8 + ROW_HEIGHT + 8; // abaixo do dropdown
        
        var fields = rootFields.copy();
        if (ActorManager.categoryOf(selectedEvent.object) == EventCategory.Obstacle)
        {
            fields.push({
                key: "id",
                label: "Actor ID",
                kind: FieldKind.Text,
                target: FieldTarget.Root,
                defaultValue: ""
            });
            fields.push({
                key: "persistent",
                label: "Until killed by event",
                kind: FieldKind.Checkbox,
                target: FieldTarget.Root,
                defaultValue: false
            });
            if (selectionHasType(selectedEvent.object))
                fields.push({
                    key: "colorChannel",
                    label: "Color channel",
                    kind: FieldKind.DropdownString,
                    options: [for (channel in Level.ensureColorChannels(levelData.meta)) channel.id],
                    defaultValue: Level.ACTOR_COLOR_CHANNEL
                });
        }
        if (selectionHasType(selectedEvent.object))
            fields = fields.concat(ActorManager.fieldsOf(selectedEvent.object));
            
        for (f in fields)
        {
            switch (f.kind)
            {
                case Number:
                    addNumberRow(f, rowY);
                case Checkbox:
                    var box:GameUICheckbox = new GameUICheckbox(8, rowY, f.label, null, (checked:Bool) -> setValue(f, checked));
                    box.checked = getValue(f) == true;
                    addWidget(box);
                case DropdownString:
                    final channelOptions:Array<LevelColorChannel> = colorChannelOptions(f);
                    final options:Array<String> = channelOptions.length > 0 ? [for (channel in channelOptions) channel.name] : (f.options ?? EffectManager.easingNames());
                    var boxW:Float = boxCurrentSelectedEvent.bg.width;
                    addWidget(new FlxText(8, rowY, 80, f.label, 14));
                    var dropdown:GameUIDropdownMenu = new GameUIDropdownMenu(boxW - 108, rowY, options, (idx:Int, name:String) ->
                    {
                        var value:String = name;
                        if (idx >= 0 && idx < channelOptions.length)
                            value = channelOptions[idx].id;
                        setValue(f, value);
                    });
                    
                    var selected:Dynamic = getValue(f);
                    var selectedName:String = selected == null ? "" : Std.string(selected);
                    for (channel in channelOptions)
                        if (channel.id == selectedName)
                            selectedName = channel.name;
                    if (options.indexOf(selectedName) < 0)
                        selectedName = options.indexOf("linear") >= 0 ? "linear" : (options.length > 0 ? options[0] : "");
                    dropdown.selectedLabel = selectedName;
                    addWidget(dropdown);
                case Color:
                    addColorFieldRow(f, rowY);
                case Text:
                    addTextRow(f, rowY);
            }
            rowY += ROW_HEIGHT;
        }
        eventPanelContentHeight = rowY;
        applyEventPanelScroll();
    }
    
    function applyEventPanelScroll()
    {
        if (boxCurrentSelectedEvent == null)
            return;
        var panelBottom:Float = boxCurrentSelectedEvent.bg.height;
        for (w in eventWidgets)
        {
            var baseY:Null<Float> = eventWidgetBaseYs.get(w);
            if (baseY == null)
                baseY = w.y - boxCurrentSelectedEvent.y;
            if (baseY < 40)
            {
                w.y = boxCurrentSelectedEvent.y + baseY;
                w.visible = w.y <= boxCurrentSelectedEvent.y + panelBottom;
            }
            else
            {
                w.y = boxCurrentSelectedEvent.y + baseY - eventPanelScroll;
                w.visible = w.y + w.height >= boxCurrentSelectedEvent.y + 40 && w.y <= boxCurrentSelectedEvent.y + panelBottom;
            }
        }
    }
    
    function addTextRow(f:FieldDef, rowY:Float)
    {
        var boxW:Float = boxCurrentSelectedEvent.bg.width;
        var ev:TimelineEvent = selectedEvent;
        
        addWidget(new FlxText(8, rowY, 88, f.label, 14));
        
        var input:GameUIInputText = new GameUIInputText(96, rowY, Std.int(boxW - 104), Std.string(getValue(f) ?? ""), 12);
        input.onChange = (old:String, value:String) ->
        {
            if (selectedEvent == ev)
                setValue(f, value);
        };
        addWidget(input);
    }
    
    function addNumberRow(f:FieldDef, rowY:Float)
    {
        var boxW:Float = boxCurrentSelectedEvent.bg.width;
        var ev:TimelineEvent = selectedEvent;
        
        addWidget(new FlxText(8, rowY, 80, f.label, 14));
        
        // argumentos: x, y, step, valor inicial, min, max, casas decimais
        var min:Float = f.min ?? 0;
        if (ev.object == "transform_actor" && f.key == "value")
        {
            var property:Dynamic = ev.params == null ? null : Reflect.field(ev.params, "property");
            if (property == "scale_x" || property == "scale_y")
                min = 0.01;
        }
        var stepper:GameUINumericStepper = new GameUINumericStepper(boxW - 108, rowY, f.step ?? 10, getValue(f) ?? 0, min, f.max ?? 999999, f.decimals ?? 0);
        stepper.onValueChange = () ->
        {
            if (selectedEvent == ev) // o painel pode já ter mudado de evento quando o callback dispara
                setValue(f, stepper.value);
        };
        addWidget(stepper);
    }
    
    function addColorFieldRow(f:FieldDef, rowY:Float)
    {
        var boxW:Float = boxCurrentSelectedEvent.bg.width;
        var colorValue:Dynamic = getValue(f);
        var rgb:Array<Int> = Std.isOfType(colorValue, Array)
            && (cast colorValue : Array<Dynamic>).length >= 3 ? cast colorValue : [255, 255, 255];
            
        addWidget(new FlxText(8, rowY + 5, 80, f.label, 14));
        addWidget(new GameUIColorPicker(boxW - 148, rowY, rgb, (color:Array<Int>) -> setValue(f, color)));
    }
    
    function colorChannelOptions(f:FieldDef):Array<LevelColorChannel>
    {
        var channelField:Bool = f.key == "colorChannel" || (selectedEvent.object == "color_channel" && f.key == "channel");
        if (!channelField)
            return [];
            
        var customOnly:Bool = f.key == "channel";
        return [
            for (channel in Level.ensureColorChannels(levelData.meta))
                if (!customOnly
                    || (channel.id != Level.BACKGROUND_CHANNEL
                        && channel.id != Level.PLATFORM_CHANNEL
                        && channel.id != Level.ACTOR_COLOR_CHANNEL)) channel
        ];
    }
    
    function addWidget(w:FlxSprite)
    {
        bindInputEnter(w);
        setUICamera(w, hudCam);
        eventWidgetBaseYs.set(w, w.y - boxCurrentSelectedEvent.y);
        boxCurrentSelectedEvent.add(w);
        eventWidgets.push(w);
    }
    
    function bindInputEnter(w:FlxSprite)
    {
        if (Std.isOfType(w, GameUIInputText))
        {
            var input:GameUIInputText = cast w;
            input.onPressEnter = (e:KeyboardEvent) ->
            {
                enterHandledByTextInput = true;
                GameUIInputText.focusOn = null;
            };
        }
    }
    
    function createTypeDropdown()
    {
        var dd:GameUIDropdownMenu = new GameUIDropdownMenu(8, 8, ActorManager.getActorNames(), (idx:Int, name:String) -> changeEventType(name), 140);
        var sameType = selectionHasType(selectedEvent.object);
        dd.selectedLabel = sameType ? selectedEvent.object : null;
        if (!sameType)
            dd.text = "Multiple types";
        addWidget(dd);
    }
    
    function selectionHasType(type:String):Bool
    {
        if (selectedEvents.length == 0)
            return false;
            
        for (e in selectedEvents)
            if (e.object != type)
                return false;
        return true;
    }
    
    function changeEventType(newType:String)
    {
        if (selectedEvent == null || selectedEvents.length == 0)
            return;
            
        if (newType != "actor_group")
            for (event in selectedEvents)
                if (event.object == "actor_group" && (groupChildren(event) ?? []).length > 0)
                {
                    trace("Cant change type of gropup that has object");
                    return;
                }
                
        for (e in selectedEvents)
        {
            if (e.object == newType)
                continue;
                
            var old:Dynamic = e.params;
            var fresh:Dynamic = ActorManager.defaultParams(newType);
            
            // keep the data that has equal fields
            if (old != null)
                for (k in Reflect.fields(fresh))
                    if (Reflect.hasField(old, k))
                        Reflect.setField(fresh, k, Reflect.field(old, k));
                        
            clearGroupLaneOverrides(e);
            e.object = newType;
            e.params = fresh;
            if (ActorManager.categoryOf(newType) == EventCategory.Map)
                e.lead = 0;
                
            rebuildActor(e);
            editorTimeline.refreshEvent(e);
        }
        onEventsChanged();
        isEventUIDirty = true;
    }
    
    function selectEvents(events:Array<TimelineEvent>, ?primary:Null<TimelineEvent>)
    {
        selectedEvents = events.copy();
        selectedEvent = primary != null
            && selectedEvents.indexOf(primary) >= 0 ? primary : (selectedEvents.length > 0 ? selectedEvents[selectedEvents.length - 1] : null);
        isEventUIDirty = true;
        if (editorTimeline != null)
            editorTimeline.setSelected(selectedEvents);
    }
    
    override public function destroy()
    {
        if (playtestSession == null)
            destroyMusic();
        super.destroy();
    }
    
    // carrega a música que o meta aponta; devolve se achou
    function loadSongFromMeta():Bool
    {
        var ref = Paths.songRef(levelData.meta.songFilename);
        var sound = Paths.loadSong(ref, currentLevelDir);
        if (sound == null)
            return false;
            
        replaceMusic(sound);
        
        // arquivo em disco: o Save sabe copiar; builtin e embed ficam só como referência
        loadedMusicPath = Paths.split(ref).scheme == null ? Path.join([currentLevelDir, ref]) : "";
        return true;
    }
    
    public function UIEvent(id:String, sender:Dynamic) {}
}
#end
