package editor;

import core.managers.ActorManager;
import core.managers.ActorManager.EventCategory;
import flixel.util.FlxSpriteUtil;
import core.managers.Timeline.TimelineEvent;
import core.Conductor;
import flixel.util.FlxColor;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup;

class EditorTimeline extends FlxTypedSpriteGroup<FlxSprite>
{
    public var pixelsPerMs:Float = 0.2;
    public var cursorMusicTime:Float = 0;
    
    static inline var MAX_TICKS:Int = 64;
    static inline var LANES_TOP:Float = 48; // onde começam as linhas, abaixo dos traços
    static inline var LANE_HEIGHT:Float = 36; // 32 da barra + 4 de espaço
    static inline var VISIBLE_LANES:Int = 5; // (256 - 48) / 36
    static inline var EVENT_LABEL_MS:Float = 300;
    
    var ticks:Array<FlxSprite> = [];
    var eventSprites:Array<EditorTimelineEvent> = [];
    var eventTimeOffsets:Map<TimelineEvent, Float> = [];
    var sortedEventSprites:Array<EditorTimelineEvent> = [];
    var prefixMaxEventEnd:Array<Float> = [];
    var visibleEventSprites:Array<EditorTimelineEvent> = [];
    var laneOffset:Int = 0;
    var staticMemberCount:Int = 0;
    var lastLayoutCursorTime:Null<Float>;
    var layoutDirty:Bool = true;
    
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
    
    public function destroyEventSprites()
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
        var i = eventSprites.length - 1;
        while (i >= 0)
        {
            var s = eventSprites[i];
            var visibleLane = s.lane - laneOffset;
            if (visibleLane >= 0 && visibleLane < VISIBLE_LANES)
            {
                var barY = this.y + LANES_TOP + visibleLane * LANE_HEIGHT;
                if (mouseY >= barY && mouseY <= barY + 32)
                {
                    var e = s.event;
                    var lead:Float = eventLead(e);
                    var duration:Float = eventDuration(e);
                    var outro:Float = eventOutro(e);
                    var isInstant = e.object == "send_event" || e.object == "kill_actor";

                    var eventTime:Float = displayTime(e);
                    var hitMin = timeToX(isInstant ? eventTime : eventTime - lead);
                    var hitMax = timeToX(isInstant ? eventTime + EVENT_LABEL_MS : eventTime + duration + outro);
                    if (mouseX >= hitMin - 4 && mouseX <= hitMax + 4)
                        return e;

                    if (s.nameLabel.visible)
                    {
                        var labelX = s.nameLabel.x;
                        var labelWidth = s.nameLabel.width;
                        if (mouseX >= labelX - 2 && mouseX <= labelX + labelWidth + 2
                            && mouseY >= s.nameLabel.y && mouseY <= s.nameLabel.y + s.nameLabel.height)
                            return e;
                    }
                }
            }
            i--;
        }
        return null;
    }
    
    // recria todas as barras a partir de uma lista de eventos
    public function setEvents(events:Array<TimelineEvent>, ?laneOverrides:Array<Null<Int>>)
    {
        destroyEventSprites();
        eventTimeOffsets = [];
        laneOffset = 0;
        
        var addedEvents:Array<TimelineEvent> = [];
        for (i in 0...events.length)
        {
            if (addedEvents.indexOf(events[i]) >= 0)
                continue;
            addedEvents.push(events[i]);
            var lane:Null<Int> = laneOverrides != null && i < laneOverrides.length ? laneOverrides[i] : null;
            addEvent(events[i], false, lane);
        }
        
        relayout();
    }

    public function setEventTimeOffsets(offsets:Map<TimelineEvent, Float>)
    {
        eventTimeOffsets = offsets == null ? [] : offsets;
        relayout();
    }
    
    public function addEvent(e:TimelineEvent, doLayout:Bool = true, ?laneOverride:Null<Int>)
    {
        for (sprite in eventSprites)
            if (sprite.event == e)
                return;

        var s = new EditorTimelineEvent(e);
        s.drawOrder = eventSprites.length;
        if (laneOverride != null && laneOverride >= 0)
        {
            s.lane = laneOverride;
            s.laneIsManual = true;
        }
        s.setColors(colorFor(ActorManager.categoryOf(e.object)));
        
        // As barras só entram no grupo gráfico quando estiverem visíveis.
        for (b in [s.warn, s.attack, s.outro, s.nameLabel])
            b.cameras = cameras;
            
        eventSprites.push(s);
        
        if (doLayout)
            relayout();
    }
    
    public function moveEventToLane(e:TimelineEvent, delta:Int)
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
                relayout();
                ensureLaneVisible(s.lane);
                return;
            }
    }
    
    public function scrollLanes(delta:Int)
    {
        var newOffset = Std.int(Math.max(0, laneOffset + delta));
        if (newOffset != laneOffset)
        {
            laneOffset = newOffset;
            layoutDirty = true;
        }
    }
        
    public function getLaneOverrides():Array<Null<Int>>
        return [for (s in eventSprites) s.laneIsManual ? s.lane : null];
        
    function ensureLaneVisible(lane:Int)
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
    
    public function removeEvent(e:TimelineEvent)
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
    
    public function refreshEvent(e:TimelineEvent)
    {
        for (s in eventSprites)
            if (s.event == e)
            {
                s.setColors(colorFor(ActorManager.categoryOf(e.object)));
                s.refreshName();
            }
        relayout();
    }
    
    function destroyBars(s:EditorTimelineEvent)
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
            return 0xFFF13131; // o jogo não reconhece esse object, tem algo errado no JSON
            
        return switch (c)
        {
            case Obstacle: 0xFFAF4FC9;
            case Map: 0xFF30C0FF;
        }
    }
    
    public function setSelected(events:Array<TimelineEvent>)
    {
        for (s in eventSprites)
            s.setSelected(events.indexOf(s.event) >= 0);
    }
    
    // distribui os eventos em linhas para que nenhum fique em cima de outro
    // chame de novo se algum evento mudar de tempo, lead, duration ou outro
    public function relayout()
    {
        var sorted = eventSprites.copy();
        sorted.sort((a, b) ->
        {
            var d = startOf(a.event) - startOf(b.event);
            if (d != 0)
                return d < 0 ? -1 : 1;
            return a.drawOrder - b.drawOrder;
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

        var autoEvents = [for (s in sorted) if (!s.laneIsManual) s];
        autoEvents.sort((a, b) -> a.drawOrder - b.drawOrder);
        for (s in autoEvents)
        {
            var lane = s.lane;
            if (lane < 0 || laneHasOverlap(laneEvents.get(lane), s))
            {
                lane = 0;
                while (laneHasOverlap(laneEvents.get(lane), s))
                    lane++;
            }
                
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
        return displayTime(e) - eventLead(e);
        
    inline function endOf(e:TimelineEvent):Float
        return displayTime(e) + (e.object == "send_event" || e.object == "kill_actor" ? EVENT_LABEL_MS : eventDuration(e) + eventOutro(e));

    inline function displayTime(e:TimelineEvent):Float
        return e.time + (eventTimeOffsets.get(e) ?? 0);
        
    override function update(elapsed:Float)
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
        
    function updateEvents()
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

    function updateEventSprite(s:EditorTimelineEvent)
    {
        var e = s.event;
        var lead:Float = eventLead(e);
        var duration:Float = eventDuration(e);
        var outro:Float = eventOutro(e);
        var isInstant = e.object == "send_event" || e.object == "kill_actor";
        var visibleLane = s.lane - laneOffset;
        var barY = this.y + LANES_TOP + visibleLane * LANE_HEIGHT;
        var eventTime:Float = displayTime(e);

        placeBar(s.warn, eventTime - lead, lead, barY);
        placeBar(s.attack, eventTime, duration, barY, 6);
        placeBar(s.outro, eventTime + duration, outro, barY);

        var startX = timeToX(eventTime - lead);
        var totalWidth = isInstant ? EVENT_LABEL_MS * pixelsPerMs : (lead + duration + outro) * pixelsPerMs;
        var labelFits = totalWidth >= s.naturalNameWidth;
        s.nameLabel.fieldWidth = isInstant || labelFits ? s.naturalNameWidth : totalWidth;
        s.nameLabel.wordWrap = false;
        s.nameLabel.visible = (isInstant || totalWidth > 0) && startX + totalWidth >= 0 && startX <= FlxG.width;
        s.nameLabel.x = isInstant ? startX + 8 : (labelFits ? startX + (totalWidth - s.naturalNameWidth) * 0.5 : startX);
        s.nameLabel.y = barY + (32 - s.nameLabel.height) * 0.5;
    }

    function setEventDisplayed(s:EditorTimelineEvent, displayed:Bool)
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

    function hideEvent(s:EditorTimelineEvent)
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

    function eventDuration(e:TimelineEvent):Float
    {
        if (e.object != "actor_group" || e.params == null)
            return actorParam(e, "duration");

        var children:Dynamic = Reflect.field(e.params, "children");
        if (!Std.isOfType(children, Array))
            return 0;

        var end:Float = 0;
        for (child in (cast children:Array<TimelineEvent>))
            end = Math.max(end, child.time + eventDuration(child) + eventOutro(child));
        return end;
    }

    function eventLead(e:TimelineEvent):Float
    {
        if (e.object != "actor_group" || e.params == null)
            return e.lead ?? 0;

        var children:Dynamic = Reflect.field(e.params, "children");
        if (!Std.isOfType(children, Array))
            return e.lead ?? 0;

        var start:Float = 0;
        for (child in (cast children:Array<TimelineEvent>))
            start = Math.min(start, child.time - eventLead(child));
        return Math.max(e.lead ?? 0, -start);
    }

    function eventOutro(e:TimelineEvent):Float
        return e.object == "actor_group" ? 0 : actorParam(e, "outro");

    function actorParam(e:TimelineEvent, key:String):Float
    {
        if (e.params != null)
        {
            var value:Dynamic = Reflect.field(e.params, key);
            if (Std.isOfType(value, Int) || Std.isOfType(value, Float))
                return value;
        }

        for (field in ActorManager.fieldsOf(e.object))
            if (field.key == key)
            {
                var defaultValue:Dynamic = field.defaultValue;
                if (Std.isOfType(defaultValue, Int) || Std.isOfType(defaultValue, Float))
                    return defaultValue;
            }
        return 0;
    }
    
    function updateTicks():Void
    {
        var beatMs = Conductor.crochet;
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
