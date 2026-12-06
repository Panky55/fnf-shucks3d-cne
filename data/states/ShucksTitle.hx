import funkin.backend.scripting.ModState;
import flixel.util.FlxTimer;
import flixel.tweens.FlxTween;

var warning;
var warningFade;
var leaving=false;

function create() {
    add(new FlxSprite().makeGraphic(FlxG.width,FlxG.height,0xFF000000));
    FlxG.mouse.visible=false;
    // The original boots through FlashingState before its black title screen.
    // Stop music inherited from the engine/mod selector during the warning.
    if(FlxG.sound.music != null) FlxG.sound.music.stop();
    warning=new FlxSprite().loadGraphic(Paths.image('warn'));
    warning.scale.set(0.666666,0.666666); warning.updateHitbox();
    warning.antialiasing=true; warning.alpha=0; add(warning);
    warningFade=FlxTween.tween(warning,{alpha:1},1);
}

function update(elapsed) {
    if(leaving || !(controls.ACCEPT || controls.BACK)) return;
    leaving=true;
    // Accepting during the fade-in must not leave two competing alpha tweens.
    warningFade.cancel();
    warningFade=FlxTween.tween(warning,{alpha:0},1,{onComplete:function(_) {
        FlxG.sound.playMusic(Paths.music('freakyMenu'),0.5);
        new FlxTimer().start(1,function(_) {FlxG.switchState(new ModState('ShucksMenu'));});
    }});
}
