package core.save;

typedef PlayerStats =
{
    var jumps:Int;
    var deaths:Int;
    var totalAttemps:Int;
    var stars:Int;
    var falls:Int;
}

@:structInit
class UserPreferences
{
    public static var icon:Int = 1;
    public static var mapsBeaten:Map<String, Bool> = [];
    
    public static var achievements:Map<String, Bool> = [];
    
    public static var stats:PlayerStats = {
        jumps: 0,
        deaths: 0,
        totalAttemps: 0,
        stars: 0,
        falls: 0,
    };
    
    // settings //
    public static var masterVolume:Float = 0.75;
    public static var musicVolume:Float = 0.5;
    public static var sfxVolume:Float = 0.5;
}
