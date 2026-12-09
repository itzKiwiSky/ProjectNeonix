package editor;

import core.managers.Timeline.TimelineEvent;
import haxe.Json;

class EditorTimeline
{
    public var events(default, null):Array<TimelineEvent> = [];
    public var selectedEvents(default, null):Array<TimelineEvent> = [];

    var clipboard:Array<TimelineEvent> = [];
    var nextGeneratedId:Int = 1;

    public function new() {}

    public function setEvents(value:Array<TimelineEvent>):Void
    {
        events = value;
        selectedEvents = [];
        clipboard = [];
    }

    public function select(event:Null<TimelineEvent>, additive:Bool = false):Void
    {
        if (!additive)
        {
            selectedEvents = event == null ? [] : [event];
            return;
        }

        if (event == null)
            return;
        if (selectedEvents.remove(event))
            return;
        selectedEvents.push(event);
    }

    public function copySelection():Void
    {
        clipboard = [for (event in selectedEvents) cloneEvent(event)];
    }

    public function pasteAt(cursorTime:Float, exact:Bool = false):Array<TimelineEvent>
    {
        if (clipboard.length == 0)
            return [];

        var earliestTime:Float = clipboard[0].time;
        for (event in clipboard)
            earliestTime = Math.min(earliestTime, event.time);

        var offset:Float = exact ? 0 : cursorTime - earliestTime;
        var copies:Array<TimelineEvent> = [for (event in clipboard) cloneEvent(event)];
        remapCopiedEventIds(copies);

        for (event in copies)
        {
            event.time += offset;
            events.push(event);
        }
        selectedEvents = copies.copy();
        return copies;
    }

    public function duplicateSelection():Array<TimelineEvent>
    {
        if (selectedEvents.length == 0)
            return [];

        var copies:Array<TimelineEvent> = [for (event in selectedEvents) cloneEvent(event)];
        remapCopiedEventIds(copies);
        for (event in copies)
            events.push(event);
        selectedEvents = copies.copy();
        return copies;
    }

    public function moveSelectionTo(time:Float):Void
    {
        if (selectedEvents.length == 0)
            return;

        var offset:Float = time - selectedEvents[0].time;
        for (event in selectedEvents)
            event.time += offset;
    }

    public function deleteSelection():Array<TimelineEvent>
    {
        var deleted:Array<TimelineEvent> = selectedEvents.copy();
        for (event in deleted)
            events.remove(event);
        selectedEvents = [];
        return deleted;
    }

    public function endTime():Float
    {
        var end:Float = 0;
        for (event in events)
        {
            var duration:Float = getParamNumber(event, "duration", 0);
            var outro:Float = getParamNumber(event, "outro", 0);
            end = Math.max(end, event.time + duration + outro);
        }
        return end;
    }

    static function cloneEvent(event:TimelineEvent):TimelineEvent
        return cast Json.parse(Json.stringify(event));

    function remapCopiedEventIds(copies:Array<TimelineEvent>):Void
    {
        var idMap:Map<String, String> = [];
        for (event in copies)
        {
            if (event.id == null || event.id == "")
                continue;
            var originalId:String = event.id;
            var newId:String = nextUniqueId();
            idMap.set(originalId, newId);
            event.id = newId;
        }

        for (event in copies)
        {
            if (event.params == null)
                continue;
            var target:Dynamic = Reflect.field(event.params, "target");
            if (Std.isOfType(target, String) && idMap.exists(target))
                Reflect.setField(event.params, "target", idMap.get(target));
        }
    }

    function nextUniqueId():String
    {
        var candidate:String;
        do
        {
            candidate = 'editor_actor_${nextGeneratedId++}';
        }
        while (hasEventId(candidate));
        return candidate;
    }

    function hasEventId(id:String):Bool
    {
        for (event in events)
            if (event.id == id)
                return true;
        return false;
    }

    static function getParamNumber(event:TimelineEvent, key:String, fallback:Float):Float
    {
        var value:Dynamic = event.params == null ? null : Reflect.field(event.params, key);
        if (Std.isOfType(value, Int) || Std.isOfType(value, Float))
            return value;
        return fallback;
    }
}
