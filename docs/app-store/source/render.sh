#!/bin/zsh
# Renders every frame. Edit copy in frames.html, then run this again.
cd "${0:A:h}"; OUT="${PWD:h}"; T=$(mktemp -d)
C="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
U="file://${PWD// /%20}/frames.html"
mkdir -p "$OUT/iphone-6.9" "$OUT/iphone-6.3" "$OUT/marketing"
shot(){ "$C" --headless=new --disable-gpu --hide-scrollbars --allow-file-access-from-files --user-data-dir="$T" --force-device-scale-factor=1 --virtual-time-budget=3000 --window-size=$2 --screenshot="$3" "$U?f=$1" >/dev/null 2>&1; }
n=(1-reciprocity 2-exposure-timer 3-films 4-flash 5-develop 6-developing-timer)
for i in {1..6}; do
  shot $i 1320,2868 "$OUT/iphone-6.9/$n[$i].png"
  sips -z 2622 1206 "$OUT/iphone-6.9/$n[$i].png" --out "$OUT/iphone-6.3/$n[$i].png" >/dev/null
done
shot wide 2400,1260 "$OUT/marketing/banner-2400x1260.png"
mkdir -p "$OUT/creative-assets"
shot header 3840,1646 "$OUT/creative-assets/header-3840x1646.png"
shot search 3840,2560 "$OUT/creative-assets/search-results-3840x2560.png"
mkdir -p "$OUT/ipad-13"
k=0; for x in reciprocity flash develop; do k=$((k+1)); shot ipad-$x 2064,2752 "$OUT/ipad-13/$k-$x.png"; done
