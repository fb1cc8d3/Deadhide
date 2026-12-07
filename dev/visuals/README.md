# How the textures and icons were made

The look of the pieces (version A: grey dead skin, crude black cross stitches) was painted by these scripts, not by
hand. Nothing in them copies a texture of the game: they read the game's models and UV layout to paint new
textures on them.

| Script | What it does |
|---|---|
| `extract_refs.py` | copies the game's reference icons and textures needed to compare against (into a work folder, never into the mod) |
| `uvmap.py`, `prep_masks.py` | read the UV islands of the game's hockey mask and poncho models (`.x` files) and make the masks to paint on |
| `paint.py` | paints the fresh and tanned textures of the mask and the poncho (numpy), same UV layout as the game |
| `scene_worn.py` | Blender: poses the game's body with the pieces, bakes the ambient occlusion, renders the comparison pictures |
| `icons.py`, `pixelize.py` | Blender: renders the item and profession icons at 256 px, then reduces them to 32 px (64 px for the profession) in the game's icon style |
| `composite.py`, `manifest.py`, `pzimg.py`, `xfile.py`, `render_all.sh` | in-game-scale composites, the list of files, PNG and `.x` helpers, all renders in one go |

They run with Blender 5.3 (`blender -b --factory-startup -P <script> -- <options>`) and with Blender's Python for the
numpy scripts. `pz_style.py` (style score against the game's own pictures) comes from the author's documentation tools
and is not included. The results live in `mod/Contents/mods/Deadhide/42/media/textures/`.
