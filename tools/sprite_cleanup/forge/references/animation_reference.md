# Action reference

Historical counts below describe existing assets, not the number of new generation calls. Plan essential key poses and durations first; each new image contains exactly one pose, and scripts export the final frames. Confirm gameplay needs and inspect the corresponding existing unit before choosing the final sequence.

| Unit type | Useful actions and typical frames |
| --- | --- |
| Human baseline | Idle 8–10; Run 8; Hit 3–4; Death 6–10; Jump/Fall 3 each |
| Samurai | Attack1–Attack3, occasionally Attack4, 7–8 each; GoingUp/GoingDown; optional Hit_WhiteSilhouette |
| Knight | Attack1/Attack2; Dash 4–6 |
| Warlock | Attack; Walk/Move; Orb_Move and Orb_Explode as separate assets |
| Ranger | Attack1–Attack3; Arrow_Static/Arrow_Move or Spear/SpearMove |
| Assassin | Crouch, Roll, Slide, RunFast |
| Void monster | IdleClosed, Opening, IdleOpen, Transform, IdleTransformed; Fireball_Move/Fireball_Explode or Poison |
| Swamp monster | Bomb 12–19; Spore |
| Undead | Fly, FlyToFall, Sword |
| Familiar | Sitting/Sleeping 1; Itch 2; Meow/Bark 3–4; Licking 4–5; Laying 7–8; Stretching 10–13; Walk/Run 8; MeowVFX separate |

A projectile, effect, alternate form, or familiar pose may have no conventional `Run`, `Hit`, or `Death`. Choose its own relevant set. Loops need a visually seamless first-to-last transition; one-shot actions need clear anticipation, event, recovery or final hold as appropriate.
