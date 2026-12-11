package objects.composition;

import core.managers.ActorManager;
import core.managers.ActorManager.EventCategory;
import core.managers.ActorManager.FieldKind;
import core.LevelActor;
import core.utils.Collision;
import flixel.FlxBasic;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.tweens.FlxEase;
import flixel.util.FlxColor;
import flixel.util.FlxSpriteUtil;

class Projectile extends LevelActor
{
    public static inline var DEFAULT_SIZE:Int = 64;
    
    public var startingX(default, set):Float;
    public var startingY(default, set):Float;
    public var direction(default, set):Float = 0;
    public var speed(default, set):Float = 300;
    public var lifetime(default, set):Float = 3000;
    public var randomX(default, set):Bool = false;
    public var randomY(default, set):Bool = false;
    public var projectileSprite(default, null):FlxSprite;
    
    public function new(x:Float = 0, y:Float = 0, time:Float = 0, warningTime:Float = 250, direction:Float = 0, speed:Float = 300, lifetime:Float = 3000, outroDuration:Float = 300)
    {
        super(x, y, time, warningTime, Math.max(1, lifetime), Math.max(0, outroDuration));
        
        cx = startingX = x;
        cy = startingY = y;
        this.direction = direction;
        this.speed = Math.max(0, speed);
        this.lifetime = Math.max(1, lifetime);
        randomX = this.useRandomX = false;
        randomY = this.useRandomY = false;
        
        projectileSprite = new FlxSprite();
        var key = "projectile_circle_" + DEFAULT_SIZE;
        if (!FlxG.bitmap.checkCache(key))
        {
            // projectileSprite.makeGraphic(DEFAULT_SIZE, DEFAULT_SIZE, FlxColor.TRANSPARENT, true, key);
            // FlxSpriteUtil.drawCircle(projectileSprite, -1, -1, DEFAULT_SIZE * 0.5, FlxColor.WHITE);
            projectileSprite.loadGraphic("assets/images/game/block_spiky.png", false, 0, 0, true);
        }
        else
            projectileSprite.loadGraphic(FlxG.bitmap.get(key));
        projectileSprite.setGraphicSize(DEFAULT_SIZE, DEFAULT_SIZE);
        projectileSprite.updateHitbox();
        projectileSprite.visible = false;
        add(projectileSprite);
        
        syncSprite();
    }
    
    function set_startingX(value:Float):Float
    {
        startingX = value;
        cx = value;
        return value;
    }
    
    function set_startingY(value:Float):Float
    {
        startingY = value;
        cy = value;
        return value;
    }
    
    function set_direction(value:Float):Float
        return direction = value;
        
    function set_speed(value:Float):Float
        return speed = Math.max(0, value);
        
    function set_lifetime(value:Float):Float
    {
        lifetime = Math.max(1, value);
        duration = lifetime;
        return lifetime;
    }
    
    function set_randomX(value:Bool):Bool
    {
        randomX = value;
        useRandomX = value;
        return value;
    }
    
    function set_randomY(value:Bool):Bool
    {
        randomY = value;
        useRandomY = value;
        return value;
    }
    
    function syncSprite():Void
        projectileSprite.setPosition(cx - projectileSprite.width * 0.5, cy - projectileSprite.height * 0.5);
        
    function moveProjectile(now:Float):Void
    {
        var age:Float = Math.max(0, now - time);
        age = Math.min(age, lifetime);
        var radians:Float = direction * Math.PI / 180;
        cx = startingX + Math.cos(radians) * speed * age / 1000;
        cy = startingY + Math.sin(radians) * speed * age / 1000;
        syncSprite();
    }
    
    public static function selfRegister():Void
    {
        ActorManager.registerActor("projectile", e ->
        {
            var useRandomParamX:Dynamic = e.params == null ? null : Reflect.field(e.params, "useRandomX");
            var useRandomParamY:Dynamic = e.params == null ? null : Reflect.field(e.params, "useRandomY");
            var randomParamX:Dynamic = e.params == null ? null : Reflect.field(e.params, "randomX");
            var randomParamY:Dynamic = e.params == null ? null : Reflect.field(e.params, "randomY");
            var useRandomX:Bool = useRandomParamX == true || randomParamX == true;
            var useRandomY:Bool = useRandomParamY == true || randomParamY == true;
            var lifetime:Float = ActorManager.num(e, "lifetime", ActorManager.num(e, "duration", 3000));
            
            var projectile = new Projectile(ActorManager.posX(e), ActorManager.posY(e), e.time, e.lead ?? 250, ActorManager.num(e, "direction", 0), ActorManager.num(e, "speed", 300), lifetime, ActorManager.num(e, "outro", 300));
            projectile.randomX = useRandomX;
            projectile.randomY = useRandomY;
            return projectile;
        }, EventCategory.Obstacle, [
                {
                    key: "x",
                    label: "Starting X",
                    kind: FieldKind.Number,
                    min: -999999,
                    defaultValue: 640
                },
                {
                    key: "y",
                    label: "Starting Y",
                    kind: FieldKind.Number,
                    min: -999999,
                    defaultValue: 360
                },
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
                    key: "direction",
                    label: "Direction (degrees)",
                    kind: FieldKind.Number,
                    step: 15,
                    min: -360,
                    max: 360,
                    defaultValue: 0
                },
                {
                    key: "speed",
                    label: "Speed (px/s)",
                    kind: FieldKind.Number,
                    step: 25,
                    min: 0,
                    defaultValue: 300
                },
                {
                    key: "lifetime",
                    label: "Lifetime",
                    kind: FieldKind.Number,
                    step: 250,
                    min: 1,
                    defaultValue: 3000
                },
                {
                    key: "outro",
                    label: "Outro",
                    kind: FieldKind.Number,
                    step: 100,
                    min: 0,
                    defaultValue: 300
                }
        ]);
    }
    
    override function onWaiting()
    {
        projectileSprite.visible = false;
        cx = startingX;
        cy = startingY;
        syncSprite();
    }
    
    override function onWarning()
    {
        projectileSprite.visible = true;
        projectileSprite.alpha = 0.5;
        cx = startingX;
        cy = startingY;
        syncSprite();
    }
    
    override function onActive()
    {
        projectileSprite.visible = true;
        projectileSprite.alpha = 1;
    }
    
    override function onOutro()
    {
        projectileSprite.visible = true;
        projectileSprite.alpha = 1;
    }
    
    override function onDead()
    {
        projectileSprite.visible = false;
    }
    
    override function onWaitingUpdate()
    {
        cx = startingX;
        cy = startingY;
        syncSprite();
    }
    
    override function onWarningUpdate()
    {
        cx = startingX;
        cy = startingY;
        syncSprite();
    }
    
    override function onActiveUpdate()
        moveProjectile(currentTime);
        
    override function onOutroUpdate()
    {
        moveProjectile(currentTime);
        projectileSprite.alpha = 1 - FlxEase.quadIn(progress(currentTime, outroStartTime, outroDuration));
    }
    
    override public function lifeEnd():Float
    {
        if (hasTimelineKill)
            return super.lifeEnd();
        return time + lifetime + outroDuration;
    }
    
    override public function hits(obj:FlxBasic):Bool
    {
        var target:FlxSprite = Std.downcast(obj, FlxSprite);
        return phase == Active
            && target != null
            && projectileSprite.visible
            && Collision.circleSprite(projectileSprite.x + projectileSprite.width * 0.5, projectileSprite.y + projectileSprite.height * 0.5, projectileSprite.width * 0.5, target);
    }

    override public function collisionShapes():Array<echo.Shape>
        return phase == Active && projectileSprite.visible
            ? [Collision.circleShape(projectileSprite.x + projectileSprite.width * 0.5, projectileSprite.y + projectileSprite.height * 0.5, projectileSprite.width * 0.5)]
            : [];
}
