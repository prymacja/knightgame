"""Paint a native, weathered pile of skeletal debris (no scaled sprites).
Every letter is an individual native texel. The fractured shapes are laid
back to front, with earthy crevices, uneven mineral stains and sparse
upper-left bone highlights.
"""
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
# Weather-stained bone: silt/umber, desaturated ochre, grey-brown, and
# a very restrained pale ochre. No clean ivory or bright cream.
PALETTE = {
    'a':'#484235', 'b':'#5e5543', 'c':'#716449', 'd':'#8c7c60',
    'e':'#a39573', 'f':'#b8aa89', 'g':'#6d6e52', 'h':'#83816a',
    'i':'#927e60', 'j':'#594b3d',
}
im = Image.new('RGBA',(36,26))
d = ImageDraw.Draw(im)

def stamp(x,y,rows):
    for j,row in enumerate(rows):
        for i,c in enumerate(row):
            if c != '.':
                assert 0 <= x+i < 36 and 0 <= y+j < 26
                d.point((x+i,y+j),fill=PALETTE[c])

# A shadowed mat of overlapping shattered cortical fragments, with
# ground showing through the edge and between the separate pieces.
# There is no uniform circular shadow or outline around this footprint.
stamp(6,7,[
    '....bc..cb..b.........',
    '..bbcc..cdbcb.........',
    '.ccbba.bbdcc.bbcb.....',
    '..bcdb.cbcbbb.dcb...',
    '...bccdccdc.b.bdcb...',
    '..bbc.cdcbc.b.cb....',
    '....bdccab.dcb.bc....',
    '...ccbbbbb.ddccb.c...',
    '..bc.bb.dcb..bcdb....',
    '...bdbcb.abbcb.cb....',
    '.....bbcbcdcbcbb.....',
    '.......bbcbbcb.......',
])
# Crushed jaw and a partly buried cranium at the back, rather than a
# repeated front-facing, symmetrical skull icon. Broken socket and rim.
stamp(7,3,[
    '..dec...',
    '.ehddc..',
    'fedcbb..',
    'dhbabdc.',
    '.dcaacb.',
    '..cebc..',
    '...db...',
])
stamp(13,5,[
    '...dgdc',
    '..edbcb',
    '.db.b..',
    'cb.cd..',
    '.cdb...',
])
# Overlapping bent rib fragments, deliberately incomplete and shifted
# out of alignment; dark earth separates the splintered ends.
stamp(17,4,[
    '..cde..',
    '.edcb..',
    'ec.....',
    'd......',
    'cb.....',
])
stamp(20,5,[
    '.ddc...',
    'edc....',
    'd.b....',
    '.cdb...',
    '...bc..',
])
stamp(22,8,[
    '..ed...',
    '.fdc...',
    'eb.....',
    'd..c...',
    '.dbcd..',
    '..bdb..',
])
# Slanted crushed long bones. A few have exposed bright chipped
# cross-sections, others are stained almost the color of the earth.
stamp(3,10,[
    'ed........',
    'ced.......',
    '.dede.....',
    '...eddc...',
    '....bdec..',
    '......db..',
])
stamp(12,9,[
    '.....cde',
    '...dehcb',
    '..edcb..',
    'edbc....',
    'cb......',
])
stamp(15,10,[
    'fdb........',
    '.edc.......',
    '..ced......',
    '....eddb...',
    '.....cedc..',
    '.......ddb.',
])
stamp(24,12,[
    '......dc.',
    '.....ehcb',
    '...edcb..',
    '..dcg....',
    '.edb.....',
    'cb.......',
])
stamp(7,14,[
    '....ed...',
    '..fddcb..',
    '.edb.....',
    'cbc......',
    '.........',
])
# Shattered rib ends and vertebrae across the middle instead of
# whole ribcages. More heavily stained bones sit behind light chips.
stamp(13,14,[
    '.ed..c..',
    'dcbcdb..',
    '.c.edc..',
    '..b..c..',
    '....cb..',
])
stamp(21,15,[
    'dc.....',
    '.eb....',
    '..dd...',
    '...cbd.',
    '.....cb',
])
# A sideways fragment of cranium/cheek at the near edge: one shadowed
# recess and a ragged, broken edge, with no cartoon smile or full jaw.
stamp(12,19,[
    '..edc...',
    '.fehdb..',
    'edbajdc.',
    'dcabec..',
    '.edcb...',
    '..b.d...',
])
stamp(18,19,[
    '..ed.....',
    '.eedbb...',
    'dc.cdc...',
    '...bcdd..',
    '......cb.',
])
# Loose splinters are deliberately a few uneven lengths rather than
# isolated decorative noise. Keep most debris clustered around the heap.
stamp(2,7,['..dc','ddcb','cb..'])
stamp(27,4,['ed.','cdc','.b.'])
stamp(29,8,['...d','..dc','.dc.','cb..'])
stamp(3,19,['ed...','.cdd.','...cb'])
stamp(28,19,['...ed','..edb','.dc..','cb...'])
stamp(24,23,['ddc','.cb'])
stamp(34,12,['dc','b.'])
stamp(9,24,['ed','cb'])
im.save(ROOT/'abbey4/art/dungeon_props/bone_pile.png')
