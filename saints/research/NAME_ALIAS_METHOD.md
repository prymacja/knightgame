# Name matching research

## Proposed alias columns

Keep an alias table separate from saint records. Suggested fields are
`input_form`, `normalized_input`, `target_saint_id`, `relationship`,
`language_or_tradition`, `decision`, `evidence_url`, and `review_note`.

Store one target saint ID for every accepted alias. This prevents a spelling
from silently choosing among several saints with the same canonical name.
Keep human name entry separate from patron selection. After an accepted input
resolves to a canonical name, select the single assigned patron for that name.

## Matching rule

Accept a form automatically when a reputable name reference identifies it as
a full masculine linguistic equivalent or established alternate spelling of
a canonical saint name. Match after normalization for capitalization,
diacritics, and punctuation. Preserve the entered spelling for display. Do not
expand conventional diminutives such as Freddie, Fred, Harry, Jack, or Theo.
Do not use approximate string similarity to grant Christian-name status.

Arabic forms such as Ibrahim, Yusuf, and Musa are also used in Muslim naming.
They identify the same biblical figures as Abraham, Joseph, and Moses, and
Christian Arabs also use biblical names. Store the language tradition with
each alias so the game can explain the match. Muhammad is a separate name with
no Christian saint-name equivalent, so its spellings should remain outside the
Christian name pool.

Yahya is the Quranic name for John the Baptist. Yuhanna is the standard Arabic
Christian form of John. Keep Yahya as a review choice unless the game accepts
cross-religious figure equivalence. Treat Isa similarly for Jesus. Jesus is
a central sacred figure and should have a biblical-figure record, not a saint
or patron-saint record.

## Arthur caveat

The popular label “Saint Arthur of Glastonbury” appears to conflate two
figures. John Thorne, treasurer of Glastonbury Abbey, used Arthur as his
religious name and was martyred in 1539 with Abbot Richard Whiting and Roger
James. They were beatified in 1895. The evidence supports “Blessed John
Thorne, religious name Arthur,” rather than a canonized Saint Arthur. Keep an
Arthur-to-Thorne mapping under review. Do not put it in a saint-only list
unless the game explicitly includes blessed people and accepts religious
names as player-name matches.

Sources include the [Glastonbury Shrine account of the Blessed Glastonbury
martyrs](https://history.glastonburyshrine.co.uk/Hid-BlessedRichardWhiting.php),
[Catholic Online's entry for Blessed John Thorne](https://www.catholic.org/saints/saint.php?saint_id=4058),
and the [older historical discussion of Thorne's religious name](https://upload.wikimedia.org/wikipedia/commons/3/34/The_last_abbot_of_Glastonbury%2C_and_other_essays_%28IA_lastabbotofglast00gasq%29.pdf#page=96).

## Research sources

- [Luke and language forms](https://www.behindthename.com/name/luke), [Luca](https://www.behindthename.com/name/luca-1), and [Luka](https://www.behindthename.com/name/luka).
- [Mateo](https://www.behindthename.com/name/mateo), [Santiago](https://www.behindthename.com/name/santiago), and [Tiago](https://www.behindthename.com/name/tiago).
- [Austin](https://www.behindthename.com/name/austin) as a vernacular form of Augustine, also supported by the [Dictionary of Medieval Names from European Sources](https://dmnes.org/2017/1/name/Austin) and the [Middle English Texts Series discussion of St Austin](https://metseditions.org/read/94zK7v8ZUR2pNuWQgCVp7NuZpZmRX6jX).
- [Frederick](https://www.behindthename.com/name/frederick), its full language forms, and [Freddie](https://www.behindthename.com/name/freddie) as a diminutive.
- Arabic biblical-name forms include [Ibrahim](https://www.behindthename.com/name/ibrahim), [Yusuf](https://www.behindthename.com/name/yusuf), [Musa](https://www.behindthename.com/name/musa), [Yaqub](https://www.behindthename.com/name/yaqub), [Ishaq](https://www.behindthename.com/name/ishaq), [Nuh](https://www.behindthename.com/names/usage/arabic/substring/n), [Harun](https://www.behindthename.com/names/usage/arabic/origin/biblical-hebrew), and [Yahya](https://www.behindthename.com/name/yahya).
- [Muhammad](https://www.behindthename.com/name/muhammad) is a distinct name family rather than a form of a biblical saint name.

The CSV marks rows for the proposed aliases, rejection examples, and review
cases. `BIB_*` identifiers are placeholders for the biblical-person records
being added by the main builder.
