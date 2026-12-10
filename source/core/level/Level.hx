package core.level;

import haxe.Json;
import haxe.io.Path;
import core.managers.Timeline.TimelineEvent;
import core.utils.Paths;
import core.utils.Paths.PathScheme;
#if sys
import sys.FileSystem;
import sys.io.File;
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
    var bpm:Float;
    var songStarting:Float;
    var songEnding:Float;
    var stars:Int; // count 1 - 10
    var startPreview:Float;
}

typedef EditorMeta =
{
    var audioPath:String;
    var lastSavedTime:Float;
    var ?eventLanes:Array<Null<Int>>;
    var ?groupEventLanes:Dynamic;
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
            groupEventLanes: {},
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
                bpm: 100.0,
                songStarting: 0.0,
                songEnding: -1.0,
                stars: 0,
                startPreview: 0,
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
        
        return Json.parse(json);
    }
    
    public static function load(filename:String):LevelData
    {
        return Path.withoutDirectory(filename).toLowerCase() == "meta.json" ? loadPackage(filename) : loadJsonData(filename);
    }
    
    public static function loadPackage(metaFilename:String):LevelData
    {
        final parsedPath:PathScheme = Paths.split(metaFilename);
        if (parsedPath.scheme == "builtin_level")
        {
            final levelName:String = Path.directory(parsedPath.path);
            final level:Null<LevelData> = loadBuiltinPackage(levelName);
            if (level == null)
                throw 'Built-in level package not found: "$metaFilename".';
            return level;
        }
        
        #if sys
        final metaPath:String = Path.normalize(metaFilename);
        final levelDir:String = Path.directory(metaPath);
        final dataPath:String = Path.join([levelDir, "data.json"]);
        final editorPath:String = Path.join([levelDir, "editor.json"]);
        
        if (!FileSystem.exists(metaPath))
            throw 'Level metadata file not found: "$metaPath".';
        if (!FileSystem.exists(dataPath))
            throw 'Level data file not found: "$dataPath".';
            
        final editorJson:Null<String> = FileSystem.exists(editorPath) ? File.getContent(editorPath) : null;
        return loadPackageData(File.getContent(metaPath), File.getContent(dataPath), editorJson, metaPath, dataPath, editorPath);
        #else
        throw 'Cannot load an external level package on this target: "$metaFilename".';
        #end
    }
    
    public static function loadBuiltinPackage(levelName:String):Null<LevelData>
    {
        final metaPath:String = Path.join(["assets", "data", levelName, "meta.json"]);
        final dataPath:String = Path.join(["assets", "data", levelName, "data.json"]);
        final editorPath:String = Path.join(["assets", "data", levelName, "editor.json"]);
        final metaJson:Null<String> = Paths.loadBuiltinLevelFile(levelName, "meta.json");
        if (metaJson == null)
            return null;
            
        final dataJson:Null<String> = Paths.loadBuiltinLevelFile(levelName, "data.json");
        if (dataJson == null)
            throw 'Level data file not found: "$dataPath".';
            
        final editorJson:Null<String> = Paths.loadBuiltinLevelFile(levelName, "editor.json");
        return loadPackageData(metaJson, dataJson, editorJson, metaPath, dataPath, editorPath);
    }
    
    public static function loadPackageData(metaJson:String, dataJson:String, editorJson:Null<String> = null, metaSource:String = "meta.json", dataSource:String = "data.json", editorSource:String = "editor.json"):LevelData
    {
        final rawMeta:Dynamic = Json.parse(metaJson);
        if (rawMeta == null || !Reflect.isObject(rawMeta) || Std.isOfType(rawMeta, Array))
            throw 'Invalid level metadata in "$metaSource": expected a JSON object.';
            
        final rawData:Dynamic = Json.parse(dataJson);
        if (rawData == null || !Reflect.isObject(rawData) || Std.isOfType(rawData, Array))
            throw 'Invalid level data in "$dataSource": expected a JSON object.';
            
        final rawEvents:Dynamic = Reflect.field(rawData, "events");
        if (!Std.isOfType(rawEvents, Array))
            throw 'Invalid level data in "$dataSource": expected an "events" array.';
            
        var editorMeta:EditorMeta = emptyEditorMetadata();
        if (editorJson != null)
        {
            final rawEditor:Dynamic = Json.parse(editorJson);
            if (rawEditor == null || !Reflect.isObject(rawEditor) || Std.isOfType(rawEditor, Array))
                throw 'Invalid editor metadata in "$editorSource": expected a JSON object.';
                
            if (Reflect.hasField(rawEditor, "audioPath"))
            {
                final audioPath:Dynamic = Reflect.field(rawEditor, "audioPath");
                if (!Std.isOfType(audioPath, String))
                    throw 'Invalid editor metadata in "$editorSource": "audioPath" must be a string.';
                editorMeta.audioPath = audioPath;
            }
            if (Reflect.hasField(rawEditor, "lastSavedTime"))
            {
                final lastSavedTime:Dynamic = Reflect.field(rawEditor, "lastSavedTime");
                if (!Std.isOfType(lastSavedTime, Int) && !Std.isOfType(lastSavedTime, Float))
                    throw 'Invalid editor metadata in "$editorSource": "lastSavedTime" must be a number.';
                editorMeta.lastSavedTime = lastSavedTime;
            }
            if (Reflect.hasField(rawEditor, "eventLanes"))
            {
                final eventLanes:Dynamic = Reflect.field(rawEditor, "eventLanes");
                if (!Std.isOfType(eventLanes, Array))
                    throw 'Invalid editor metadata in "$editorSource": "eventLanes" must be an array.';
                editorMeta.eventLanes = cast eventLanes;
            }
            if (Reflect.hasField(rawEditor, "groupEventLanes"))
            {
                final groupEventLanes:Dynamic = Reflect.field(rawEditor, "groupEventLanes");
                if (groupEventLanes == null || !Reflect.isObject(groupEventLanes) || Std.isOfType(groupEventLanes, Array))
                    throw 'Invalid editor metadata in "$editorSource": "groupEventLanes" must be an object.';
                for (groupID in Reflect.fields(groupEventLanes))
                {
                    final lanes:Dynamic = Reflect.field(groupEventLanes, groupID);
                    if (!Std.isOfType(lanes, Array))
                        throw 'Invalid editor metadata in "$editorSource": group lane overrides for "$groupID" must be an array.';
                    for (lane in (cast lanes:Array<Dynamic>))
                        if (lane != null && (!Std.isOfType(lane, Int) || lane < 0))
                            throw 'Invalid editor metadata in "$editorSource": group lane overrides for "$groupID" must contain non-negative integers or null.';
                }
                editorMeta.groupEventLanes = groupEventLanes;
            }
        }
        
        final levelMeta:LevelMetaData = cast rawMeta;
        final events:Array<TimelineEvent> = cast rawEvents;
        return {
            meta: levelMeta,
            events: events,
            editorMeta: editorMeta,
        };
    }
    
    public static function savePackage(metaFilename:String, level:LevelData):Void
    {
        #if sys
        final metaPath:String = Path.normalize(metaFilename);
        final levelDir:String = Path.directory(metaPath);
        if (levelDir != "" && !FileSystem.exists(levelDir))
            FileSystem.createDirectory(levelDir);
            
        final dataPath:String = Path.join([levelDir, "data.json"]);
        final editorPath:String = Path.join([levelDir, "editor.json"]);
        final editorMeta:EditorMeta = level.editorMeta == null ? emptyEditorMetadata() : level.editorMeta;
        final levelContent:Dynamic = {events: level.events};
        
        File.saveContent(metaPath, Json.stringify(level.meta));
        File.saveContent(dataPath, Json.stringify(levelContent));
        File.saveContent(editorPath, Json.stringify(editorMeta));
        #else
        throw 'Cannot save an external level package on this target: "$metaFilename".';
        #end
    }
}
