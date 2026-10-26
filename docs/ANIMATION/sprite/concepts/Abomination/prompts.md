# Abomination source prompt set

Generated with the built-in `image_gen` tool using [Abomination_Concept.png](Abomination_Concept.png) as the approved visual reference. Use one pose per request on a true transparent canvas. Preserve the same right-facing three-quarter camera, stitched pale gray body, spiked iron shoulder armor, ragged cloth, massive butcher cleaver, and chained meat hook. Use clean 2D dark fantasy cel shading with crisp outlines and flat colors. Keep the entire figure and weapon visible; exclude text, scenery, ground shadow, other characters, and direct pixel-art rendering.

| Source image | Pose instruction |
| --- | --- |
| `Abomination_Concept.png` | Heavy undead bruiser in quiet idle stance, cleaver lowered and hook hanging. |
| `source/Attack1_Raised.png` | Plant both feet and raise the cleaver high overhead for a heavy chop. |
| `source/Attack1_Impact.png` | Pitch the torso forward and drive the cleaver sharply downward with a white slash arc. |
| `source/Attack2_Windup.png` | Raise the curved meat hook and short chain overhead; keep the cleaver lowered. |
| `source/Attack2_Release.png` | Extend the hook arm forward as the chain releases; extracted from a clean transparent source strip. |
| `source/Run_Left.png` | Heavy forward run, left leg swinging ahead, right leg pushing off. |
| `source/Run_Right.png` | Heavy forward run, right leg swinging ahead, left leg pushing off. |
| `source/Hit_Recoil.png` | Sudden backward recoil from impact while retaining both weapons. |
| `source/Death_Fall.png` | Knees buckle, torso falls forward, weapons droop. |

Run `build.py` to assemble these poses into the six registered horizontal strips. It supplies the idle breathing offsets, chain and hook movement, fall rotation, nearest-neighbor downsampling, and the final transparent-gap check.
