#!/usr/bin/env python3
"""Rebuild Abomination's separated Godot animation strips from approved key poses."""
from functools import lru_cache
from pathlib import Path
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
SOURCE = HERE / 'source'
OUTPUT = HERE.parents[4] / 'assets/sprites/Monsters/Undead/Abomination'
FRAME = 162
BASELINE = 101
MIN_GAP = 50
MAX_WIDTH = FRAME - MIN_GAP


@lru_cache(None)
def pose(name):
    path = HERE / 'Abomination_Concept.png' if name == 'Idle' else SOURCE / f'{name}.png'
    image = Image.open(path).convert('RGBA')
    image.putalpha(image.getchannel('A').point(lambda value: 0 if value < 8 else value))
    box = image.getchannel('A').getbbox()
    if not box:
        raise ValueError(f'empty pose: {path}')
    return image.crop(box)


def render(name, height=52, dx=0, dy=0, angle=0, hook_x=None):
    source = pose(name)
    if angle:
        source = source.rotate(angle, resample=Image.Resampling.BICUBIC, expand=True)
        source.putalpha(source.getchannel('A').point(lambda value: 0 if value < 8 else value))
        source = source.crop(source.getchannel('A').getbbox())
    scale = min(height / source.height, MAX_WIDTH / source.width)
    size = (max(1, round(source.width * scale)), max(1, round(source.height * scale)))
    small = source.resize(size, Image.Resampling.NEAREST)
    image = Image.new('RGBA', (FRAME, FRAME), (0, 0, 0, 0))
    x = max(MIN_GAP // 2, min((FRAME - size[0]) // 2 + dx, FRAME - MIN_GAP // 2 - size[0]))
    y = BASELINE - size[1] + dy
    if y < 0 or y + size[1] > FRAME:
        raise ValueError(f'{name} exceeds frame height')
    image.alpha_composite(small, (x, y))
    if hook_x is not None:
        add_thrown_hook(image, hook_x)
    return image


@lru_cache(None)
def hook_sprite():
    image = Image.open(HERE / 'Abomination_Concept.png').convert('RGBA').crop((1060, 750, 1300, 1130))
    # The lower-left corner of this crop contains a disconnected boot tip.
    alpha = image.getchannel('A')
    for py in range(320, image.height):
        for px in range(0, 85):
            alpha.putpixel((px, py), 0)
    image.putalpha(alpha)
    box = image.getchannel('A').getbbox()
    image = image.crop(box)
    scale = 16 / image.height
    return image.resize((max(1, round(image.width * scale)), 16), Image.Resampling.NEAREST)


def add_thrown_hook(frame, hook_x):
    hook = hook_sprite()
    hy = 63
    # Short dark iron chain linked from the outstretched hand to the flying hook.
    draw = ImageDraw.Draw(frame)
    draw.line((95, 70, hook_x + hook.width // 2, hy + 2), fill=(42, 32, 30, 255), width=2)
    draw.line((95, 69, hook_x + hook.width // 2, hy + 1), fill=(121, 96, 78, 255), width=1)
    for cx in range(98, hook_x, 5):
        draw.ellipse((cx, 67, cx + 3, 71), outline=(70, 52, 43, 255), width=1)
    frame.alpha_composite(hook, (hook_x, hy))


def save_strip(filename, frames):
    strip = Image.new('RGBA', (FRAME * len(frames), FRAME), (0, 0, 0, 0))
    boxes = []
    for index, frame in enumerate(frames):
        box = frame.getchannel('A').getbbox()
        if not box:
            raise ValueError(f'{filename} has empty frame {index + 1}')
        if box[0] < MIN_GAP // 2 or box[2] > FRAME - MIN_GAP // 2:
            raise ValueError(f'{filename} frame {index + 1} violates side margin')
        boxes.append(box)
        strip.alpha_composite(frame, (index * FRAME, 0))
    gaps = [(FRAME - boxes[i][2]) + boxes[i + 1][0] for i in range(len(boxes) - 1)]
    if gaps and min(gaps) < MIN_GAP:
        raise ValueError(f'{filename} has a {min(gaps)}px gap, below {MIN_GAP}px')
    OUTPUT.mkdir(parents=True, exist_ok=True)
    destination = OUTPUT / filename
    strip.save(destination)
    print(f'{filename}: {len(frames)} frames, {strip.width}x{strip.height}, min gap {min(gaps) if gaps else "n/a"}px')


def main():
    save_strip('Abomination_Idle.png', [render('Idle', h) for h in (52, 53, 54, 53, 52, 51, 50, 51)])
    save_strip('Attack1.png', [
        render('Idle'), render('Attack1_Raised', 57, dx=-1), render('Attack1_Raised', 58, dx=1),
        render('Attack1_Impact', 53, dx=1), render('Attack1_Impact', 52), render('Idle')])
    save_strip('Attack2.png', [
        render('Idle'), render('Attack2_Windup', 57), render('Attack2_Release', 52, dx=-6, hook_x=109),
        render('Attack2_Release', 52, dx=-7, hook_x=122), render('Attack2_Release', 52, dx=-6, hook_x=107),
        render('Idle')])
    save_strip('Run.png', [render('Run_Left', 52, dy=-1), render('Run_Right', 51),
                            render('Run_Left', 51, dy=1), render('Run_Right', 52, dy=-1),
                            render('Run_Left', 52, dy=-1), render('Run_Right', 51),
                            render('Run_Left', 51, dy=1), render('Run_Right', 52, dy=-1)])
    save_strip('Hit.png', [render('Idle'), render('Hit_Recoil', 53, dx=-3),
                            render('Hit_Recoil', 52, dx=-2), render('Idle')])
    save_strip('Death.png', [render('Idle'), render('Hit_Recoil', 52), render('Death_Fall', 52),
                              render('Death_Fall', 52, angle=-20), render('Death_Fall', 52, angle=-40),
                              render('Death_Fall', 52, angle=-60), render('Death_Fall', 52, angle=-70),
                              render('Death_Fall', 52, angle=-70)])


if __name__ == '__main__':
    main()
