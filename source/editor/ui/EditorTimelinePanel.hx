package editor.ui;

import core.Conductor;
import core.managers.ActorManager;
import core.managers.ActorManager.EventCategory;
import core.managers.Timeline.TimelineEvent;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.util.FlxSpriteUtil;

class EditorTimelinePanel extends FlxTypedSpriteGroup<FlxSprite>
{
    public var cursorMusicTime:Float = 0;
    public var pixelsPerMs:Float = 0.2;
    public var activeLayer:String = "gameplay";
    
    static inline var PANEL_HEIGHT:Float = 256;
    static inline var HEADER_HEIGHT:Float = 32;
    static inline var LANE_TOP:Float = 48;
    static inline var LANE_HEIGHT:Float = 36;
    static inline var BAR_HEIGHT:Float = 32;
    static inline var VISIBLE_LANES:Int = 5;
    static inline var MAX_TICKS:Int = 64;
    static inline var EVENT_LABEL_MS:Float = 300;
    
    var events:Array<TimelineEvent> = [];
    var eventLanes:Array<Null<Int>> = [];
    var visuals:Array<TimelineEventVisual> = [];
    var ticks:Array<FlxSprite> = [];
    var selectedEvents:Array<TimelineEvent> = [];
    var laneOffset:Int = 0;
    var layoutDirty:Bool = true;
    var lastCycleKey:String = "";
    var cycleIndex:Int = -1;
    
    public function new()
    {
        super();
        y = FlxG.height - PANEL_HEIGHT;
        
        var background:FlxSprite = new FlxSprite();
        background.makeGraphic(FlxG.width, Std.int(PANEL_HEIGHT), 0xFF211A2A);
        FlxSpriteUtil.drawRect(background, 0, 0, background.width, Std.int(HEADER_HEIGHT), 0xFF493653);
        background.alpha = 0.94;
        add(background);
        
        for (index in 0...MAX_TICKS)
        {
            var tick:FlxSprite = new FlxSprite();
            tick.makeGraphic(2, 1, FlxColor.WHITE);
            tick.visible = false;
            add(tick);
            ticks.push(tick);
        }
        
        var cursor:FlxSprite = new FlxSprite();
        cursor.makeGraphic(2, Std.int(PANEL_HEIGHT - HEADER_HEIGHT), FlxColor.WHITE);
        cursor.x = FlxG.width * 0.5;
        cursor.y = y + HEADER_HEIGHT;
        add(cursor);
    }
    
    public function setEvents(value:Array<TimelineEvent>, layer:String, laneOverrides:Array<Null<Int>>):Void
    {
        destroyVisuals();
        events = value.copy();
        activeLayer = layer;
        eventLanes = [];
        for (index in 0...events.length)
            eventLanes.push(laneOverrides != null && index < laneOverrides.length ? laneOverrides[index] : null);
        laneOffset = 0;
        
        for (index in 0...events.length)
        {
            var event:TimelineEvent = events[index];
            if (eventLayer(event) != activeLayer)
                continue;
                
            var lane:Null<Int> = index < eventLanes.length ? eventLanes[index] : null;
            visuals.push(createVisual(event, index, lane));
        }
        assignAutomaticLanes();
        for (visual in visuals)
            if (visual.manualLane)
                ensureLaneVisible(visual.lane);
        layoutDirty = true;
    }
    
    public function setSelected(value:Array<TimelineEvent>):Void
    {
        selectedEvents = value.copy();
        for (visual in visuals)
            applySelectionColor(visual);
        layoutDirty = true;
    }
    
    public function eventAt(mouseX:Float, mouseY:Float):Null<TimelineEvent>
    {
        if (mouseY < y + LANE_TOP || mouseY >= y + PANEL_HEIGHT)
            return null;
            
        var candidates:Array<TimelineEventVisual> = [];
        for (visual in visuals)
        {
            var left:Float = timeToX(startOf(visual.event));
            var right:Float = timeToX(endOf(visual.event));
            if (mouseX >= left - 4 && mouseX <= Math.max(right, left + 24) + 4)
                candidates.push(visual);
        }
        
        if (candidates.length == 0)
            return null;
            
        candidates.sort((a, b) -> a.sourceIndex - b.sourceIndex);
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
    
    public function moveEventToLane(event:TimelineEvent, delta:Int):Void
    {
        if (delta == 0)
            return;
            
        for (visual in visuals)
        {
            if (visual.event != event)
                continue;
            visual.lane = Std.int(Math.max(0, visual.lane + delta));
            visual.manualLane = true;
            eventLanes[visual.sourceIndex] = visual.lane;
            ensureLaneVisible(visual.lane);
            layoutDirty = true;
            return;
        }
    }
    
    public function scrollLanes(delta:Int):Void
    {
        var newOffset:Int = Std.int(Math.max(0, laneOffset + delta));
        if (newOffset != laneOffset)
        {
            laneOffset = newOffset;
            layoutDirty = true;
        }
    }
    
    public function getLaneOverrides(targetEvents:Array<TimelineEvent>):Array<Null<Int>>
    {
        var result:Array<Null<Int>> = [];
        for (event in targetEvents)
        {
            var sourceIndex:Int = events.indexOf(event);
            if (sourceIndex < 0 || sourceIndex >= eventLanes.length)
            {
                result.push(null);
                continue;
            }
            var lane:Null<Int> = eventLanes[sourceIndex];
            for (visual in visuals)
                if (visual.sourceIndex == sourceIndex)
                {
                    lane = visual.manualLane ? visual.lane : null;
                    break;
                }
            result.push(lane);
        }
        return result;
    }
    
    public function timeToX(time:Float):Float
        return FlxG.width * 0.5 + (time - cursorMusicTime) * pixelsPerMs;
        
    override function update(elapsed:Float):Void
    {
        super.update(elapsed);
        if (!layoutDirty)
            return;
        updateTicks();
        for (visual in visuals)
            updateVisual(visual);
        layoutDirty = false;
    }
    
    function createVisual(event:TimelineEvent, sourceIndex:Int, lane:Null<Int>):TimelineEventVisual
    {
        var visual:TimelineEventVisual = new TimelineEventVisual(event, sourceIndex, lane);
        for (bar in [visual.warning, visual.attack, visual.outro, visual.label])
        {
            bar.cameras = cameras;
            add(bar);
        }
        applySelectionColor(visual);
        return visual;
    }
    
    function assignAutomaticLanes():Void
    {
        var ordered:Array<TimelineEventVisual> = visuals.copy();
        ordered.sort((first, second) ->
        {
            var difference:Float = startOf(first.event) - startOf(second.event);
            return difference < 0 ? -1 : (difference > 0 ? 1 : first.sourceIndex - second.sourceIndex);
        });
        
        var occupied:Map<Int, Array<TimelineEventVisual>> = [];
        for (visual in ordered)
        {
            if (visual.manualLane)
            {
                reserveLane(occupied, visual);
                continue;
            }
            
            var lane:Int = 0;
            while (laneHasOverlap(occupied.get(lane), visual))
                lane++;
            visual.lane = lane;
            reserveLane(occupied, visual);
        }
    }
    
    function reserveLane(occupied:Map<Int, Array<TimelineEventVisual>>, visual:TimelineEventVisual):Void
    {
        var laneEvents:Array<TimelineEventVisual> = occupied.get(visual.lane);
        if (laneEvents == null)
        {
            laneEvents = [];
            occupied.set(visual.lane, laneEvents);
        }
        laneEvents.push(visual);
    }
    
    function laneHasOverlap(laneEvents:Null<Array<TimelineEventVisual>>, candidate:TimelineEventVisual):Bool
    {
        if (laneEvents == null)
            return false;
        for (visual in laneEvents)
            if (startOf(visual.event) < endOf(candidate.event) && endOf(visual.event) > startOf(candidate.event))
                return true;
        return false;
    }
    
    function updateVisual(visual:TimelineEventVisual):Void
    {
        var event:TimelineEvent = visual.event;
        var lead:Float = event.lead ?? 0;
        var duration:Float = param(event, "duration");
        var outro:Float = param(event, "outro");
        var barY:Float = y + LANE_TOP + (visual.lane - laneOffset) * LANE_HEIGHT;
        
        placeBar(visual.warning, event.time - lead, lead, barY);
        placeBar(visual.attack, event.time, duration, barY, 6);
        placeBar(visual.outro, event.time + duration, outro, barY);
        
        var left:Float = timeToX(startOf(event));
        var width:Float = Math.max(24, (endOf(event) - startOf(event)) * pixelsPerMs);
        visual.label.fieldWidth = width;
        visual.label.text = displayName(event);
        visual.label.x = left + 4;
        visual.label.y = barY + (BAR_HEIGHT - visual.label.height) * 0.5;
        visual.label.visible = barY >= y + LANE_TOP && barY < y + PANEL_HEIGHT && left + width >= 0 && left <= FlxG.width;
        for (bar in [visual.warning, visual.attack, visual.outro])
            bar.visible = bar.width > 0 && bar.y >= y + LANE_TOP && bar.y < y + PANEL_HEIGHT && bar.x + bar.width >= 0 && bar.x <= FlxG.width;
    }
    
    function placeBar(bar:FlxSprite, startTime:Float, duration:Float, barY:Float, minimumWidth:Float = 0):Void
    {
        var width:Float = Math.max(minimumWidth, duration * pixelsPerMs);
        bar.x = timeToX(startTime);
        bar.y = barY;
        bar.scale.set(width, 1);
        bar.updateHitbox();
    }
    
    function updateTicks():Void
    {
        var beatDuration:Float = Conductor.crochet;
        if (beatDuration <= 0)
            beatDuration = 600;
        var firstBeat:Int = Std.int(Math.floor((cursorMusicTime - FlxG.width * 0.5 / pixelsPerMs) / beatDuration));
        
        for (index in 0...ticks.length)
        {
            var beat:Int = firstBeat + index;
            var x:Float = timeToX(beat * beatDuration);
            var visible:Bool = beat >= 0 && x >= -2 && x <= FlxG.width;
            ticks[index].visible = visible;
            ticks[index].x = x;
            ticks[index].y = y;
            ticks[index].color = beat % 4 == 0 ? FlxColor.CYAN : FlxColor.WHITE;
            ticks[index].scale.y = beat % 4 == 0 ? HEADER_HEIGHT : HEADER_HEIGHT * 0.5;
        }
    }
    
    function applySelectionColor(visual:TimelineEventVisual):Void
    {
        var selected:Bool = selectedEvents.indexOf(visual.event) >= 0;
        var color:FlxColor = selected ? 0xFFFFE030 : colorFor(ActorManager.categoryOf(visual.event.object));
        visual.warning.color = color;
        visual.attack.color = color;
        visual.outro.color = color;
        visual.label.color = selected ? 0xFFFFE030 : FlxColor.WHITE;
    }
    
    function destroyVisuals():Void
    {
        for (visual in visuals)
        {
            for (sprite in [visual.warning, visual.attack, visual.outro, visual.label])
            {
                remove(sprite, true);
                sprite.destroy();
            }
        }
        visuals = [];
    }
    
    function ensureLaneVisible(lane:Int):Void
    {
        if (lane < laneOffset)
            laneOffset = lane;
        else if (lane >= laneOffset + VISIBLE_LANES)
            laneOffset = lane - VISIBLE_LANES + 1;
    }
    
    inline function eventLayer(event:TimelineEvent):String
        return event.layer == "background" ? "background" : "gameplay";
        
    inline function startOf(event:TimelineEvent):Float
        return event.time - (event.lead ?? 0);
        
    inline function endOf(event:TimelineEvent):Float
    {
        if (event.object == "send_event" || event.object == "kill_actor")
            return event.time + EVENT_LABEL_MS;
        return event.time + param(event, "duration") + param(event, "outro");
    }
    
    inline function param(event:TimelineEvent, name:String):Float
    {
        var value:Dynamic = event.params == null ? null : Reflect.field(event.params, name);
        return Std.isOfType(value, Int) || Std.isOfType(value, Float) ? value : 0;
    }
    
    static function displayName(event:TimelineEvent):String
    {
        if (event.object == "send_event" && event.params != null)
        {
            var name:Dynamic = Reflect.field(event.params, "name");
            if (Std.isOfType(name, String) && name != "")
                return name;
        }
        if (event.object == "transform_actor" && event.params != null)
        {
            var property:Dynamic = Reflect.field(event.params, "property");
            if (Std.isOfType(property, String))
                return 'transform ${property.split("_").join(" ")}';
        }
        if (event.object == "kill_actor" && event.params != null)
        {
            var target:Dynamic = Reflect.field(event.params, "target");
            if (Std.isOfType(target, String) && target != "")
                return 'kill $target';
        }
        return event.object.split("_").join(" ");
    }
    
    static function colorFor(category:Null<EventCategory>):FlxColor
    {
        if (category == null)
            return 0xFFF13131;
        return switch (category)
        {
            case Obstacle: 0xFFAF4FC9;
            case Map: 0xFF30C0FF;
        }
    }
}

private class TimelineEventVisual
{
    public var event:TimelineEvent;
    public var sourceIndex:Int;
    public var lane:Int;
    public var manualLane:Bool;
    public var warning:FlxSprite;
    public var attack:FlxSprite;
    public var outro:FlxSprite;
    public var label:FlxText;
    
    public function new(event:TimelineEvent, sourceIndex:Int, lane:Null<Int>)
    {
        this.event = event;
        this.sourceIndex = sourceIndex;
        this.lane = lane ?? 0;
        manualLane = lane != null && lane >= 0;
        
        warning = makeBar();
        attack = makeBar();
        outro = makeBar();
        warning.alpha = 0.4;
        outro.alpha = 0.4;
        label = new FlxText(0, 0, 0, event.object.split("_").join(" "), 10);
        label.wordWrap = false;
    }
    
    static function makeBar():FlxSprite
    {
        var bar:FlxSprite = new FlxSprite();
        bar.makeGraphic(1, 32, FlxColor.WHITE);
        bar.origin.set(0, 0);
        bar.visible = false;
        return bar;
    }
}
