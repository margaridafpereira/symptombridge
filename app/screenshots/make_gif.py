"""Builds docs/demo.gif from the screenshots taken by demo_screens_test.dart.

    flutter test screenshots/demo_screens_test.dart
    python screenshots/make_gif.py
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, 'out')
TARGET = os.path.join(HERE, '..', '..', 'docs', 'demo.gif')

WIDTH, HEIGHT = 1200, 800  # every frame, so the GIF doesn't jump
BAR = 64
TEAL = (0, 105, 92)
BACKGROUND = (244, 245, 247)

STEPS = [
    ('01-home', 'The patient tells their story before the visit'),
    ('02-previsit', 'Safety questions first. The patient never sees a diagnosis'),
    ('03-inbox', "The clinician's inbox: emergencies first"),
    ('04-panel', "One view: the patient's words, hypotheses, and a pattern over time"),
    ('05-visit', 'The visit goes on, and the panel follows the conversation'),
    ('06-timeline', 'Every visit on one timeline, coloured by body system'),
    ('07-report', 'A report for the record: print it, or export it as FHIR'),
]


def font(size):
    flutter = os.environ.get('FLUTTER_ROOT') or os.path.dirname(os.path.dirname(sys.argv[1] if len(sys.argv) > 1 else ''))
    for path in [os.path.join(flutter, 'bin', 'cache', 'artifacts', 'material_fonts', 'roboto-medium.ttf'),
                 'C:/Windows/Fonts/segoeui.ttf', 'C:/Windows/Fonts/arial.ttf']:
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def frame(name, caption, number, caption_font):
    shot = Image.open(os.path.join(OUT, name + '.png')).convert('RGB')
    area_h = HEIGHT - BAR
    scale = min(WIDTH / shot.width, area_h / shot.height)
    shot = shot.resize((int(shot.width * scale), int(shot.height * scale)), Image.LANCZOS)
    canvas = Image.new('RGB', (WIDTH, HEIGHT), BACKGROUND)
    canvas.paste(shot, ((WIDTH - shot.width) // 2, BAR + (area_h - shot.height) // 2))
    draw = ImageDraw.Draw(canvas)
    draw.rectangle([0, 0, WIDTH, BAR], fill=TEAL)
    draw.text((28, BAR // 2), f'{number}. {caption}', font=caption_font, fill='white', anchor='lm')
    draw.text((WIDTH - 28, BAR // 2), 'SymptomBridge', font=caption_font, fill=(178, 223, 219), anchor='rm')
    return canvas


def main():
    caption_font = font(26)
    frames = [frame(name, caption, i + 1, caption_font) for i, (name, caption) in enumerate(STEPS)]
    # One shared palette keeps the colours steady from frame to frame.
    palette = frames[3].quantize(colors=200, method=Image.Quantize.MEDIANCUT)
    frames = [f.quantize(palette=palette, dither=Image.Dither.NONE) for f in frames]
    durations = [3200] * len(frames)
    durations[3] = 4500  # the pattern over time: the point of the demo
    durations[-1] = 4000
    os.makedirs(os.path.dirname(TARGET), exist_ok=True)
    frames[0].save(TARGET, save_all=True, append_images=frames[1:], duration=durations, loop=0, optimize=True)
    print(os.path.abspath(TARGET), os.path.getsize(TARGET) // 1024, 'KB')


if __name__ == '__main__':
    main()
