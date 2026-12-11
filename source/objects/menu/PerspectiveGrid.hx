package objects.menu;

import flixel.FlxSprite;
import flixel.system.FlxAssets.FlxShader;
import flixel.util.FlxColor;

class PerspectiveGrid extends FlxSprite
{
    public var scrollX:Float = 0; // anda pros lados
    public var scrollY:Float = 0; // anda pra frente/trás
    
    public static var spacingX:Float = 160; // espaço entre verticais (na base)
    public static var spacingY:Float = 48; // espaço entre horizontais
    
    public static var vanishY:Float = -400; // altura do ponto de fuga (negativo = acima do sprite)
    public static var fadeHeight:Float = 0.3; // fade na borda de cima (fração da altura)
    public static var horizonFade:Float = 0.3; // fade perto do horizonte (fração da altura)
    
    public var lineColor:FlxColor = 0xFFDDDDDD;
    public var thickness:Float = 2;
    
    var gridShader:PerspectiveGridShader;
    
    public function new(X:Float, Y:Float, W:Int, H:Int)
    {
        super(X, Y);
        makeGraphic(W, H, FlxColor.BLACK, true);
        gridShader = new PerspectiveGridShader(W, H);
        shader = gridShader;
    }
    
    override public function update(elapsed:Float):Void
    {
        super.update(elapsed);
        gridShader.updateGrid(scrollX, scrollY, spacingX, spacingY, vanishY, thickness, fadeHeight, horizonFade, lineColor);
    }
}

class PerspectiveGridShader extends FlxShader
{
    @:glFragmentSource('
        #pragma header

        uniform vec2 uSize;
        uniform vec2 uSpacing;
        uniform vec2 uScroll;
        uniform float uVanishY;
        uniform float uThickness;
        uniform float uFadeHeight;
        uniform float uHorizonFade;
        uniform vec4 uLineColor;

        float periodicDistance(float value, float period, float phase)
        {
            return abs(mod(value - phase + period * 0.5, period) - period * 0.5);
        }

        void main()
        {
            vec2 pixel = openfl_TextureCoordv * uSize;
            float phaseY = mod(uScroll.y, uSpacing.y);
            float horizontalDistance = periodicDistance(pixel.y, uSpacing.y, phaseY);
            float horizontalLine = 1.0 - step(uThickness * 0.5, horizontalDistance);
            float topEdge = 1.0 - step(uThickness * 0.5, pixel.y);
            horizontalLine = max(horizontalLine, topEdge);

            float horizon = uSize.y - uVanishY;
            float perspective = 1.0 - pixel.y / horizon;
            float baseX = (pixel.x - uSize.x * 0.5 * (pixel.y / horizon)) / perspective;
            float phaseX = mod(uScroll.x, uSpacing.x);
            float verticalDistance = periodicDistance(baseX + uSize.x, uSpacing.x, phaseX);
            float verticalLine = 1.0 - step(uThickness * 0.5 / perspective, verticalDistance);
            float line = max(horizontalLine, verticalLine);

            // fade na borda de cima
            float fade = smoothstep(0.0, max(uFadeHeight * uSize.y, 0.001), pixel.y);

            // fade perto do horizonte (borda de baixo do sprite)
            float horizonDist = uSize.y - pixel.y;
            float horizonFade = smoothstep(0.0, max(uHorizonFade * uSize.y, 0.001), horizonDist);

            float alpha = uLineColor.a * line * fade * horizonFade;
            gl_FragColor = vec4(uLineColor.rgb * alpha, alpha);
        }
    ')
    public function new(width:Int, height:Int)
    {
        super();
        data.uSize.value = [width, height];
        data.uSpacing.value = [PerspectiveGrid.spacingX, PerspectiveGrid.spacingY];
        data.uScroll.value = [0, 0];
        data.uVanishY.value = [0];
        data.uThickness.value = [2];
        data.uFadeHeight.value = [0.3];
        data.uHorizonFade.value = [0.3];
        data.uLineColor.value = [1, 1, 1, 1];
    }
    
    public function updateGrid(scrollX:Float, scrollY:Float, spacingX:Float, spacingY:Float, vanishY:Float, thickness:Float, fadeHeight:Float, horizonFade:Float, color:FlxColor):Void
    {
        data.uScroll.value[0] = scrollX;
        data.uScroll.value[1] = scrollY;
        data.uSpacing.value[0] = spacingX;
        data.uSpacing.value[1] = spacingY;
        data.uVanishY.value[0] = vanishY;
        data.uThickness.value[0] = thickness;
        data.uFadeHeight.value[0] = Math.max(0, fadeHeight);
        data.uHorizonFade.value[0] = Math.max(0, horizonFade);
        
        data.uLineColor.value[0] = color.redFloat;
        data.uLineColor.value[1] = color.greenFloat;
        data.uLineColor.value[2] = color.blueFloat;
        data.uLineColor.value[3] = color.alphaFloat;
    }
}
