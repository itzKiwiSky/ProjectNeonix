package objects.menu;

import flixel.tweens.FlxTween;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween.TweenOptions;
import flixel.util.FlxColor;
import flixel.util.FlxSpriteUtil;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup;

class SelectionItem extends FlxTypedSpriteGroup<FlxSprite>
{
    var bg:FlxSprite;
    var border:FlxSprite;
    var icon:FlxSprite;
    
    public function new(iconID:String)
    {
        super();
        
        final boxAtlas:FlxAtlasFrames = FlxAtlasFrames.fromSparrow("assets/images/menu/box.png", "assets/images/menu/box.xml");
        
        bg = new FlxSprite();
        bg.frames = boxAtlas;
        bg.animation.addByPrefix("bg", "bg_box", 1, true);
        bg.animation.play("bg");
        bg.updateHitbox();
        
        border = new FlxSprite();
        border.frames = boxAtlas;
        border.animation.addByPrefix("glow", "glow_box", 1, true);
        border.animation.play("glow");
        border.updateHitbox();
        
        icon = new FlxSprite();
        icon.frames = FlxAtlasFrames.fromSparrow("assets/images/menu/selection_icons.png", "assets/images/menu/selection_icons.xml");
        final names:Array<String> = [
            "achieviments",
            "editor",
            "normal_mode",
            "online_levels",
            "player_customization",
            "saved_levels",
            "settings",
        ];
        
        for (name in names)
            icon.animation.addByPrefix(name, name, 1, true);
            
        icon.updateHitbox();
        
        if (!names.contains(iconID))
            return;
            
        icon.animation.play(iconID);
        
        add(bg);
        add(border);
        add(icon);
    }
    
    public function flash(complete:Void->Void)
    {
        final tint:FlxColor = FlxColor.WHITE;
        var color:FlxColor = tint.rgb;
        final strength:Float = tint.alphaFloat;
        
        final options:TweenOptions = {
            onComplete: (_) -> complete(),
        };
        
        FlxTween.num(0, 1, 0.4, options, (n:Float) ->
        {
            color.alphaFloat = strength * (1 - FlxEase.circIn(n));
            FlxSpriteUtil.setTint(bg, color);
            FlxSpriteUtil.setTint(border, color);
            FlxSpriteUtil.setTint(icon, color);
        });
    }
}
