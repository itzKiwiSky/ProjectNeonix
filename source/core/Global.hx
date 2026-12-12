package core;

import core.save.UserPreferences;
import flixel.FlxG;

class Global
{
    public static function tryCreateMusicInstance(path:String)
    {
        if (FlxG.sound.music == null)
            FlxG.sound.music = FlxG.sound.load(path);
    }
    
    public static inline function playMenuAudio(path:String, bpm:Float)
    {
        tryCreateMusicInstance(path);
        
        FlxG.sound.music.persist = true;
        FlxG.sound.music.looped = true;
        FlxG.sound.music.volume = UserPreferences.musicVolume;
        
        if (!FlxG.sound.music.playing)
            FlxG.sound.music.play();
            
        Conductor.changeBPM(bpm);
    }
    
    public static function playDefaultMenuSong()
    {
        final path:String = "assets/embed/music/miami_sky.ogg";
        tryCreateMusicInstance(path);
        
        if (!FlxG.sound.music.playing)
            playMenuAudio(path, 133);
    }
}
