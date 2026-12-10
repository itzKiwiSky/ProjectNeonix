package core.managers;

import flixel.FlxCamera;
import core.managers.ActorManager;
import core.managers.Timeline.TimelineEvent;
import core.level.Level.LevelColorChannel;
import flixel.FlxSprite;
import flixel.math.FlxMath;
import flixel.tweens.FlxEase;
import flixel.util.FlxColor;

typedef Keyframe =
{
    var time:Float;
    var duration:Float;
    var value:Float;
    var easingType:String;
}

typedef ChannelDef =
{
    var key:String; // nome dentro de params
    var label:String;
    var def:Float; // valor padrão, e o valor antes de qualquer evento
    var ?step:Float;
    var ?min:Float;
    var ?decimals:Int;
}

// um valor numérico que muda ao longo da música
class Track
{
    public var base:Float = 0;
    
    var keys:Array<Keyframe> = [];
    
    public function new() {}
    
    public static function easingNames():Array<String>
    {
        var names = [for (name in Shared.easingFunctions.keys()) name];
        names.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
        return names;
    }
    
    public function setKeys(k:Array<Keyframe>)
    {
        keys = k;
        keys.sort((a, b) -> a.time < b.time ? -1 : (a.time > b.time ? 1 : 0));
    }
    
    public function valueAt(now:Float):Float
    {
        var segmentStart:Float = 0;
        var segmentFrom:Float = base;
        var segmentTo:Float = base;
        var segmentDuration:Float = 0;
        var segmentEase:Float->Float = Shared.easingFunctions.get("linear");

        for (key in keys)
        {
            if (key.time > now)
                break;

            var from:Float = valueOnSegment(key.time, segmentStart, segmentFrom, segmentTo, segmentDuration, segmentEase);
            segmentStart = key.time;
            segmentFrom = from;
            segmentTo = key.value;
            segmentDuration = key.duration;
            segmentEase = easingFunction(key.easingType);
        }

        return valueOnSegment(now, segmentStart, segmentFrom, segmentTo, segmentDuration, segmentEase);
    }

    static function easingFunction(easingType:String):Float->Float
    {
        var ease = Shared.easingFunctions.get(easingType);
        return ease == null ? Shared.easingFunctions.get("linear") : ease;
    }

    static inline function valueOnSegment(now:Float, start:Float, from:Float, to:Float, duration:Float, ease:Float->Float):Float
    {
        if (duration <= 0 || now >= start + duration)
            return to;
        return from + (to - from) * ease(Math.max(0, Math.min(1, (now - start) / duration)));
    }
}

// base de todo efeito
class Effect
{
    public var id(default, null):String;
    
    public function new(id:String)
        this.id = id;
        
    public function fields():Array<FieldDef>
        return [];
        
    public function rebuild(events:Array<TimelineEvent>) {}
    
    public function apply(now:Float) {}
    
    static function param(e:TimelineEvent, key:String, def:Float):Float
    {
        if (e.params == null)
            return def;
        var v:Dynamic = Reflect.field(e.params, key);
        return v == null ? def : v;
    }
    
    static function stringParam(e:TimelineEvent, key:String, def:String):String
    {
        if (e.params == null)
            return def;
        var v:Dynamic = Reflect.field(e.params, key);
        return Std.isOfType(v, String) ? v : def;
    }
}

// N canais numéricos + uma função que usa os valores a cada frame
class TrackEffect extends Effect
{
    var channels:Array<ChannelDef>;
    var tracks:Array<Track> = [];
    var values:Array<Float> = [];
    var onApply:Array<Float>->Void;
    var supportsEasing:Bool;
    var relativeValues:Bool;
    var colorPicker:Bool;
    
    public function new(id:String, channels:Array<ChannelDef>, onApply:Array<Float>->Void, supportsEasing:Bool = false, relativeValues:Bool = false, colorPicker:Bool = false)
    {
        super(id);
        this.channels = channels;
        this.onApply = onApply;
        this.supportsEasing = supportsEasing;
        this.relativeValues = relativeValues;
        this.colorPicker = colorPicker;
        for (c in channels)
        {
            var t = new Track();
            t.base = c.def;
            tracks.push(t);
            values.push(c.def);
        }
    }
    
    // o valor que vale antes de qualquer evento (por exemplo, as cores do level)
    public function setBase(base:Array<Float>)
    {
        for (i in 0...tracks.length)
            tracks[i].base = base[i];
    }
    
    // os campos do painel saem dos canais
    override function fields():Array<FieldDef>
    {
        var list:Array<FieldDef> = [];
        if (colorPicker)
            list.push({
                key: "color",
                label: "Color",
                kind: FieldKind.Color,
                defaultValue: [255, 255, 255]
            });
        else
        {
            for (c in channels)
            {
                list.push({
                    key: c.key,
                    label: c.label,
                    kind: FieldKind.Number,
                    step: c.step,
                    min: c.min,
                    decimals: c.decimals,
                    defaultValue: c.def,
                });
            }
        }
        if (supportsEasing)
            list.push({
                key: "easing",
                label: "Easing",
                kind: FieldKind.DropdownString,
                defaultValue: "linear",
            });
        list.push({
            key: "duration",
            label: "Duration",
            kind: FieldKind.Number,
            step: 100,
            defaultValue: 0 // 0 = salto seco
        });
        return list;
    }
    
    override function rebuild(events:Array<TimelineEvent>)
    {
        var keys:Array<Array<Keyframe>> = [for (c in channels) []];
        var sourceEvents:Array<TimelineEvent> = relativeValues ? [for (e in events) if (e.object == id) e] : events;
        if (relativeValues)
            sourceEvents.sort((a, b) ->
            {
                if (a.time != b.time)
                    return a.time < b.time ? -1 : 1;
                return events.indexOf(a) - events.indexOf(b);
            });
        var accumulated:Array<Float> = [for (track in tracks) track.base];
        for (e in sourceEvents)
        {
            if (e.object != id)
                continue;
            var d = Effect.param(e, "duration", 0);
            var easingType = supportsEasing ? Effect.stringParam(e, "easing", "linear") : "linear";
            for (i in 0...channels.length)
            {
                var channel = channels[i];
                var color:Dynamic = e.params == null ? null : Reflect.field(e.params, "color");
                var colorIndex:Int = channel.key == "r" ? 0 : (channel.key == "g" ? 1 : (channel.key == "b" ? 2 : -1));
                var value:Float = Std.isOfType(color, Array) && colorIndex >= 0 && (cast color:Array<Dynamic>).length >= 3
                    ? (cast color:Array<Dynamic>)[colorIndex]
                    : Effect.param(e, channel.key, channel.def);
                if (relativeValues)
                {
                    accumulated[i] += value;
                    value = accumulated[i];
                }
                keys[i].push({
                    time: e.time,
                    duration: d,
                    value: value,
                    easingType: easingType
                });
            }
        }
        for (i in 0...tracks.length)
            tracks[i].setKeys(keys[i]);
    }
    
    override function apply(now:Float)
    {
        for (i in 0...tracks.length)
            values[i] = tracks[i].valueAt(now);
        onApply(values);
    }
}

class ColorChannelsEffect extends Effect
{
    var channels:Array<LevelColorChannel> = [];
    var tracks:Map<String, Array<Track>> = [];
    var onApply:(String, FlxColor)->Void;

    public function new(onApply:(String, FlxColor)->Void)
    {
        super("color_channel");
        this.onApply = onApply;
    }

    public function setChannels(value:Array<LevelColorChannel>)
    {
        channels = [for (channel in value) if (channel.id != "bg" && channel.id != "platform" && channel.id != "actorColor") channel];
        tracks = [];
        for (channel in channels)
        {
            var rgb:Array<Int> = channel.color;
            tracks.set(channel.id, [
                makeTrack(rgb[0]),
                makeTrack(rgb[1]),
                makeTrack(rgb[2])
            ]);
        }

        ActorManager.registerMapEvent(id, fields());
    }

    function makeTrack(value:Int):Track
    {
        var track:Track = new Track();
        track.base = value;
        return track;
    }

    override function fields():Array<FieldDef>
    {
        return [
            {
                key: "channel",
                label: "Channel",
                kind: FieldKind.DropdownString,
                options: [for (channel in channels) channel.id],
                defaultValue: channels.length == 0 ? "" : channels[0].id
            },
            {
                key: "color",
                label: "Color",
                kind: FieldKind.Color,
                defaultValue: [255, 255, 255]
            },
            {
                key: "duration",
                label: "Duration",
                kind: FieldKind.Number,
                step: 100,
                defaultValue: 0
            },
            {
                key: "easing",
                label: "Easing",
                kind: FieldKind.DropdownString,
                options: Track.easingNames(),
                defaultValue: "linear"
            }
        ];
    }

    override function rebuild(events:Array<TimelineEvent>)
    {
        for (channel in channels)
        {
            var channelTracks:Array<Track> = tracks.get(channel.id);
            var keys:Array<Array<Keyframe>> = [[], [], []];
            for (event in events)
            {
                if (event.object != id || event.params == null || Reflect.field(event.params, "channel") != channel.id)
                    continue;

                var color:Dynamic = Reflect.field(event.params, "color");
                var duration:Float = Effect.param(event, "duration", 0);
                var easing:String = Effect.stringParam(event, "easing", "linear");
                for (i in 0...3)
                {
                    var value:Float;
                    if (Std.isOfType(color, Array) && (cast color:Array<Dynamic>).length >= 3)
                        value = (cast color:Array<Dynamic>)[i];
                    else
                        value = Effect.param(event, ["r", "g", "b"][i], 255);
                    keys[i].push({
                        time: event.time,
                        duration: duration,
                        value: value,
                        easingType: easing
                    });
                }
            }
            for (i in 0...3)
                channelTracks[i].setKeys(keys[i]);
        }
    }

    override function apply(now:Float)
    {
        for (channel in channels)
        {
            var channelTracks:Array<Track> = tracks.get(channel.id);
            var red:Int = Std.int(FlxMath.bound(channelTracks[0].valueAt(now), 0, 255));
            var green:Int = Std.int(FlxMath.bound(channelTracks[1].valueAt(now), 0, 255));
            var blue:Int = Std.int(FlxMath.bound(channelTracks[2].valueAt(now), 0, 255));
            onApply(channel.id, FlxColor.fromRGB(red, green, blue));
        }
    }
}

class EffectManager
{
    var effects:Array<Effect> = [];
    var byId:Map<String, Effect> = [];
    
    public function new() {}
    
    public static function easingNames():Array<String>
        return Track.easingNames();
        
    // os efeitos do jogo; editor e jogo chamam isto, então a lista nunca diverge
    public static function createDefault(background:FlxSprite, platform:FlxSprite, camera:FlxCamera, onActorsColor:FlxColor->Void,
        onCameraOffset:(Float, Float)->Void, onColorChannel:(String, FlxColor)->Void):EffectManager
    {
        var m = new EffectManager();
        m.add(colorEffect("bg_color", background));
        m.add(colorEffect("platform_color", platform));
        m.add(colorEffectFn("actors_color", onActorsColor));
        m.add(new ColorChannelsEffect(onColorChannel));
        m.add(new TrackEffect("camera_offset", [
            {
                key: "x",
                label: "Delta X",
                def: 0,
                step: 10,
                min: -999999
            },
            {
                key: "y",
                label: "Delta Y",
                def: 0,
                step: 10,
                min: -999999
            }
        ], v -> onCameraOffset(v[0], v[1]), true, true));
        m.add(new TrackEffect("camera_zoom", [
            {
                key: "zoom",
                label: "Zoom",
                def: 1,
                step: 0.1,
                min: 0.1,
                decimals: 2
            }
        ], v -> camera.zoom = v[0], true));
        m.add(new TrackEffect("camera_angle", [
            {
                key: "angle",
                label: "Angle",
                def: 0,
                step: 5,
                min: -360
            }
        ], v -> camera.angle = v[0], true));
        return m;
    }
    
    public function add(effect:Effect):Effect
    {
        effects.push(effect);
        byId.set(effect.id, effect);
        ActorManager.registerMapEvent(effect.id, effect.fields()); // o editor já enxerga o tipo novo
        return effect;
    }
    
    public function setBase(id:String, base:Array<Float>)
    {
        var e = byId.get(id);
        if (e != null && Std.isOfType(e, TrackEffect))
            cast(e, TrackEffect).setBase(base);
    }

    public function setColorChannels(channels:Array<LevelColorChannel>)
    {
        var effect:Effect = byId.get("color_channel");
        if (effect != null)
            cast(effect, ColorChannelsEffect).setChannels(channels);
    }
    
    public function rebuild(events:Array<TimelineEvent>)
    {
        for (e in effects)
            e.rebuild(events);
    }
    
    public function apply(now:Float)
    {
        for (e in effects)
            e.apply(now);
    }
    
    // atalho: um efeito de cor (R, G, B) para qualquer sprite
    // cor aplicada por uma função: serve para um sprite, para os atores, para o que for
    public static function colorEffectFn(id:String, apply:FlxColor->Void):TrackEffect
    {
        inline function ch(key:String, label:String):ChannelDef
            return {
                key: key,
                label: label,
                def: 255,
                step: 5,
                min: 0
            };
            
        inline function c(v:Float):Int
            return Std.int(FlxMath.bound(v, 0, 255));
            
        return new TrackEffect(id, [ch("r", "Red"), ch("g", "Green"), ch("b", "Blue")], v -> apply(FlxColor.fromRGB(c(v[0]), c(v[1]), c(v[2]))), false, false, true);
    }
    
    public static function colorEffect(id:String, sprite:FlxSprite):TrackEffect
        return colorEffectFn(id, c -> sprite.color = c);
}
