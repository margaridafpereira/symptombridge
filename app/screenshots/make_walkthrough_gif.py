"""Builds docs/walkthrough.gif from the frames walkthrough_test.dart saves.

    flutter test screenshots/walkthrough_test.dart
    python screenshots/make_walkthrough_gif.py

Each frame gets the step's caption on top and, where the next tap lands, a
marker, so whoever watches can follow what is being pressed.
"""
import json
import os

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, 'out', 'walk')
TARGET = os.path.join(HERE, '..', '..', 'docs', 'walkthrough.gif')

WIDTH = 1100
BAR = 56
TEAL = (0, 105, 92)
MARK = (255, 112, 67)


def font(size):
    flutter = os.environ.get('FLUTTER_ROOT', '')
    for path in [os.path.join(flutter, 'bin', 'cache', 'artifacts', 'material_fonts', 'roboto-medium.ttf'),
                 'C:/Windows/Fonts/segoeui.ttf', 'C:/Windows/Fonts/arial.ttf']:
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def main():
    meta = json.load(open(os.path.join(SRC, 'frames.json'), encoding='utf-8'))
    scale = WIDTH / meta['width']
    height = int(meta['height'] * scale)
    caption_font = font(24)
    frames, durations = [], []
    for f in meta['frames']:
        shot = Image.open(os.path.join(SRC, f['file'])).convert('RGB').resize((WIDTH, height), Image.LANCZOS)
        canvas = Image.new('RGB', (WIDTH, BAR + height), 'white')
        canvas.paste(shot, (0, BAR))
        draw = ImageDraw.Draw(canvas)
        draw.rectangle([0, 0, WIDTH, BAR], fill=TEAL)
        draw.text((24, BAR // 2), f['caption'], font=caption_font, fill='white', anchor='lm')
        draw.text((WIDTH - 24, BAR // 2), 'SymptomBridge', font=caption_font, fill=(178, 223, 219), anchor='rm')
        if 'tap' in f:
            x, y = f['tap'][0] * scale, BAR + f['tap'][1] * scale
            # A ring with a small dot: shows where, without hiding the label.
            draw.ellipse([x - 24, y - 24, x + 24, y + 24], outline=MARK, width=3)
            draw.ellipse([x - 5, y - 5, x + 5, y + 5], fill=MARK)
        frames.append(canvas)
        durations.append(f['ms'])

    # One palette from a busy frame keeps colours steady and the file small.
    palette = max(frames, key=lambda im: len(im.getcolors(1 << 20) or [])).quantize(colors=255, method=Image.Quantize.MAXCOVERAGE)
    frames = [im.quantize(palette=palette, dither=Image.Dither.NONE) for im in frames]
    durations[-1] = max(durations[-1], 4000)
    os.makedirs(os.path.dirname(TARGET), exist_ok=True)
    frames[0].save(TARGET, save_all=True, append_images=frames[1:], duration=durations, loop=0, optimize=True)
    total = sum(durations) / 1000
    print(os.path.abspath(TARGET), os.path.getsize(TARGET) // 1024, 'KB,', len(frames), 'frames,', round(total), 's')


if __name__ == '__main__':
    main()
