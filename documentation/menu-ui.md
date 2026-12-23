# Shared menu visual system

Menus are charcoal grey with an antique-gold rim, gilded foliate borders and quatrefoil corner bosses and crisp original bitmap-serif lettering. The same small-text bitmap face is now used by the gameplay HUD, including world/location marker labels, calendar, interaction hints, loot labels and alternate arena styles; existing HUD artwork and geometry remain unchanged. The Town and Village location titles alone use the 40px Alagard display face; service markers, calendar and interaction hints retain the body font. The two-logical-pixel native texel pitch is the same as inventory item art. Frame and gauntlet images are authored at 44×44 and 20×12 native texels, then nearest-repeated 2×; the 20-logical-pixel corner slices of the frame remain fixed, while straight edges tile from a 24-native-texel repeat. Menus are opaque and the existing game's CRT pass remains unchanged.

`abbey4/menu_theme.gd` centralizes shared fonts, frame, controls, selected states, focus border and disabled states. `MenuTheme.make(size)` returns a theme; `MenuTheme.window(padding)` produces tiled-rim window style, and `MenuTheme.attach(control)` retains nearest texture sampling. Actionable buttons, tabs, lists and dropdowns use conventional warm charcoal/gold hover highlights, separately styled selection, disabled states, and keyboard focus. The previous gauntlet is archived as art/source only and is not referenced or drawn by live menus. Regular and compact pointed controls now use the exact same four-native-cell (8 logical px) taper, fixed ten-logical-pixel tiled nine-slice shoulders and two-logical-pixel texels. OptionButtons reserve 14 logical pixels on each text side, a 12-pixel right arrow gutter and a hand-authored native arrow; long labels ellipsize rather than touching a shoulder. The native PopupMenu reserves a 52-logical-pixel right gutter for a plain unboxed X at a constant 50% opacity (including hover), with a 32×28 invisible click target and 14px frame inset. It shares the first row's height rather than adding an empty header; item IDs, keyboard/ordinary selection and pointer preprocessing remain intact. Non-option context menus retain their normal panel margin. CheckBox checked/unchecked and disabled/radio glyphs are readable native gold outlined squares. `MenuTheme.dropdown_button()` and `dropdown_close_button()` also support custom multi-select layer panels.

The original pixel-serif glyph design is in `asset_sources/menu_ui/bake_menu_art.py` and generated `menu_glyphs.json`. `abbey4/tools/bake_menu_font.gd` bakes the 363 authored characters into a Godot FontFile, with independent caches for sizes 12–48. All small-size glyphs retain the full nine-row master rather than dropping stroke columns or rows; larger sizes are re-rasterized on the same two-pixel native grid. The bitmap font alone uses a fixed oversampling override of 1.0: Godot canvas scaling enlarges the authored texture, rather than requesting nonexistent dynamic rasterization caches at arbitrary viewport scale. This preserves text in maximized and fullscreen windows without changing HUD artwork or project-global scaling. Polish and common accented Latin letters are included; unsupported scripts fall back to the existing interface font. No operating-system glyph source is used for the authored Latin glyph set.

To regenerate from the repository root:

```powershell
py asset_sources/menu_ui/bake_menu_art.py
& $godot --headless --path abbey4 --script res://tools/bake_menu_font.gd
```

The actual game uses this theme in launcher/settings/navigation/item and enemy spawners, character creator and patron selector, equipment paper doll, expedition dialogs and pause/save slots, travel shop/prompt windows, camp, heraldry and Sprite Studio. Existing interaction, asset scales, slot layout and HUD artwork are preserved. Settings uses one window height across tabs; Navigation reclaims the hidden footer for its scrollable floor grid. Sprite Studio retains one fixed native pitch across equipped items, poses and body types. Wide Studio palettes use compact chips and retain the trailing continuous color picker; the Hair color label uses the identical explicit small-text face as adjacent labels.

`tools/menu_theme_test.gd` audits pixel grids, glyph coverage, selectable/disabled/conventional highlight behavior through real GUI events, and shared HUD font selection. Graphical mode renders menu screenshots from actual Godot controls. Creator patronage, equipment preview/navigation, heraldry bridge, surface travel, dungeon camp and Controls regression tests also exercise the themed screens.

## Medieval gilded ornament references

- [Metropolitan Museum of Art, Belles Heures: The Hours of the Virgin](https://blog.metmuseum.org/artofillumination/2010/03/24/the-hours-of-the-virgin/): narrow gilded bands set beside scrolling ivy/bryony and broader ornamental bands for important manuscript divisions.
- [Getty Museum, Initial B: Christ Enthroned and David Playing the Harp](https://www.getty.edu/art/collection/object/1GCBCD): intertwined acanthus shapes and muted late Gothic golden filigree.
- [Getty Museum, Initial F: Saint Michael and the Dragon](https://www.getty.edu/art/collection/object/1DSC9P): articulated pointed foliage with bead-like golden accents.

The original native-pixel window edge translates these visual characteristics into a repeating gold pigment stem, small leaf/berry clusters and punched quatrefoil corner accents. The inner charcoal remains flat and quiet for readable controls. No manuscript image or tracing is embedded in the game. The stronger ornamental edge is seven native rows wide; its 10-native-texel corner slices are fixed, and the window's content is inset clear of the decorated band.

`tools/menu_resize_test.gd` exercises the real launcher, settings, creator, heraldry, equipment, save slots, pause, trader and Sprite Studio at native and non-native resolutions. Graphical mode measures actual visible text glyph pixels and uses the disposable test window for fullscreen/maximize transitions. The viewport scaling regression was reproduced before the fix (non-native glyphs completely absent) and rechecked with the same renderer after the font-only oversampling override.


The Main Menu now opens Codex directly, reading the existing outcome ledger
through RunStore without starting an expedition or writing a save. Back and
Escape return to the launcher. Game Demo still opens the usual save-slot
submenu. `tools/ui_polish_test.gd` exercises both actual launcher actions,
save safety, label typography and palette fit for all three Studio bodies,
plain native/custom dropdown closing and the real surface/dungeon HUD font.


`tools/map_heading_close_test.gd` verifies the actual Town/Village heading and unchanged small text, native and custom popup X opacity at rest and on hover, and retained click behavior.
