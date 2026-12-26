# Settlement editor controls

The Town and Village editors are paused, full-window workspaces distinct from the region's older decorative Map editor. Use the settlement-specific entry in **Escape → Navigation**. Each map has a local edit history and a persistent edition for this installation; the five village destinations share the same village layout. Returning without saving never writes a campaign.

| Tool | Interaction |
| --- | --- |
| Select | Click the visible part of an object. Drag it to a new ground position, preserving the point grabbed. Alt-click cycles overlapping opaque sprites. The selected footprint and ground anchor are marked. |
| Place | Select a native asset in the scrollable object palette; its translucent preview follows the pointer. Click to place; each click is one undoable operation. Search by typing, or use the category chooser. |
| Rotate | Left/Down or Right/Up arrows cycle genuine authored views. Rotation works on selected objects, placement previews, and a live drag. Fixed-view artwork has no fabricated rotations. |
| Paint | Choose dirt paths, cobbled roads, stone setts, or grass. Set the brush width in metres, then drag. Every stroke is one command, including an interpolated sweep through fast mouse movement. |
| Erase | Paint away edited terrain to restore the underlying authored material, retaining a reversible brush operation. |
| Camera | WASD or middle-button drag pans; the mouse wheel zooms around the cursor; Fit shows the complete extent. Dragging near the viewport edge pans gently so an object/path can extend beyond the current crop. |
| Snap | Snap to the metric half-metre lattice; Ctrl temporarily reverses snapping. Even fine placement aligns to the native two-world-unit texel grid. |
| Footprints | Optional display of the real collision regions. Preview and editing marks never become gameplay art. |
| History | Ctrl+Z undo; Ctrl+Y or Ctrl+Shift+Z redo. Ctrl+D duplicates; Delete removes the selected object except required destinations. Ctrl+F focuses the palette search. |
| Save/Return | Ctrl+S writes the validated edition. Return asks Save / Discard / Continue only when unsaved changes exist. Reset map requires confirmation and is reversible until saved. Escape first cancels a stroke/drag/placement or clears a selection; then requests return. |

The editor uses the actual native map pigment, camera-space painter ordering, atlas-region alpha picking, physical footprint records and the editable terrain/shadow compositor. Committed changes update collision and shadow registration, not just decorative positions. Dragging is a translucent preview until release, so a large silhouette does not force full terrain reprojection on each input event. Town drainage retains its water animation. Search **Low wicker fence** in the **Fences and walls** category for the new low woven 2 m panel. It places, rotates, casts native projected shade and collides like the original physical settlement assets; no default Village fencing is imposed. The editor navigation and controls follow common object and terrain workflows in [Tiled's object editing](https://doc.mapeditor.org/en/stable/manual/objects/) and [terrain tools](https://doc.mapeditor.org/en/stable/manual/editing-tile-layers/).

The UI test at [abbey4/tools/settlement_editor_ui_test.gd](../abbey4/tools/settlement_editor_ui_test.gd) checks the real GUI mouse/key path at 1280×720: alpha selection, one-command transform, palette and brush interactions, undo/redo, protected deletion, zoom/pan, overlapping selection, separate Town/Village, and explicit unsaved closure. With a graphical Compatibility renderer, run the same script with the argument -- --preview to capture settlement-editor-village-overview.png, settlement-editor-selection.png, settlement-editor-paint.png and settlement-editor-town-overview.png. The test deliberately discards all edits; it does not publish a map or alter the active expedition.
