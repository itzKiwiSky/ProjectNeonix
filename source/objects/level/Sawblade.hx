package objects.level;

import core.utils.Collision;
import core.LevelActor;
import core.managers.ActorManager;
import core.managers.ActorManager.EventCategory;
import core.managers.ActorManager.FieldKind;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxBasic;
import flixel.tweens.FlxEase;

class Sawblade extends LevelActor
{
    static inline var BASE_SIZE:Int = 160;
    static inline var HITBOX_SIZE:Int = 96;
    
    var sawSprite:FlxSprite;
    var startX:Float;
    var startY:Float;
    var endX:Float;
    var endY:Float;
    var speed:Float;
    var sprite:String = "sawblade";
    
    public function new(x:Float, y:Float, endX:Float, endY:Float, speed:Float, time:Float, warningTime:Float, duration:Float, outroDuration:Float, sprite:String)
    {
        super(0, 0, time, warningTime, duration, outroDuration);
        startX = cx = x;
        startY = cy = y;
        this.endX = endX;
        this.endY = endY;
        this.speed = Math.max(1, speed);
        
        this.sprite = sprite;
        
        sawSprite = new FlxSprite();
        sawSprite.loadGraphic('assets/images/game/$sprite.png');
        sawSprite.setGraphicSize(BASE_SIZE, BASE_SIZE);
        sawSprite.updateHitbox();
        sawSprite.visible = false;
        add(sawSprite);
        
        syncSprites();
    }
    
    public static function selfRegister():Void
    {
        ActorManager.registerActor("sawblade", e ->
        {
            var sprite:String = "sawblade";
            if (e.params != null)
            {
                var selectedSprite:Dynamic = Reflect.field(e.params, "sprite");
                if (selectedSprite == "gear" || selectedSprite == "sawblade")
                    sprite = selectedSprite;
            }
            
            return new Sawblade(ActorManager.posX(e), ActorManager.num(e, "y", FlxG.height * 0.5), ActorManager.num(e, "endX", FlxG.width - BASE_SIZE * 0.5), ActorManager.num(e, "endY", FlxG.height * 0.5), ActorManager.num(e, "speed", 300), e.time, e.lead ?? 750, ActorManager.num(e, "duration", 4000), ActorManager.num(e, "outro", 300), sprite);
        }, EventCategory.Obstacle, [
                {
                    key: "useRandomX",
                    label: "Random X",
                    kind: FieldKind.Checkbox,
                    defaultValue: false
                },
                {
                    key: "useRandomY",
                    label: "Random Y",
                    kind: FieldKind.Checkbox,
                    defaultValue: false
                },
                {
                    key: "x",
                    label: "Start X",
                    kind: FieldKind.Number,
                    min: -999999,
                    defaultValue: 128
                },
                {
                    key: "y",
                    label: "Start Y",
                    kind: FieldKind.Number,
                    min: -999999,
                    defaultValue: 360
                },
                {
                    key: "endX",
                    label: "End X",
                    kind: FieldKind.Number,
                    min: -999999,
                    defaultValue: 1152
                },
                {
                    key: "endY",
                    label: "End Y",
                    kind: FieldKind.Number,
                    min: -999999,
                    defaultValue: 360
                },
                {
                    key: "speed",
                    label: "Speed (px/s)",
                    kind: FieldKind.Number,
                    step: 25,
                    defaultValue: 300
                },
                {
                    key: "duration",
                    label: "Duration",
                    kind: FieldKind.Number,
                    step: 250,
                    defaultValue: 4000
                },
                {
                    key: "outro",
                    label: "Outro",
                    kind: FieldKind.Number,
                    step: 100,
                    defaultValue: 300
                },
                {
                    key: "sprite",
                    label: "Sprite",
                    kind: FieldKind.DropdownString,
                    options: ["gear", "sawblade"],
                    defaultValue: "sawblade"
                },
        ]);
    }
    
    inline function syncSprites():Void
    {
        sawSprite.updateHitbox();
        sawSprite.setPosition(cx - sawSprite.width * 0.5, cy - sawSprite.height * 0.5);
    }
    
    function moveAt(now:Float):Void
    {
        var dx:Float = endX - startX;
        var dy:Float = endY - startY;
        var distance:Float = Math.sqrt(dx * dx + dy * dy);
        var travelTime:Float = distance / speed * 1000;
        var t:Float = progress(now, time, travelTime);
        cx = startX + dx * t;
        cy = startY + dy * t;
        sawSprite.angle = (now - time) * 0.36;
        syncSprites();
    }
    
    override function onWaiting()
    {
        sawSprite.visible = false;
    }
    
    override function onWarning()
    {
        cx = startX;
        cy = startY;
        sawSprite.visible = true;
        sawSprite.alpha = 0.5;
        syncSprites();
    }
    
    override function onActive()
    {
        sawSprite.visible = true;
        sawSprite.alpha = 1;
    }
    
    override function onOutro()
    {
        sawSprite.visible = true;
    }
    
    override function onDead()
    {
        sawSprite.visible = false;
    }
    
    override function onWaitingUpdate() {}
    
    override function onWarningUpdate()
    {
        cx = startX;
        cy = startY;
        syncSprites();
    }
    
    override function onActiveUpdate()
        moveAt(currentTime);
        
    override function onOutroUpdate()
        sawSprite.alpha = 1 - FlxEase.quadIn(progress(currentTime, outroStartTime, outroDuration));
        
    override function hits(obj:FlxBasic):Bool
    {
        var target:FlxSprite = Std.downcast(obj, FlxSprite);
        if (phase != Active || target == null || !sawSprite.visible)
            return false;
            
        return Collision.circleSprite(cx, cy, HITBOX_SIZE * 0.5, target);
    }

    override public function collisionShapes():Array<echo.Shape>
        return phase == Active && sawSprite.visible ? [Collision.circleShape(cx, cy, HITBOX_SIZE * 0.5)] : [];
}
