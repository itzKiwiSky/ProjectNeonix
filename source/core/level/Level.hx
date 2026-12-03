package core.level;

import haxe.Json;
import haxe.io.Path;
import core.managers.Timeline.TimelineEvent;
#if sys
import openfl.filesystem.File as OpenFlFile;
import openfl.filesystem.FileMode;
import openfl.filesystem.FileStream;
#end
import openfl.utils.Assets as OpenFlAssets;

typedef DifficultyMetaData =
{
    var stars:Int;
    var label:String;
}

typedef LevelMetaData =
{
    var title:String;
    var artist:String;
    var charter:String;
    var songFilename:String;
    var description:String;
    var backgroundID:Int;
    var backgroundColor:Array<Int>;
    var platformColor:Array<Int>;
    var actorsColor:Array<Int>;
    var ?palette:Dynamic;
    var bpm:Float;
    var songStarting:Float;
    var songEnding:Float;
    var stars:Int;
}

typedef EditorMeta =
{
    var audioPath:String;
    var lastSavedTime:Float;
    var ?eventLanes:Array<Null<Int>>;
}

typedef LevelData =
{
    var meta:LevelMetaData;
    var events:Array<TimelineEvent>;
    var ?editorMeta:EditorMeta;
}

class Level
{
    public inline static function emptyEditorMetadata():EditorMeta
        return {
            audioPath: "",
            lastSavedTime: 0,
            eventLanes: [],
        }
        
    public inline static function emptyLevel():LevelData
        return {
            meta: {
                title: "",
                artist: "",
                charter: "",
                songFilename: "",
                description: "",
                backgroundID: 2,
                backgroundColor: [62, 118, 158],
                platformColor: [186, 211, 230],
                actorsColor: [255, 255, 255],
                palette: {actor_color: [255, 255, 255]},
                bpm: 100.0,
                songStarting: 0.0,
                songEnding: -1.0,
                stars: 0,
            },
            events: [],
            editorMeta: emptyEditorMetadata(),
        }
        
    public static function loadJsonData(filename:String, rawJson:Bool = false):LevelData
    {
        var json:String = filename;
        if (!rawJson)
        {
            if (Path.isAbsolute(filename))
            {
                #if sys
                var file:OpenFlFile = new OpenFlFile(filename);
                var stream:FileStream = new FileStream();
                stream.open(file, FileMode.READ);
                json = stream.readUTFBytes(stream.bytesAvailable);
                stream.close();
                #else
                throw 'Cannot load an external level file on this target: "$filename".';
                #end
            }
            else
            {
                if (!OpenFlAssets.exists(filename))
                    throw 'Level asset not found: "$filename".';
                json = OpenFlAssets.getText(filename);
            }
        }
        
        var data:LevelData = Json.parse(json);
        migrateShapeTracks(data);
        return data;
    }

    static function migrateShapeTracks(data:LevelData)
    {
        if (data.events == null)
            return;

        var additions:Array<TimelineEvent> = [];
        var shapeIndex:Int = 0;
        for (event in data.events.copy())
        {
            if (event.object != "shape" || event.tracks == null)
                continue;
            if (event.id == null || event.id == "")
                event.id = 'shape_${shapeIndex++}';

            var propertyNames:Map<String, String> = [
                "x" => "x",
                "y" => "y",
                "scale" => "scale",
                "angle" => "angle",
                "alpha" => "alpha"
            ];
            for (channelName in Reflect.fields(event.tracks))
            {
                var property = propertyNames.get(channelName);
                if (property == null)
                    continue;
                var rawKeys:Array<Dynamic> = Reflect.field(event.tracks, channelName);
                if (rawKeys == null)
                    continue;
                for (key in rawKeys)
                {
                    var keyTime:Dynamic = Reflect.field(key, "t");
                    var value:Dynamic = Reflect.field(key, "value");
                    if (value == null)
                        continue;
                    var t:Float = keyTime == null ? 0 : keyTime;
                    var dur:Dynamic = Reflect.field(key, "dur");
                    var easing:Dynamic = Reflect.field(key, "ease");
                    additions.push({
                        time: event.time + t,
                        object: "transform_actor",
                        lead: 0,
                        params: {
                            target: event.id,
                            property: property,
                            value: value,
                            relative: false,
                            duration: dur == null ? 0 : dur,
                            easing: easing == null ? "linear" : easing
                        }
                    });
                }
            }
            event.tracks = null;
        }

        for (event in additions)
        {
            if (event.params != null)
            {
                var target:Dynamic = Reflect.field(event.params, "target");
                if (target == null || target == "")
                {
                    var shapeId:String = null;
                    // Níveis antigos não tinham id: a forma não pode ser alvo de forma segura.
                    continue;
                }
            }
            data.events.push(event);
        }
    }
}
