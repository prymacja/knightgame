# Character Creator Preview

Open `character_creator_preview.html` directly in a browser. Keep its sibling CSS, JavaScript, and data files in the same folder. No server is required.

The name field checks the bundled male-saint catalog, biblical records, and accepted aliases. The 366-name list supplies the dice roll and takes priority when assigning a patron. Unrecognized names can continue after confirmation. Jesus is blocked explicitly. Arthur uses the documented Blessed John Thorne exception.

The cognomen field is read-only. Its dice roll combines the generic pool with terms unlocked by the selected portrait or tonsure. Other reputation terms remain excluded. Skin tone, hair color, hairstyle, beard style, and tonsure update the unlocked list. Beard color follows the hair-color choice. Gray or white hair unlocks the selected age-and-experience terms. The four tonsure-linked terms are The Pious, The Just, The Monk, and The Orant.

Ethnonym and complexion mappings follow the game design rules. The categorization workbook records historical meanings and cautions alongside each term. Coat of Arms remains a placeholder.

The preview displays a result on Continue. It does not save a character or integrate with the Godot game yet.

After updating the source CSVs, rebuild the local data bundle from this folder with `python generate_character_creator_data.py`.
