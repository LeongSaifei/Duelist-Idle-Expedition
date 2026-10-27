#!/usr/bin/env python3
"""
Generate exactly one transparent pixel-art character pose per image request.
"""
import argparse
import re

# 4-tier head-to-body proportion standards
TIERS = {
    '5head': {
        'aliases': ['5head', 'slender', '5'],
        'desc': 'slender 5-head proportion, elongated limbs, tall and elegant silhouette',
        'height': 61,
        'canvas': 162,
        'baseline': 101,
        'role_types': 'Mage, Warlock, Lich, High Banshee, King',
    },
    '3.5head': {
        'aliases': ['3.5head', 'brawny', '3.5'],
        'desc': 'brawny 3.5-head proportion, broad shoulders, compact strong body, role-appropriate armor',
        'height': 50,
        'canvas': 162,
        'baseline': 101,
        'role_types': 'Samurai, Knight, Berserker, Heavy Tank, Brute',
    },
    '3head': {
        'aliases': ['3head', 'agile', '3'],
        'desc': 'agile 3-head proportion, nimble posture, slightly crouched, low center of gravity',
        'height': 39,
        'canvas': 162,
        'baseline': 101,
        'role_types': 'Assassin, Ranger, Rogue, Infiltrator',
    },
    '2head': {
        'aliases': ['2head', '1.5head', 'squat', '2', '1.5'],
        'desc': 'squat 1.5-to-2-head proportion, quadruped or compact beast, exaggerated dynamic movement',
        'height': 24,
        'canvas': 100,
        'baseline': 64,
        'role_types': 'Warhound, Feline, Basilisk, Slime, Small Familiar',
    },
}

SUBCLASSES = {
    'Samurai': {'default_weapons': 'katana and scabbard'},
    'Knight': {'default_weapons': 'shield and sword'},
    'Warlock': {'default_weapons': 'ritual staff or catalyst'},
    'Ranger': {'default_weapons': 'bow and quiver'},
    'Assassin': {'default_weapons': 'paired short daggers'},
    'Swamp': {'default_weapons': 'claws and natural defenses'},
    'Undead': {'default_weapons': 'cursed weapon or spectral claws'},
    'Void': {'default_weapons': 'crystalline blades or tentacles'},
    'Warhound': {'default_weapons': 'armored jaw and paws'},
    'Feline': {'default_weapons': 'claws'},
    'Wilderness': {'default_weapons': 'role-specific natural weapons'},
}

NEGATIVE_PROMPT_BASE = (
    'sprite sheet, contact sheet, multiple poses, multiple panels, grid, frame labels, '
    'opaque background, black background, white background, painted checkerboard, '
    'scenery, floor, cast shadow, cropped body, cropped weapon, '
    'photograph, 3D render, smooth painting, anti-aliasing, blurry edges'
)


def build_single_prompt(args):
    if not re.fullmatch(r'[A-Z][a-zA-Z]*', args.name_en):
        raise ValueError('English name must be PascalCase without digits')
    if args.name_cn and not re.fullmatch(r'[\u3400-\u9fff]{1,4}', args.name_cn):
        raise ValueError('Chinese name must contain 1 to 4 Han characters')
    tier_key = args.height_tier.lower()
    tier_key = next((key for key, info in TIERS.items()
                     if tier_key == key or tier_key in info['aliases']), None)
    if tier_key is None:
        raise ValueError('Unknown proportion tier')
    tier = TIERS[tier_key]
    concept = args.action.lower() in ('concept', 'preview', 'idlepreview')
    if not concept and (not args.pose or not args.reference):
        raise ValueError('Each animation pose requires --pose and --reference')
    if args.frame_index < 0:
        raise ValueError('Frame index must be nonnegative')
    subclass = SUBCLASSES.get(args.subclass, {})
    weapon = args.weapon_traits or subclass.get('default_weapons', 'role-specific equipment')
    view = ('right-facing orthographic side view' if args.view == 'side'
            else 'right-facing three-quarter side view')
    reference = (f'Image 1 is the canonical identity reference: {args.reference}. '
                 'Match its face, costume, palette, weapon, proportions and body scale. '
                 if args.reference else '')
    guide = (f'Additional pose/layout guide: {args.pose_guide}. Use its root position, '
             'body scale and pose, not its appearance. ' if args.pose_guide else '')
    pose = args.pose or 'neutral full-body combat-ready reference pose'
    positive = (
        f'{reference}{guide}Generate exactly ONE full-body pose of '
        f'{args.name_en} ({args.name_cn}), {args.faction}/{args.subclass}. '
        f'{tier["desc"]}; equipment: {weapon}. ' + (f'{args.traits}. ' if args.traits else '') +
        f'Action {args.action}, single pose at this instant ONLY: {pose}. '
        f'{view}, fixed camera, complete body and equipment visible with transparent margins. '
        'Preserve physical body scale relative to the reference or pose guide; do not '
        'zoom to fill the canvas or enlarge a crouching/fallen character. '
        'Natural airborne height, body compression and limb extension are intentional. '
        'Use large readable color clusters; avoid microtexture, dithering and speckled highlights. '
        'Do not bake sepia, glow or sharpening: the project applies these in post-processing. '
        'Japanese samurai-inspired dark fantasy PIXEL ART, intentional crisp pixel '
        'clusters, limited palette, hard edges, no anti-aliasing or smooth painting. '
        'Adapt Japanese clothing, lacquer, cord bindings or yokai motifs to the role '
        'while preserving the specified weapons and anatomy. '
        'Output PNG with genuine alpha transparency: outside subject alpha 0, '
        'no opaque backdrop, painted checkerboard, scenery or cast shadow. '
        'Only this single pose; no sequence, panels, montage or sprite sheet.'
    )
    return {'positive': positive, 'negative': NEGATIVE_PROMPT_BASE,
            'transparent_background': True, 'generated_poses': 1,
            'target_canvas': [tier['canvas'], tier['canvas']],
            'target_pivot': [tier['canvas'] // 2, tier['baseline']],
            'target_idle_body_height': args.target_height or tier['height'],
            'pixel_density': 2,
            'logical_canvas': [tier['canvas'], tier['canvas']],
            'resource_canvas': [tier['canvas'] * 2, tier['canvas'] * 2],
            'resource_pivot': [tier['canvas'], tier['baseline'] * 2],
            'resource_idle_body_height': (args.target_height or tier['height']) * 2,
            'suggested_file': ('Concept.png' if concept else
                               f'{args.action}/{args.frame_index:03d}.png'),
            'tier_key': tier_key}


def main():
    import json
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--faction', required=True)
    p.add_argument('--subclass', required=True)
    p.add_argument('--name-en', required=True)
    p.add_argument('--name-cn', default='')
    p.add_argument('--height-tier', default='3.5head')
    p.add_argument('--target-height', type=int)
    p.add_argument('--action', default='Preview')
    p.add_argument('--pose', help='One precise instant, not the entire motion')
    p.add_argument('--frame-index', type=int, default=0)
    p.add_argument('--reference', help='Canonical character reference image')
    p.add_argument('--pose-guide', help='Optional source-space pose/anchor layout guide')
    p.add_argument('--traits', default='')
    p.add_argument('--weapon-traits', default='')
    p.add_argument('--view', choices=['three_quarter', 'side'], default='three_quarter')
    p.add_argument('--json', action='store_true')
    args = p.parse_args()
    try:
        result = build_single_prompt(args)
    except ValueError as exc:
        p.error(str(exc))
    if args.json:
        print(json.dumps(result, ensure_ascii=False, indent=2))
    else:
        print('ONE POSE per image request; transparent_background: true')
        print('Raw destination:', result['suggested_file'])
        print('Logical calibration canvas, NOT guaranteed generation size:', result['target_canvas'])
        print('Final resource canvas / density:', result['resource_canvas'], result['pixel_density'])
        print('Logical / resource pivots:', result['target_pivot'], result['resource_pivot'])
        print('POSITIVE:', result['positive'])
        print('AVOID:', result['negative'])


if __name__ == '__main__':
    main()
