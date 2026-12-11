package core;

import core.save.UserPreferences;
import flixel.FlxG;

class Global
{
    public static inline function playMenuAudio(path:String, bpm:Float)
    {
        if (FlxG.sound.music == null)
        {
            FlxG.sound.music = FlxG.sound.create(path);
            FlxG.sound.music.persist = true;
            FlxG.sound.music.looped = true;
            FlxG.sound.music.volume = UserPreferences.musicVolume;
            if (!FlxG.sound.music.playing)
                FlxG.sound.music.play();
        }
        
        Conductor.changeBPM(bpm);
    }
    
    public static inline function playDefaultMenuSong()
        playMenuAudio("assets/embed/music/miami_sky.ogg", 133);
}
