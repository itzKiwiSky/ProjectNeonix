package objects.menu;

import flixel.FlxSprite;
import flixel.util.FlxColor;
import flixel.util.FlxSpriteUtil;

class PerspectiveGrid extends FlxSprite
{
    public var scrollX:Float = 0; // anda pros lados
    public var scrollY:Float = 0; // anda pra frente/trás
    
    public var spacingX:Float = 160; // espaço entre verticais (na base)
    public var spacingY:Float = 48; // espaço entre horizontais
    public var vanishY:Float = -400; // altura do ponto de fuga (negativo = acima do sprite)
    public var lineColor:FlxColor = 0xFFDDDDDD;
    public var thickness:Float = 2;
    
    public function new(X:Float, Y:Float, W:Int, H:Int)
    {
        super(X, Y);
        makeGraphic(W, H, FlxColor.TRANSPARENT, true);
    }
    
    override public function update(elapsed:Float):Void
    {
        super.update(elapsed);
        redraw();
    }
    
    inline function mod(a:Float, b:Float):Float
        return ((a % b) + b) % b; // mod que nunca fica negativo
        
    function redraw():Void
    {
        FlxSpriteUtil.fill(this, FlxColor.TRANSPARENT);
        
        var w:Int = frameWidth;
        var h:Int = frameHeight;
        var style:LineStyle = {color: lineColor, thickness: thickness};
        
        // horizontais: espaçamento igual, só deslocam em Y
        var y:Float = mod(scrollY, spacingY);
        while (y < h)
        {
            FlxSpriteUtil.drawLine(this, 0, y, w, y, style);
            y += spacingY;
        }
        
        // verticais: da base até o ponto de fuga (centro, lá em cima)
        var vx:Float = w / 2;
        var bx:Float = -w + mod(scrollX, spacingX);
        while (bx < w * 2)
        {
            // onde a linha cruza y = 0
            var topX = bx + (vx - bx) * (h / (h - vanishY));
            FlxSpriteUtil.drawLine(this, bx, h, topX, 0, style);
            bx += spacingX;
        }
    }
}
