# Patronage review: September–December calendar slice

This research handoff covers all 122 September–December rows in `significant_saints_366_calendar.csv`. Detailed row-level results, source URLs, confidence, and replacement suggestions are in `patronage_review_sep_dec.csv`.

## Results

- 18 current entries have a Wikipedia patronage statement or clearly sourced Wikipedia section checked in this pass.
- 13 other current entries already have a patronage field and direct source page in the supplied Catholic-saints catalog; these are retained provisionally, without claiming independent Wikipedia verification.
- 22 entries without a usable patronage value have an unused same-date candidate in the strict male pre-1500 database whose catalog record contains `patron_raw`. These are suggestions only; their online identity and patronage still need checking before adoption.
- One additional same-date suggestion is Alypius (C1292) for November 26. Wikipedia lists patronage of infertile women/children, but the master database marks his gender unknown, so the male classification needs a source-backed override before adoption.
- 68 entries remain unresolved: the current record has no patronage claim, and no unused same-day option with an evidenced patronage was found in the checked pool.

## Identity safeguards

- The October 16 record C1318 is Ambrose of Cahors (d. 752), not Ambrose of Milan; Milan/beekeepers claims must not be copied onto him.
- The November 21 record C5002 is a hermit and bishop of Verona, not Benedictine Maurus of Glanfeuil or Maurus of Parentium.
- The December 28 record C146 is Anthony of Valeria, known as Anthony the Hermit (c. 468–520), not Anthony the Great (251–356). The latter's Wikipedia patronage should not be assigned to this namesake.
- The December 25 Peter is Blessed Peter the Venerable; this pass did not establish a patronage for him.

## Method and limits

Wikipedia was checked first for available article identities and explicit `Patronage` fields/sections. Claims were kept concise and linked to those pages. Existing catalog claims were retained as source-backed but provisional. For gaps, same-date replacement candidates were drawn only from the strict male pre-1500 database, excluded names/people already in the 366 roster, and required a non-empty non-numeric patronage field. These alternatives have not yet been individually corroborated on Wikipedia, so the CSV marks them as candidates rather than accepted replacements. No replacement is made by this review file alone.
