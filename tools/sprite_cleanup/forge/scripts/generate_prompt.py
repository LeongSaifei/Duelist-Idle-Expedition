#!/usr/bin/env python3
"""
Generate exactly one transparent pixel-art character pose per image request.
"""
import argparse
import re
from pathlib import Path

DEFAULT_STYLE_REFERENCE = Path(__file__).resolve().parents[1] / 'references/simple_pixel_reference.png'

# 4-tier head-to-body proportion standards
TIERS = {
    '5head': {
        'aliases': ['5head', 'slender', '5'],
        'desc': 'slender body about five head-heights tall, elongated limbs, simple tall silhouette',
        'height': 61,
        'canvas': 162,
        'baseline': 101,
        'role_types': 'Mage, Warlock, Lich, High Banshee, King',
    },
    '3.5head': {
        'aliases': ['3.5head', 'brawny', '3.5'],
        'desc': 'body about 3.5 head-heights tall, broad shoulders, compact strong body, simplified role-appropriate armor',
        'height': 50,
        'canvas': 162,
        'baseline': 101,
        'role_types': 'Samurai, Knight, Berserker, Heavy Tank, Brute',
    },
    '3head': {
        'aliases': ['3head', 'agile', '3'],
        'desc': 'body about three head-heights tall, nimble posture, slightly crouched, low center of gravity',
        'height': 39,
        'canvas': 162,
        'baseline': 101,
        'role_types': 'Assassin, Ranger, Rogue, Infiltrator',
    },
    '2head': {
        'aliases': ['2head', '1.5head', 'squat', '2', '1.5'],
        'desc': 'compact body about 1.5 to two head-heights tall, species-appropriate anatomy; this ratio does not mean multiple heads',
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
    'scenery, floor, ground shadow, contact shadow, cast shadow, drop shadow, ambient occlusion, halo, lighting shadows, cropped body, cropped weapon, '
    'photograph, 3D render, smooth painting, anti-aliasing, blurry edges, '
    'high-definition character illustration, detailed anime portrait, glossy chibi figurine, '
    'smooth gradients, realistic anatomy rendering, individual fur strands, individual scales, '
    'engraving, embroidery, dense material texture, dithering, speckled highlights, '
    'cinematic rim lighting, dense glow haze, particle cloud covering the silhouette, '
    'extra character, human companion, rider'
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
    target_height = tier['height'] if args.target_height is None else args.target_height
    if target_height <= 0:
        raise ValueError('Target body height must be positive')
    style_reference = Path(getattr(args, 'style_reference', None) or DEFAULT_STYLE_REFERENCE).expanduser().resolve()
    if not style_reference.is_file():
        raise ValueError(f'Style reference image not found: {style_reference}')
    concept = args.action.lower() in ('concept', 'preview', 'idlepreview')
    if not concept and (not args.pose or not args.reference):
        raise ValueError('Each animation pose requires --pose and --reference')
    if args.frame_index < 0:
        raise ValueError('Frame index must be nonnegative')
    subclass = SUBCLASSES.get(args.subclass, {})
    weapon = args.weapon_traits or subclass.get('default_weapons', 'role-specific equipment')
    view = ('right-facing orthographic side view' if args.view == 'side'
            else 'right-facing three-quarter side view')
    style = (f'Image 1 is STYLE ONLY: {style_reference}. Match its simple low-resolution '
             'pixel construction and visual complexity. Do not copy its mage identity, '
             'purple outfit, staff, book, background or floor. ')
    reference = (f'Image 2 is the canonical identity reference: {args.reference}. '
                 'Keep species, costume, main palette, weapon, proportions and body scale. '
                 'If it is more detailed than Image 1, simplify its materials and ornaments '
                 'to match Image 1 instead of inheriting its illustration detail. '
                 if args.reference else '')
    guide_index = 3 if args.reference else 2
    guide = (f'Image {guide_index} is a pose/layout guide: {args.pose_guide}. Use its root position, '
             'body scale and pose, not its appearance. ' if args.pose_guide else '')
    pose = args.pose or 'neutral full-body combat-ready reference pose'
    positive = (
        f'{style}{reference}{guide}Generate exactly ONE full-body pose of '
        f'{args.name_en} ({args.name_cn}), {args.faction}/{args.subclass}. '
        f'{tier["desc"]}; equipment: {weapon}. Proportions describe body-height ratios, '
        'not the number of heads. ' + (f'{args.traits}. ' if args.traits else '') +
        f'Action {args.action}, single pose at this instant ONLY: {pose}. '
        f'{view}, fixed camera, complete body and equipment visible with transparent margins. '
        'Preserve physical body scale relative to the reference or pose guide; do not '
        'zoom to fill the canvas or enlarge a crouching/fallen character. '
        'Natural airborne height, body compression and limb extension are intentional. '
        f'Design as a simple 2D sprite with logical body height {target_height}px. '
        'The large master must look like a nearest-neighbor enlargement of that tiny sprite, '
        'not a high-resolution character illustration with a pixel filter. '
        'Use large flat connected color clusters, consistent square pixel steps, minimal '
        'facial marks, a few solid colors per main material, about 12–18 design colors (up to 24 '
        'for complex subjects), and flat unlit color regions without lighting shadows or highlights. '
        'Represent cloth folds, hair, fur, scales and armor as broad grouped shapes; '
        'omit individual fibers, plates, scales, engraving and small ornaments. '
        'Use dark pixel boundaries selectively, not thin outlines around every interior shape. '
        'No smooth gradients, glossy figurine shading, detailed anime eyes, cinematic '
        'lighting, microtexture, dithering or speckled highlights. '
        'Resource density 2x is storage resolution only: do not double the visual detail. '
        'Do not bake sepia, glow or sharpening: the project applies these in post-processing. '
        'Japanese samurai-inspired dark fantasy expressed with simple clothing shapes '
        'and restrained yokai motifs, no anti-aliasing or smooth painting. '
        'Adapt Japanese clothing, broad armor shapes or cord bindings to the role '
        'while preserving the specified weapons and anatomy. '
        'Output PNG with genuine alpha transparency: outside subject alpha 0, '
        'no opaque backdrop, painted checkerboard, scenery, floor, ground shadow, contact shadow, cast shadow, drop shadow, ambient occlusion or halo. '
        'Only this single pose; no sequence, panels, montage or sprite sheet.'
    )
    reference_images = [{'role': 'style', 'path': str(style_reference)}]
    if args.reference:
        reference_images.append({'role': 'identity', 'path': args.reference})
    if args.pose_guide:
        reference_images.append({'role': 'pose', 'path': args.pose_guide})
    return {'positive': positive, 'negative': NEGATIVE_PROMPT_BASE,
            'style_profile': 'simple_low_resolution',
            'reference_images': reference_images,
            'transparent_background': True, 'generated_poses': 1,
            'target_canvas': [tier['canvas'], tier['canvas']],
            'target_pivot': [tier['canvas'] // 2, tier['baseline']],
            'target_idle_body_height': target_height,
            'pixel_density': 2,
            'logical_canvas': [tier['canvas'], tier['canvas']],
            'resource_canvas': [tier['canvas'] * 2, tier['canvas'] * 2],
            'resource_pivot': [tier['canvas'], tier['baseline'] * 2],
            'resource_idle_body_height': target_height * 2,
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
    p.add_argument('--style-reference', help='Override the bundled style image when the user specifies another style')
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
        print('Attach these images in order (style / identity / pose):', result['reference_images'])
        print('Logical calibration canvas, NOT guaranteed generation size:', result['target_canvas'])
        print('Final resource canvas / density:', result['resource_canvas'], result['pixel_density'])
        print('Logical / resource pivots:', result['target_pivot'], result['resource_pivot'])
        print('POSITIVE:', result['positive'])
        print('AVOID:', result['negative'])


if __name__ == '__main__':
    main()
