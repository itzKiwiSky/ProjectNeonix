package states;

import core.MusicSyncedState;
import core.Conductor;
import core.LevelRuntime;
import core.level.Level;
import core.level.Level.LevelData;
import core.managers.ActorManager;
import core.managers.Timeline.TimelineEvent;
import editor.EditorCollisionOverlay;
import editor.EditorTimeline;
import editor.ui.EditorUI;
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.util.FlxColor;

class EditorState extends MusicSyncedState
{
    var levelData:LevelData;
    var runtime:LevelRuntime;
    var timeline:EditorTimeline;
    var editorUI:EditorUI;
    var collisionOverlay:EditorCollisionOverlay;
    var cameraPreviewTarget:FlxObject;
    var backgroundEffectTarget:FlxSprite;
    var platformEffectTarget:FlxSprite;
    var hudCamera:FlxCamera;
    var cursorMusicTime:Float = 0;
    var activeLayer:String = "gameplay";

    static var nextEventId:Int = 1;
    static inline var DEFAULT_EVENT_TYPE:String = "pulse_square";
    static inline var NORMAL_SEEK_SPEED:Float = 1000;
    static inline var FINE_SEEK_SPEED:Float = 250;
    static inline var FAST_SEEK_SPEED:Float = 5000;

    override function create():Void
    {
        super.create();
        persistentDraw = persistentUpdate = true;

        ActorManager.init();
        ActorManager.randomizePositions = false;
        ActorManager.defaultCamera = FlxG.camera;
        cameraPreviewTarget = new FlxObject(FlxG.width * 0.5, FlxG.height * 0.5);
        FlxG.camera.follow(cameraPreviewTarget, LOCKON, 1);

        backgroundEffectTarget = new FlxSprite();
        backgroundEffectTarget.makeGraphic(1, 1, FlxColor.TRANSPARENT);
        platformEffectTarget = new FlxSprite();
        platformEffectTarget.makeGraphic(1, 1, FlxColor.TRANSPARENT);

        runtime = new LevelRuntime(backgroundEffectTarget, platformEffectTarget, FlxG.camera);
        add(runtime.active);
        collisionOverlay = new EditorCollisionOverlay(FlxG.camera);
        add(collisionOverlay);

        hudCamera = new FlxCamera();
        hudCamera.bgColor = FlxColor.TRANSPARENT;
        FlxG.cameras.add(hudCamera, false);

        levelData = Level.emptyLevel();
        timeline = new EditorTimeline();
        timeline.setEvents(levelData.events);

        editorUI = new EditorUI(setActiveLayer, setCollisionVisibility);
        editorUI.setCamera(hudCamera);
        add(editorUI);

        runtime.load(levelData);
        refreshTimeline();
        Conductor.changeBPM(levelData.meta.bpm);
        setCursorTime(0);
    }

    override function update(elapsed:Float):Void
    {
        handleTimelineInput(elapsed);
        editorUI.timeline.cursorMusicTime = cursorMusicTime;
        FlxG.camera.targetOffset.set(runtime.cameraOffsetX, runtime.cameraOffsetY);
        runtime.update(cursorMusicTime);
        Conductor.songPosition = cursorMusicTime;
        super.update(elapsed);
        collisionOverlay.refresh(runtime.editorCollisionShapes());
    }

    override public function destroy():Void
    {
        if (runtime != null)
            runtime.clear();
        if (cameraPreviewTarget != null)
            cameraPreviewTarget.destroy();
        if (backgroundEffectTarget != null)
            backgroundEffectTarget.destroy();
        if (platformEffectTarget != null)
            platformEffectTarget.destroy();
        if (hudCamera != null)
            FlxG.cameras.remove(hudCamera);
        super.destroy();
    }

    function handleTimelineInput(elapsed:Float):Void
    {
        var mouse = FlxG.mouse.getViewPosition(hudCamera);
        var overTimeline:Bool = mouse.y >= editorUI.timeline.y;

        if (overTimeline && FlxG.mouse.wheel != 0 && FlxG.keys.pressed.SHIFT)
            editorUI.timeline.scrollLanes(-FlxG.mouse.wheel);
        else if (!overTimeline && FlxG.mouse.wheel != 0)
            seekBy(FlxG.mouse.wheel * NORMAL_SEEK_SPEED);

        var direction:Int = (FlxG.keys.pressed.RIGHT ? 1 : 0) - (FlxG.keys.pressed.LEFT ? 1 : 0);
        if (direction != 0)
        {
            var speed:Float = FlxG.keys.pressed.SHIFT ? FAST_SEEK_SPEED : (FlxG.keys.pressed.CONTROL ? FINE_SEEK_SPEED : NORMAL_SEEK_SPEED);
            seekBy(direction * speed * elapsed);
        }

        if (FlxG.keys.justPressed.HOME)
            setCursorTime(0);
        if (FlxG.keys.justPressed.END)
            setCursorTime(timeline.endTime());

        if (FlxG.mouse.justPressed && overTimeline)
        {
            var hit:Null<TimelineEvent> = editorUI.timeline.eventAt(mouse.x, mouse.y);
            if (FlxG.keys.pressed.CONTROL && hit != null)
                timeline.select(hit, true);
            else
                timeline.select(hit);
            editorUI.timeline.setSelected(timeline.selectedEvents);
        }

        if (FlxG.keys.justPressed.N)
            createEventAtCursor();
        if (FlxG.keys.justPressed.C)
            timeline.copySelection();
        if (FlxG.keys.justPressed.V)
            addEvents(timeline.pasteAt(cursorMusicTime));
        if (FlxG.keys.justPressed.X)
            addEvents(timeline.duplicateSelection());
        if (FlxG.keys.justPressed.T)
        {
            timeline.moveSelectionTo(cursorMusicTime);
            refreshLevel();
        }
        if (FlxG.keys.justPressed.DELETE)
        {
            timeline.deleteSelection();
            refreshLevel();
        }
        if (FlxG.keys.justPressed.UP || FlxG.keys.justPressed.DOWN)
        {
            var laneDelta:Int = FlxG.keys.justPressed.UP ? -1 : 1;
            for (event in timeline.selectedEvents)
                editorUI.timeline.moveEventToLane(event, laneDelta);
            saveLaneOverrides();
        }
    }

    function setActiveLayer(layer:String):Void
    {
        activeLayer = layer;
        timeline.select(null);
        refreshTimeline();
    }

    function setCollisionVisibility(visible:Bool):Void
        collisionOverlay.visible = visible;

    function createEventAtCursor():Void
    {
        var params:Dynamic = ActorManager.defaultParams(DEFAULT_EVENT_TYPE);
        var event:TimelineEvent = {
            time: snapTime(cursorMusicTime),
            object: DEFAULT_EVENT_TYPE,
            layer: activeLayer,
            id: nextEventIdValue(),
            lead: 750,
            params: params,
        };
        timeline.events.push(event);
        timeline.select(event);
        refreshLevel();
    }

    function addEvents(events:Array<TimelineEvent>):Void
    {
        if (events.length == 0)
            return;
        refreshLevel();
    }

    function refreshLevel():Void
    {
        levelData.events = timeline.events;
        saveLaneOverrides();
        runtime.load(levelData);
        runtime.update(cursorMusicTime);
        refreshTimeline();
    }

    function refreshTimeline():Void
    {
        var laneOverrides:Array<Null<Int>> = levelData.editorMeta == null ? null : levelData.editorMeta.eventLanes;
        editorUI.timeline.setLayerEvents(levelData.events, activeLayer, laneOverrides);
        editorUI.timeline.setSelected(timeline.selectedEvents);
        editorUI.timeline.cursorMusicTime = cursorMusicTime;
    }

    function saveLaneOverrides():Void
    {
        if (levelData.editorMeta == null)
            levelData.editorMeta = Level.emptyEditorMetadata();
        levelData.editorMeta.eventLanes = editorUI.timeline.getLaneOverridesFor(timeline.events);
    }

    function seekBy(delta:Float):Void
        setCursorTime(cursorMusicTime + delta);

    function setCursorTime(time:Float):Void
    {
        cursorMusicTime = Math.max(0, time);
        editorUI.timeline.cursorMusicTime = cursorMusicTime;
        Conductor.songPosition = cursorMusicTime;
    }

    inline function snapTime(time:Float):Float
    {
        var step:Float = Conductor.stepCrochet;
        return step <= 0 ? time : Math.round(time / step) * step;
    }

    function nextEventIdValue():String
    {
        var candidate:String;
        do
        {
            candidate = 'editor_actor_${nextEventId++}';
        }
        while (hasEventId(candidate));
        return candidate;
    }

    function hasEventId(id:String):Bool
    {
        for (event in levelData.events)
            if (event.id == id)
                return true;
        return false;
    }
}
