package editor.ui;

import core.managers.ActorManager;
import core.managers.ActorManager.EventCategory;
import flixel.util.FlxSpriteUtil;
import core.managers.Timeline.TimelineEvent;
import core.Conductor;
import flixel.FlxCamera;
import flixel.util.FlxColor;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup;

class EditorTimelinePanel extends FlxTypedSpriteGroup<FlxSprite>
{
    public var pixelsPerMs:Float = 0.2;
    public var cursorMusicTime:Float = 0;
    public var activeLayer(default, null):Null<String>;

    static inline var MAX_TICKS:Int = 64;
    static inline var LANES_TOP:Float = 48;
    static inline var LANE_HEIGHT:Float = 36;
    static inline var VISIBLE_LANES:Int = 5;
    static inline var EVENT_LABEL_MS:Float = 300;

    var ticks:Array<FlxSprite> = [];
    var eventSprites:Array<EditorTimelineEvent> = [];
    var sortedEventSprites:Array<EditorTimelineEvent> = [];
    var prefixMaxEventEnd:Array<Float> = [];
    var visibleEventSprites:Array<EditorTimelineEvent> = [];
    var sourceEvents:Array<TimelineEvent> = [];
    var eventLanes:Array<Null<Int>> = [];
    var laneOffset:Int = 0;
    var staticMemberCount:Int = 0;
    var lastLayoutCursorTime:Null<Float>;
    var layoutDirty:Bool = true;
    var lastCycleKey:String = "";
    var cycleIndex:Int = -1;

    public function new()
    {
        super();

        var bg:FlxSprite = new FlxSprite();
        bg.makeGraphic(FlxG.width, 256, 0xFF4C1A5A);
        FlxSpriteUtil.drawRect(bg, 0, 0, bg.width, 32, 0xFFA35CB7);
        bg.updateHitbox();
        add(bg);
        createTimelineTicks();
        y = FlxG.height - height;
        bg.alpha = 0.6;

        var cursor:EditorTimelineCursor = new EditorTimelineCursor();
        cursor.y -= 16;
        cursor.screenCenter(X);
        add(cursor);
        staticMemberCount = members.length;
    }

    public function setCamera(camera:FlxCamera):Void
        cameras = [camera];

    public function destroyEventSprites():Void
    {
        for (s in eventSprites)
        {
            setEventDisplayed(s, false);
            destroyBars(s);
        }
        eventSprites = [];
        sortedEventSprites = [];
        prefixMaxEventEnd = [];
        visibleEventSprites = [];
        layoutDirty = true;
    }

    public function eventAt(mouseX:Float, mouseY:Float):Null<TimelineEvent>
    {
        if (mouseY < y + LANES_TOP || mouseY >= y + LANES_TOP + VISIBLE_LANES * LANE_HEIGHT)
            return null;

        var candidates:Array<EditorTimelineEvent> = [];
        for (visual in eventSprites)
        {
            var visibleLane:Int = visual.lane - laneOffset;
            if (visibleLane < 0 || visibleLane >= VISIBLE_LANES)
                continue;

            var event:TimelineEvent = visual.event;
            var instant:Bool = event.object == "send_event" || event.object == "kill_actor";
            var left:Float = timeToX(instant ? event.time : startOf(event));
            var right:Float = timeToX(instant ? event.time + EVENT_LABEL_MS : endOf(event));
            var hitsBar:Bool = mouseX >= left - 4 && mouseX <= Math.max(right, left + 24) + 4;
            var hitsLabel:Bool = visual.nameLabel.visible
                && mouseX >= visual.nameLabel.x - 2
                && mouseX <= visual.nameLabel.x + visual.nameLabel.width + 2
                && mouseY >= visual.nameLabel.y
                && mouseY <= visual.nameLabel.y + visual.nameLabel.height;
            if (hitsBar || hitsLabel)
                candidates.push(visual);
        }

        if (candidates.length == 0)
            return null;

        candidates.sort((first, second) -> first.sourceIndex - second.sourceIndex);
        var key:String = [for (candidate in candidates) candidate.sourceIndex].join(",");
        if (key == lastCycleKey)
            cycleIndex = (cycleIndex + 1) % candidates.length;
        else
        {
            lastCycleKey = key;
            cycleIndex = 0;
        }
        return candidates[cycleIndex].event;
    }

    public function setEvents(events:Array<TimelineEvent>, ?laneOverrides:Array<Null<Int>>):Void
        setTimelineEvents(events, null, laneOverrides, null);

    public function setLayerEvents(events:Array<TimelineEvent>, layer:String, laneOverrides:Array<Null<Int>>):Void
        setTimelineEvents(events, layer, laneOverrides, null);

    public function setObjectEvents(events:Array<TimelineEvent>, layer:String, laneOverrides:Array<Null<Int>>, visibleEvents:Array<TimelineEvent>):Void
        setTimelineEvents(events, layer, laneOverrides, visibleEvents);

    function setTimelineEvents(events:Array<TimelineEvent>, layer:Null<String>, laneOverrides:Array<Null<Int>>, visibleEvents:Null<Array<TimelineEvent>>):Void
    {
        destroyEventSprites();
        laneOffset = 0;
        activeLayer = layer;
        sourceEvents = events.copy();
        eventLanes = [];
        lastCycleKey = "";
        cycleIndex = -1;

        for (i in 0...events.length)
        {
            var lane:Null<Int> = laneOverrides != null && i < laneOverrides.length ? laneOverrides[i] : null;
            eventLanes.push(lane);
            var event:TimelineEvent = events[i];
            var matchesLayer:Bool = visibleEvents != null || layer == null || eventLayer(event) == layer;
            var isVisible:Bool = visibleEvents == null || visibleEvents.indexOf(event) >= 0;
            if (matchesLayer && isVisible)
                addEvent(event, false, lane, i);
        }

        relayout();
        for (visual in eventSprites)
            if (visual.laneIsManual)
                ensureLaneVisible(visual.lane);
    }

    public function addEvent(e:TimelineEvent, doLayout:Bool = true, ?laneOverride:Null<Int>, ?sourceIndex:Null<Int>):Void
    {
        var s = new EditorTimelineEvent(e);
        var index:Int;
        if (sourceIndex == null)
        {
            index = sourceEvents.length;
            sourceEvents.push(e);
            eventLanes.push(laneOverride);
        }
        else
            index = sourceIndex;
        s.sourceIndex = index;
        s.drawOrder = eventSprites.length;
        if (laneOverride != null && laneOverride >= 0)
        {
            s.lane = laneOverride;
            s.laneIsManual = true;
        }
        s.setColors(colorFor(ActorManager.categoryOf(e.object)));

        for (b in [s.warn, s.attack, s.outro, s.nameLabel])
            b.cameras = cameras;

        eventSprites.push(s);
        if (index >= eventLanes.length)
            eventLanes[index] = laneOverride;

        if (doLayout)
            relayout();
    }

    public function moveEventToLane(e:TimelineEvent, delta:Int):Void
    {
        if (delta == 0)
            return;

        for (s in eventSprites)
            if (s.event == e)
            {
                var newLane = Std.int(Math.max(0, s.lane + delta));
                if (newLane == s.lane)
                    return;

                s.lane = newLane;
                s.laneIsManual = true;
                eventLanes[s.sourceIndex] = newLane;
                relayout();
                ensureLaneVisible(s.lane);
                return;
            }
    }

    public function scrollLanes(delta:Int):Void
    {
        var newOffset = Std.int(Math.max(0, laneOffset + delta));
        if (newOffset != laneOffset)
        {
            laneOffset = newOffset;
            layoutDirty = true;
        }
    }

    public function getLaneScrollOffset():Int
        return laneOffset;

    public function setLaneScrollOffset(offset:Int):Void
    {
        laneOffset = Std.int(Math.max(0, offset));
        layoutDirty = true;
    }

    public function getLaneOverrides():Array<Null<Int>>
        return [for (s in eventSprites) s.laneIsManual ? s.lane : null];

    public function getLaneOverridesFor(events:Array<TimelineEvent>):Array<Null<Int>>
    {
        var overrides:Array<Null<Int>> = [];
        for (event in events)
        {
            var sourceIndex:Int = sourceEvents.indexOf(event);
            var lane:Null<Int> = sourceIndex >= 0 && sourceIndex < eventLanes.length ? eventLanes[sourceIndex] : null;
            for (visual in eventSprites)
                if (visual.event == event)
                {
                    lane = visual.laneIsManual ? visual.lane : null;
                    break;
                }
            overrides.push(lane);
        }
        return overrides;
    }

    function ensureLaneVisible(lane:Int):Void
    {
        if (lane < laneOffset)
        {
            laneOffset = lane;
            layoutDirty = true;
        }
        else if (lane >= laneOffset + VISIBLE_LANES)
        {
            laneOffset = lane - VISIBLE_LANES + 1;
            layoutDirty = true;
        }
    }

    public function removeEvent(e:TimelineEvent):Void
    {
        for (s in eventSprites)
        {
            if (s.event == e)
            {
                setEventDisplayed(s, false);
                visibleEventSprites.remove(s);
                destroyBars(s);
                eventSprites.remove(s);
                relayout();
                return;
            }
        }
    }

    public function refreshEvent(e:TimelineEvent):Void
    {
        for (s in eventSprites)
            if (s.event == e)
            {
                s.setColors(colorFor(ActorManager.categoryOf(e.object)));
                s.refreshName();
            }
        relayout();
    }

    function destroyBars(s:EditorTimelineEvent):Void
    {
        for (b in [s.warn, s.attack, s.outro, s.nameLabel])
        {
            remove(b, true);
            b.destroy();
        }
    }

    function colorFor(c:Null<EventCategory>):FlxColor
    {
        if (c == null)
            return 0xFFF13131;

        return switch (c)
        {
            case Obstacle: 0xFFAF4FC9;
            case Map: 0xFF30C0FF;
        }
    }

    public function setSelected(events:Array<TimelineEvent>):Void
    {
        for (s in eventSprites)
            s.setSelected(events.indexOf(s.event) >= 0);
    }

    public function relayout():Void
    {
        var sorted = eventSprites.copy();
        sorted.sort((a, b) ->
        {
            var d = startOf(a.event) - startOf(b.event);
            return d < 0 ? -1 : (d > 0 ? 1 : 0);
        });
        sortedEventSprites = sorted;

        var laneEvents:Map<Int, Array<EditorTimelineEvent>> = [];
        for (s in sorted)
            if (s.laneIsManual)
            {
                var events = laneEvents.get(s.lane);
                if (events == null)
                {
                    events = [];
                    laneEvents.set(s.lane, events);
                }
                events.push(s);
            }

        for (s in sorted)
        {
            if (s.laneIsManual)
                continue;

            var lane = 0;
            while (laneHasOverlap(laneEvents.get(lane), s))
                lane++;

            s.lane = lane;
            var events = laneEvents.get(lane);
            if (events == null)
            {
                events = [];
                laneEvents.set(lane, events);
            }
            events.push(s);
        }

        prefixMaxEventEnd = [];
        var maxEnd = Math.NEGATIVE_INFINITY;
        for (s in sortedEventSprites)
        {
            maxEnd = Math.max(maxEnd, endOf(s.event));
            prefixMaxEventEnd.push(maxEnd);
        }
        layoutDirty = true;
    }

    function laneHasOverlap(events:Null<Array<EditorTimelineEvent>>, candidate:EditorTimelineEvent):Bool
    {
        if (events == null)
            return false;

        var start = startOf(candidate.event);
        var end = endOf(candidate.event);
        for (s in events)
            if (startOf(s.event) < end && endOf(s.event) > start)
                return true;
        return false;
    }

    inline function startOf(e:TimelineEvent):Float
        return e.time - (e.lead == null ? 0 : e.lead);

    inline function eventLayer(e:TimelineEvent):String
        return e.layer == "background" ? "background" : "gameplay";

    inline function endOf(e:TimelineEvent):Float
        return e.time + (e.object == "send_event" || e.object == "kill_actor" ? EVENT_LABEL_MS : param(e, "duration") + param(e, "outro"));

    override function update(elapsed:Float):Void
    {
        super.update(elapsed);
        if (layoutDirty || lastLayoutCursorTime != cursorMusicTime)
        {
            updateTicks();
            updateEvents();
            lastLayoutCursorTime = cursorMusicTime;
            layoutDirty = false;
        }
    }

    inline function createTimelineTicks():Void
        for (i in 0...MAX_TICKS)
        {
            var tick = new FlxSprite();
            tick.makeGraphic(3, 1, FlxColor.WHITE);
            tick.visible = false;
            tick.origin.set(1, 0);
            add(tick);
            ticks.push(tick);
        }

    function updateEvents():Void
    {
        var previousVisible = visibleEventSprites;
        for (s in previousVisible)
            s.inView = false;

        var leftTime = xToTime(0);
        var rightTime = xToTime(FlxG.width);
        var low = 0;
        var high = sortedEventSprites.length;
        while (low < high)
        {
            var mid = (low + high) >> 1;
            if (startOf(sortedEventSprites[mid].event) <= rightTime)
                low = mid + 1;
            else
                high = mid;
        }

        var currentVisible:Array<EditorTimelineEvent> = [];
        var i = low - 1;
        while (i >= 0 && prefixMaxEventEnd[i] >= leftTime)
        {
            var s = sortedEventSprites[i];
            var e = s.event;
            var visibleLane = s.lane - laneOffset;
            if (visibleLane >= 0 && visibleLane < VISIBLE_LANES && endOf(e) >= leftTime)
            {
                s.inView = true;
                currentVisible.push(s);
            }

            i--;
        }

        currentVisible.sort((a, b) -> a.drawOrder - b.drawOrder);
        for (s in currentVisible)
        {
            setEventDisplayed(s, true);
            updateEventSprite(s);
        }
        for (s in previousVisible)
            if (!s.inView)
            {
                hideEvent(s);
                setEventDisplayed(s, false);
            }
        var memberIndex = staticMemberCount;
        for (s in currentVisible)
            for (b in [s.warn, s.attack, s.outro, s.nameLabel])
                members[memberIndex++] = b;
        visibleEventSprites = currentVisible;
    }

    function updateEventSprite(s:EditorTimelineEvent):Void
    {
        var e = s.event;
        var lead:Float = e.lead == null ? 0 : e.lead;
        var duration = param(e, "duration");
        var outro = param(e, "outro");
        var isInstant = e.object == "send_event" || e.object == "kill_actor";
        var visibleLane = s.lane - laneOffset;
        var barY = this.y + LANES_TOP + visibleLane * LANE_HEIGHT;

        placeBar(s.warn, e.time - lead, lead, barY);
        placeBar(s.attack, e.time, duration, barY, 6);
        placeBar(s.outro, e.time + duration, outro, barY);

        var startX = timeToX(e.time - lead);
        var totalWidth = isInstant ? EVENT_LABEL_MS * pixelsPerMs : (lead + duration + outro) * pixelsPerMs;
        var labelFits = totalWidth >= s.naturalNameWidth;
        s.nameLabel.fieldWidth = isInstant || labelFits ? s.naturalNameWidth : totalWidth;
        s.nameLabel.wordWrap = false;
        s.nameLabel.visible = (isInstant || totalWidth > 0) && startX + totalWidth >= 0 && startX <= FlxG.width;
        s.nameLabel.x = isInstant ? startX + 8 : (labelFits ? startX + (totalWidth - s.naturalNameWidth) * 0.5 : startX);
        s.nameLabel.y = barY + (32 - s.nameLabel.height) * 0.5;
    }

    function setEventDisplayed(s:EditorTimelineEvent, displayed:Bool):Void
    {
        if (s.displayed == displayed)
            return;

        if (displayed)
            s.addTo(this);
        else
            for (b in [s.warn, s.attack, s.outro, s.nameLabel])
                remove(b, true);

        s.displayed = displayed;
    }

    function hideEvent(s:EditorTimelineEvent):Void
    {
        s.warn.visible = false;
        s.attack.visible = false;
        s.outro.visible = false;
        s.nameLabel.visible = false;
    }

    function placeBar(bar:FlxSprite, startMs:Float, lenMs:Float, barY:Float, minPx:Float = 0)
    {
        var x = timeToX(startMs);
        var w = Math.max(minPx, lenMs * pixelsPerMs);

        bar.visible = w > 0 && x + w >= 0 && x <= FlxG.width;
        bar.x = x;
        bar.y = barY;
        bar.scale.set(w, 1);
    }

    inline function param(e:TimelineEvent, name:String):Float
    {
        if (e.params == null)
            return 0;
        var v:Dynamic = Reflect.field(e.params, name);
        return v == null ? 0 : v;
    }

    function updateTicks():Void
    {
        var beatMs = Conductor.crochet;
        if (beatMs <= 0)
            beatMs = 600;
        var firstBeat = Math.floor(xToTime(0) / beatMs);

        for (i in 0...ticks.length)
        {
            var beat = firstBeat + i;
            var tick = ticks[i];
            var x = timeToX(beat * beatMs);

            tick.visible = beat >= 0 && x >= -2 && x <= FlxG.width;
            tick.x = x - 1;
            tick.y = this.y;
            tick.setGraphicSize(3, (beat % 4 == 0) ? 32 : 16);
            tick.color = (beat % 4 == 0) ? FlxColor.CYAN : FlxColor.WHITE;
        }
    }

    public function timeToX(t:Float):Float
        return FlxG.width * 0.5 + (t - cursorMusicTime) * pixelsPerMs;

    public function xToTime(px:Float):Float
        return cursorMusicTime + (px - FlxG.width * 0.5) / pixelsPerMs;

    override public function destroy():Void
    {
        destroyEventSprites();
        super.destroy();
    }
}

class EditorTimelineCursor extends FlxSprite
{
    public function new()
    {
        super();
        makeGraphic(48, 256 + 48, FlxColor.TRANSPARENT);
        updateHitbox();
        FlxSpriteUtil.drawLine(this, width * 0.5, 48, width * 0.5, height, {
            thickness: 2,
            color: FlxColor.WHITE,
        });
        FlxSpriteUtil.drawCircle(this, width * 0.5, width * 0.5, width * 0.5, 0xFFDF66B6);
    }
}
