# Rescue characters

The character meshes, morphs, skeleton weights and selected garment, eye and hair assets are based on [MakeHuman's bundled CC0 assets](https://github.com/makehumancommunity/makehuman/blob/master/LICENSE.md#c-the-license-for-the-bundled-assets) and the [MakeHuman system assets pack](https://static.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html). The generator fits the garments to the younger proportions, paints repairs and wear, and exports only visible skin and clothed meshes. The game drives the simplified skeleton while the children wait, run and climb.

To rebuild, place base.obj, the caucasian-{female,male}-{child,young}.target files, default.mhskel and default_weights.mhw in a source directory. Use makehuman/data/3dobjs, makehuman/data/targets/macrodetails and makehuman/data/rigs from the MakeHuman repository. Extract the system asset pack into the source directory's system subdirectory, retaining its folder structure.

Run the following from the Godot project root with NumPy and Pillow installed.

```text
python art_source/dacha/build_rescue_characters.py .godot/rescue_assets .godot/rescue_models
godot --headless --script res://art_source/dacha/bake_rescue_characters.gd -- .godot/rescue_models
```
