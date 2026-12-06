import funkin.game.PlayState;
import funkin.backend.scripting.ModState;
import flixel.util.FlxTimer;

// The original Shucks fork has a black game-over screen, without a BF corpse.
var retrying=false;
function create(e) {
    e.cancel();
    FlxG.camera.visible=true;
    var bg=new FlxSprite().makeGraphic(1,1,0xFF000000);
    bg.scale.set(FlxG.width,FlxG.height); bg.updateHitbox(); bg.scrollFactor.set(); add(bg);
    FlxG.sound.play(Paths.sound('gameOverSFX'));
}
function update(elapsed) {
    if(retrying) return;
    if(controls.ACCEPT) {
        retrying=true;
        FlxG.sound.play(Paths.sound('gameOverEnd'));
        new FlxTimer().start(0.7,function(_) {
            FlxG.camera.fade(0xFF000000,2,false,function() {FlxG.switchState(new PlayState());});
        });
    } else if(controls.BACK) {
        retrying=true; FlxG.switchState(new ModState('ShucksMenu'));
    }
}
