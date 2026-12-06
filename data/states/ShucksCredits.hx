import funkin.backend.scripting.ModState;
function create() {
    var bg=new FlxSprite(); bg.frames=Paths.getSparrowAtlas('breakdown');
    bg.animation.addByPrefix('idle','idle',24,true); bg.animation.play('idle'); bg.antialiasing=true; add(bg);
    var credits=new FlxSprite().loadGraphic(Paths.image('credits'));
    credits.scale.set(0.666667,0.666667); credits.updateHitbox(); credits.screenCenter(); credits.antialiasing=true; add(credits);
    var back=new FlxText(12,FlxG.height-28,0,'ESC / BACKSPACE: Back',16); add(back);
}
function update(elapsed) {
    if(controls.BACK) FlxG.switchState(new ModState('ShucksMenu'));
}
