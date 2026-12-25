"""One fixed native ground-plane heap: authored skeletal silhouettes, no resizing.
Run from the repository root with Pillow. Each character is one native texel.
The bone ramp is shared with the modular skeleton warrior.
"""
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
RAMP = ['#514735','#76664d','#988666','#b3a17b','#c9b68c']
im = Image.new('RGBA',(36,26))
d = ImageDraw.Draw(im)

def stamp(x,y,rows):
    for j,row in enumerate(rows):
        for i,c in enumerate(row):
            if c != '.':
                d.point((x+i,y+j),fill=RAMP[int(c)])

# Far-side scattered phalanges, splintered long bones and exposed joints.
stamp(3,10,[
    '43.....',
    '342....',
    '.132...',
    '..232..',
    '...232.',
    '....343',
    '.....21',
])
stamp(23,3,[
    '...343',
    '..3421',
    '.332..',
    '342...',
    '21....',
])
stamp(25,17,[
    '.....43',
    '....342',
    '...332.',
    '..332..',
    '.342...',
    '343....',
    '21.....',
])
stamp(4,17,[
    '342.....',
    '23432...',
    '..23332.',
    '.....343',
    '......21',
])
# Two distinct broken ribcages. Viewed down at the chest, ribs curve
# around dark recesses and narrow toward the vertebral/abdominal end.
stamp(9,3,[
    '...3443.....',
    '..432223....',
    '.430..123...',
    '4323.32123..',
    '32.0..0.23..',
    '433343.323..',
    '.32.0..0.23.',
    '.4333433323.',
    '..32.0..23..',
    '..4333332...',
    '...32221....',
    '....21......',
])
# Second cage lies crosswise, with a different rhythm of exposed ribs.
stamp(17,12,[
    '...33443....',
    '.34322123...',
    '432...0.23..',
    '43.3433..23.',
    '32.0..123.23',
    '43.3433.23.2',
    '32.0..123.23',
    '.43.333.232.',
    '..34322232..',
    '....3221....',
])
# Pelvis and sacrum, left of the second cage.
stamp(9,15,[
    '344..443',
    '43.33.32',
    '32022021',
    '.332223.',
    '..3212..',
])
# Three adult skulls, approximately the modular warrior's head width.
# Crania catch upper-left highlights; sockets and nasal opening stay dark.
stamp(2,5,[
    '..443..',
    '.44432.',
    '4433321',
    '4303231',
    '4320231',
    '.33221.',
    '..321..',
])
stamp(24,7,[
    '..443..',
    '.44432.',
    '4433321',
    '4303031',
    '4320211',
    '.33232.',
    '..312..',
])
stamp(14,19,[
    '..443..',
    '.44432.',
    '4433321',
    '4303021',
    '4320211',
    '.33232.',
    '..312..',
])
# Small detached vertebrae/joints are intentional, not random noise.
stamp(31,13,['43','32'])
stamp(1,15,['32','21'])
stamp(21,2,['43','32'])
im.save(ROOT/'abbey4/art/dungeon_props/bone_pile.png')
