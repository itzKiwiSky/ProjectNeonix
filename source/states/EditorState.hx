package states;

import core.MusicSyncedState;
import core.Conductor;
import core.LevelRuntime;
import core.level.Level;
import core.level.Level.LevelData;
import core.managers.ActorManager;
import core.managers.ActorManager.EventCategory;
import core.managers.ActorManager.FieldDef;
import core.managers.ActorManager.FieldTarget;
import core.managers.Timeline.TimelineEvent;
import editor.EditorCollisionOverlay;
import editor.EditorTimeline;
import editor.ui.EditorUI;
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.util.FlxColor;
import ui.GameUIInputText;

typedef EditorTimelineViewSnapshot =
{
    var cursorMusicTime:Float;
    var activeLayer:String;
    var selectedEvents:Array<TimelineEvent>;
    var laneOffset:Int;
}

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
    var editingEvent:Null<TimelineEvent>;
    var savedTimelineView:Null<EditorTimelineViewSnapshot>;
    var lastTimelineClickEvent:Null<TimelineEvent>;
    var lastTimelineClickAge:Float = 1;
    var lastTimelineClickX:Float = 0;
    var lastTimelineClickY:Float = 0;

    static var nextEventId:Int = 1;
    static inline var DEFAULT_EVENT_TYPE:String = "shape";
    static inline var DOUBLE_CLICK_SECONDS:Float = 0.35;
    static inline var DOUBLE_CLICK_DISTANCE:Float = 8;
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

        editorUI = new EditorUI(setActiveLayer, setCollisionVisibility, setObjectField, changeObjectType);
        editorUI.setCamera(hudCamera);
        add(editorUI);

        runtime.load(levelData);
        refreshTimeline();
        Conductor.changeBPM(levelData.meta.bpm);
        setCursorTime(0);
    }

    override function update(elapsed:Float):Void
    {
        lastTimelineClickAge += elapsed;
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
        var overInspector:Bool = editorUI.objectInspector.containsScreenPoint(mouse.x, mouse.y);
        var typing:Bool = GameUIInputText.focusOn != null;

        if (editingEvent != null && FlxG.keys.justPressed.ESCAPE)
        {
            exitObjectEdit();
            return;
        }

        if (overTimeline && FlxG.mouse.wheel != 0 && FlxG.keys.pressed.SHIFT)
            editorUI.timeline.scrollLanes(-FlxG.mouse.wheel);
        else if (!overTimeline && !overInspector && FlxG.mouse.wheel != 0)
            seekBy(FlxG.mouse.wheel * NORMAL_SEEK_SPEED);

        if (!typing)
        {
            var direction:Int = (FlxG.keys.pressed.RIGHT ? 1 : 0) - (FlxG.keys.pressed.LEFT ? 1 : 0);
            if (direction != 0)
            {
                var speed:Float = FlxG.keys.pressed.SHIFT ? FAST_SEEK_SPEED : (FlxG.keys.pressed.CONTROL ? FINE_SEEK_SPEED : NORMAL_SEEK_SPEED);
                seekBy(direction * speed * elapsed);
            }

            if (FlxG.keys.justPressed.HOME)
                setCursorTime(0);
            if (FlxG.keys.justPressed.END)
                setCursorTime(editingEvent == null ? timeline.endTime() : eventsEndTime(relatedEvents(editingEvent)));
        }

        if (FlxG.mouse.justPressed && overTimeline)
        {
            var isDoubleClick:Bool = lastTimelineClickEvent != null
                && lastTimelineClickAge <= DOUBLE_CLICK_SECONDS
                && Math.abs(mouse.x - lastTimelineClickX) <= DOUBLE_CLICK_DISTANCE
                && Math.abs(mouse.y - lastTimelineClickY) <= DOUBLE_CLICK_DISTANCE;
            var hit:Null<TimelineEvent> = isDoubleClick ? lastTimelineClickEvent : editorUI.timeline.eventAt(mouse.x, mouse.y);
            if (isDoubleClick && editingEvent == null && hit != null && enterObjectEdit(hit))
            {
                lastTimelineClickEvent = null;
                lastTimelineClickAge = 1;
                return;
            }

            if (FlxG.keys.pressed.CONTROL && hit != null)
                timeline.select(hit, true);
            else
                timeline.select(hit);
            editorUI.timeline.setSelected(timeline.selectedEvents);
            lastTimelineClickEvent = hit;
            lastTimelineClickAge = 0;
            lastTimelineClickX = mouse.x;
            lastTimelineClickY = mouse.y;
        }

        if (!typing)
        {
            if (FlxG.keys.justPressed.N && editingEvent == null)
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
                var deletesEditingEvent:Bool = editingEvent != null && timeline.selectedEvents.indexOf(editingEvent) >= 0;
                timeline.deleteSelection();
                if (deletesEditingEvent)
                    exitObjectEdit();
                else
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
    }

    function setActiveLayer(layer:String):Void
    {
        if (editingEvent != null && layer != eventLayer(editingEvent))
            return;

        activeLayer = layer;
        if (editingEvent == null)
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

    function enterObjectEdit(event:TimelineEvent):Bool
    {
        if (ActorManager.categoryOf(event.object) != EventCategory.Obstacle)
            return false;

        savedTimelineView = {
            cursorMusicTime: cursorMusicTime,
            activeLayer: activeLayer,
            selectedEvents: timeline.selectedEvents.copy(),
            laneOffset: editorUI.timeline.getLaneScrollOffset(),
        };
        editingEvent = event;
        activeLayer = eventLayer(event);
        editorUI.layerTabs.active = false;
        editorUI.layerTabs.selectLayer(activeLayer);
        timeline.select(event);
        setCursorTime(event.time);
        editorUI.objectInspector.setEvent(event);
        refreshLevel();
        editorUI.timeline.setLaneScrollOffset(0);
        return true;
    }

    function exitObjectEdit():Void
    {
        if (editingEvent == null)
            return;

        var previous:Null<EditorTimelineViewSnapshot> = savedTimelineView;
        editingEvent = null;
        savedTimelineView = null;
        editorUI.objectInspector.setEvent(null);
        editorUI.layerTabs.active = true;

        if (previous != null)
        {
            activeLayer = previous.activeLayer;
            editorUI.layerTabs.selectLayer(previous.activeLayer);
            timeline.select(null);
            for (event in previous.selectedEvents)
                if (timeline.events.indexOf(event) >= 0)
                    timeline.select(event, true);
            cursorMusicTime = previous.cursorMusicTime;
            Conductor.songPosition = cursorMusicTime;
        }

        refreshLevel();
        if (previous != null)
            editorUI.timeline.setLaneScrollOffset(previous.laneOffset);
    }

    function setObjectField(event:TimelineEvent, field:FieldDef, value:Dynamic):Void
    {
        if (editingEvent != event)
            return;

        var holder:Dynamic = field.target == FieldTarget.Root ? event : event.params;
        if (holder == null && field.target != FieldTarget.Root)
        {
            holder = {};
            event.params = holder;
        }
        var oldValue:Dynamic = Reflect.field(holder, field.key);
        Reflect.setField(holder, field.key, value);
        if (field.target == FieldTarget.Root && field.key == "id" && Std.isOfType(oldValue, String) && oldValue != "" && Std.isOfType(value, String) && value != "")
            for (targetEvent in timeline.events)
                if (targetEvent.params != null && Reflect.field(targetEvent.params, "target") == oldValue)
                    Reflect.setField(targetEvent.params, "target", value);
        refreshLevel();
    }

    function changeObjectType(event:TimelineEvent, newType:String):Void
    {
        if (editingEvent != event || ActorManager.namesOf(EventCategory.Obstacle).indexOf(newType) < 0)
            return;

        var oldParams:Dynamic = event.params;
        var newParams:Dynamic = ActorManager.defaultParams(newType);
        if (oldParams != null)
            for (key in Reflect.fields(newParams))
                if (Reflect.hasField(oldParams, key))
                    Reflect.setField(newParams, key, Reflect.field(oldParams, key));

        event.object = newType;
        event.params = newParams;
        refreshLevel();
    }

    function relatedEvents(root:TimelineEvent):Array<TimelineEvent>
    {
        var targetIds:Map<String, Bool> = [];
        if (root.id != null && root.id != "")
            targetIds.set(root.id, true);
        collectPrefabNodeIds(root.object, targetIds);

        var related:Array<TimelineEvent> = [];
        for (event in levelData.events)
        {
            if (event == root)
            {
                related.push(event);
                continue;
            }

            var target:Dynamic = event.params == null ? null : Reflect.field(event.params, "target");
            if (Std.isOfType(target, String) && targetIds.exists(target))
                related.push(event);
        }
        return related;
    }

    function collectPrefabNodeIds(prefabId:String, targetIds:Map<String, Bool>):Void
    {
        if (levelData.prefabs == null || !Reflect.hasField(levelData.prefabs, prefabId))
            return;
        var prefab:Dynamic = Reflect.field(levelData.prefabs, prefabId);
        var root:Dynamic = prefab == null ? null : Reflect.field(prefab, "root");
        collectNodeIds(root, targetIds);
    }

    function collectNodeIds(node:Dynamic, targetIds:Map<String, Bool>):Void
    {
        if (node == null)
            return;

        var id:Dynamic = Reflect.field(node, "id");
        if (Std.isOfType(id, String) && id != "")
            targetIds.set(id, true);

        var children:Dynamic = Reflect.field(node, "children");
        if (Std.isOfType(children, Array))
            for (child in (cast children : Array<Dynamic>))
                collectNodeIds(child, targetIds);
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
        runtime.load(runtimeLevelData());
        runtime.update(cursorMusicTime);
        refreshTimeline();
    }

    function refreshTimeline():Void
    {
        var laneOverrides:Array<Null<Int>> = levelData.editorMeta == null ? null : levelData.editorMeta.eventLanes;
        if (editingEvent == null)
            editorUI.timeline.setLayerEvents(levelData.events, activeLayer, laneOverrides);
        else
            editorUI.timeline.setObjectEvents(levelData.events, activeLayer, laneOverrides, relatedEvents(editingEvent));
        editorUI.timeline.setSelected(timeline.selectedEvents);
        editorUI.timeline.cursorMusicTime = cursorMusicTime;
    }

    function runtimeLevelData():LevelData
    {
        if (editingEvent == null)
            return levelData;
        return {
            meta: levelData.meta,
            events: relatedEvents(editingEvent),
            prefabs: levelData.prefabs,
            assetRoot: levelData.assetRoot,
            editorMeta: levelData.editorMeta,
        };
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

    inline function eventLayer(event:TimelineEvent):String
        return event.layer == "background" ? "background" : "gameplay";

    static function numberParam(event:TimelineEvent, key:String):Float
    {
        var value:Dynamic = event.params == null ? null : Reflect.field(event.params, key);
        return Std.isOfType(value, Int) || Std.isOfType(value, Float) ? value : 0;
    }

    static function eventsEndTime(events:Array<TimelineEvent>):Float
    {
        var end:Float = 0;
        for (event in events)
            end = Math.max(end, event.time + numberParam(event, "duration") + numberParam(event, "outro"));
        return end;
    }
}
