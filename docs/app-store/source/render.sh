#!/bin/zsh
# Renders the App Store images into ../<language>/. Edit the captions in frames.html.
# Screenshots go in <language>/ next to this script. A missing one falls back to en/.
#
#   ./render.sh                  every language and every set
#   ./render.sh fr es            only these languages
#   ./render.sh en iphone        only this set (iphone, ipad or marketing)
cd "${0:A:h}"; OUT="${PWD:h}"
C="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
U="file://${PWD// /%20}/frames.html"
langs=(); sets=()
for a in "$@"; do
  case $a in
    en|fr|es) langs+=$a ;;
    iphone|ipad|marketing) sets+=$a ;;
    *) echo "Unknown argument: $a"; exit 1 ;;
  esac
done
(( $#langs )) || langs=(en fr es)
(( $#sets )) || sets=(iphone ipad marketing)

# shot <language> <frame> <width,height> <file>
shot(){
  local T=$(mktemp -d)
  rm -f "$4"
  "$C" --headless=new --disable-gpu --hide-scrollbars --allow-file-access-from-files --user-data-dir="$T" --force-device-scale-factor=1 --virtual-time-budget=3000 --window-size=$3 --screenshot="$4" "$U?f=$2&lang=$1" >/dev/null 2>&1
  [[ -s "$4" ]] || echo "Failed: $4"
  rm -rf "$T"
}
# need <language> <screenshot>...
need(){ local l=$1 f; shift; for f in $@; do [[ -f $l/$f.png ]] || echo "$l: no $f.png, using en/$f.png"; done; }

n=(1-reciprocity 2-exposure-timer 3-films 4-flash 5-develop 6-developing-timer)
for l in $langs; do
  D="$OUT/$l"
  if (( $sets[(Ie)iphone] )); then
    need $l s1 s5 s3 s6 s7 s8
    mkdir -p "$D/iphone-6.9" "$D/iphone-6.3"
    for i in 1 2 3; do shot $l $i 1320,2868 "$D/iphone-6.9/$n[$i].png" & done; wait
    for i in 4 5 6; do shot $l $i 1320,2868 "$D/iphone-6.9/$n[$i].png" & done; wait
    for f in $n; do sips -z 2622 1206 "$D/iphone-6.9/$f.png" --out "$D/iphone-6.3/$f.png" >/dev/null; done
  fi
  if (( $sets[(Ie)ipad] )); then
    need $l ipad-reciprocity ipad-flash ipad-develop
    mkdir -p "$D/ipad-13"
    k=0; for x in reciprocity flash develop; do k=$((k+1)); shot $l ipad-$x 2064,2752 "$D/ipad-13/$k-$x.png" & done; wait
  fi
  if (( $sets[(Ie)marketing] )); then
    need $l s1 s7
    mkdir -p "$D/marketing" "$D/creative-assets"
    shot $l wide 2400,1260 "$D/marketing/banner-2400x1260.png" &
    shot $l header 3840,1646 "$D/creative-assets/header-3840x1646.png" &
    shot $l search 3840,2560 "$D/creative-assets/search-results-3840x2560.png" &
    wait
  fi
done
