#!/bin/zsh
# Deadhide : tous les rendus comparables (même caméra, même lumière pour A, B, C).
# zsh scripts/render_all.sh <dossier deadhide-visuals>
R=${1:A}
S=$R/scripts
for V in A B C; do
  mkdir -p $R/$V/renders
  for ST in Fresh Tanned; do
    st=${ST:l}
    for VIEW in front back; do
      blender -b --factory-startup -P $S/scene_worn.py -- --mask=$R/$V/textures/Deadhide_Mask_$ST.png \
        --poncho=$R/$V/textures/Deadhide_Poncho_$ST.png --view=$VIEW --size=480x640 --samples=64 \
        --out=$R/$V/renders/worn_${st}_$VIEW.png >/dev/null 2>&1 || echo "ÉCHEC $V $ST $VIEW"
    done
    blender -b --factory-startup -P $S/scene_worn.py -- --mask=$R/$V/textures/Deadhide_Mask_$ST.png \
      --poncho=$R/$V/textures/Deadhide_Poncho_$ST.png --view=face --hood=down --target=0,0,0.88 --ortho=0.36 \
      --size=420x420 --samples=64 --out=$R/$V/renders/head_${st}.png >/dev/null 2>&1 || echo "ÉCHEC tête $V $ST"
  done
  blender -b --factory-startup -P $S/scene_worn.py -- --mask=$R/$V/textures/Deadhide_Mask_Tanned.png \
    --poncho=$R/$V/textures/Deadhide_Poncho_Tanned.png --view=front --hood=down --size=480x640 --samples=64 \
    --out=$R/$V/renders/worn_tanned_hooddown_front.png >/dev/null 2>&1 || echo "ÉCHEC capuche $V"
done
mkdir -p $R/work/ref_renders
blender -b --factory-startup -P $S/scene_worn.py -- --zombie=1 --view=front --size=480x640 --samples=64 \
  --out=$R/work/ref_renders/zombie_front.png >/dev/null 2>&1 || echo "ÉCHEC zombie"
echo fini
