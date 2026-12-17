#!/usr/bin/env bash
# Runs menu (net, bt, power) and sway-status against fake nmcli, bluetoothctl and
# wmenu, whose output is copied from the real tools, and checks the exact commands
# each choice runs. Needs no radios, network or display: run it anywhere.
set -uo pipefail
D=$(cd "$(dirname "$0")" && pwd)/desktop/.local/bin
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export T LOG=$T/log
mkdir "$T/bin"
fails=0
ok() { echo "ok   $*"; }
bad() { echo "FAIL $*"; fails=$((fails + 1)); }
check() { # description, then a command that must succeed
    local d=$1
    shift
    if "$@"; then ok "$d"; else bad "$d"; fi
}
# One write per log line: stubs in one pipe (cliphist decode | wl-copy) run at once.
stub() { printf '#!/bin/sh\necho "$(basename "$0")$(printf " [%%s]" "$@")" >>"$LOG"\n%s\n' "$2" >"$T/bin/$1"; chmod +x "$T/bin/$1"; }

# wmenu: saves the list it was given, answers with the next line of $T/picks
# (none left: Escape). With -P it answers the password in $T/pw.
stub wmenu '
cat >"$T/menu.in"
case " $* " in *" -P "*) cat "$T/pw"; exit ;; esac
p=$(head -n 1 "$T/picks"); sed -i 1d "$T/picks"
[ -n "$p" ] || exit 1
grep -qxF -- "$p" "$T/menu.in" || { echo "wmenu: \"$p\" not offered" >>"$LOG"; exit 1; }
printf "%s\n" "$p"'
# nmcli -t -e no output, as NetworkManager 1.5x prints it.
stub nmcli '
case "$*" in
"-t -e no -f SIGNAL,IN-USE,SSID device wifi list")
    printf "%s\n" "72:*:Café: 5G" "54: :Open Net" "30: :Café: 5G" "20: :" ;;
"-t -e no -f NAME connection show")
    printf "%s\n" "Wired connection 1" "lo" "Café: 5G" ;;
"-t -e no -f DEVICE,TYPE,STATE,CONNECTION device") sed "s/^wifi:/wlan0:wifi:/; s/^ethernet:/eth0:ethernet:/; s/^loopback:/lo:loopback:/" "$T/nmdev" ;;
--ask*) echo "stdin: $(cat)" >>"$LOG" ;;
esac'
# bluetoothctl with the adapter state in $T/bt: none, off or on.
stub bluetoothctl '
case "$(cat "$T/bt"):$*" in
none:show) echo "No default controller available"; exit 1 ;;
none:*) echo "No default controller available" ;;
off:show) printf "Controller 11:22:33:44:55:66 (public)\n\tPowered: no\n" ;;
*:show) printf "Controller 11:22:33:44:55:66 (public)\n\tPowered: yes\n" ;;
*:"power on") echo on >"$T/bt" ;;
*:"devices Connected") echo "Device AA:AA:AA:AA:AA:01 WH-1000XM4" ;;
*:"devices Paired") printf "%s\n" "Device AA:AA:AA:AA:AA:01 WH-1000XM4" "Device AA:AA:AA:AA:AA:02 MX Master 3" ;;
*:devices) printf "%s\n" "Device AA:AA:AA:AA:AA:01 WH-1000XM4" "Device AA:AA:AA:AA:AA:02 MX Master 3" "Device AA:AA:AA:AA:AA:03 JBL Go 3" ;;
esac'
# wpctl: status as WirePlumber 0.5 prints it on this laptop with headphones connected
stub wpctl 'case $1 in status) cat "$T/wpstatus" ;; get-volume) echo "Volume: 0.40" ;; esac'
cat >"$T/wpstatus" <<'EOF'
PipeWire 'pipewire-0' [1.6.12, arnas@thinkpad, cookie:2930423419]
 └─ Clients:
        33. WirePlumber                         [1.6.12, arnas@thinkpad, pid:1201]

Audio
 ├─ Devices:
 │      42. Family 17h/19h HD Audio Controller  [alsa]
 │      43. Renoir Radeon High Definition Audio Controller [alsa]
 │      90. WH-1000XM4                          [bluez5]
 │  
 ├─ Sinks:
 │  *   46. Family 17h/19h HD Audio Controller Speaker [vol: 0.40]
 │      48. Renoir Radeon HDMI / DisplayPort 1 Output [vol: 1.00]
 │      91. WH-1000XM4                          [vol: 0.55 MUTED]
 │  
 ├─ Sources:
 │  *   47. Family 17h/19h HD Audio Controller Digital Microphone [vol: 1.00]
 │  
 ├─ Filters:
 │  
 └─ Streams:
        95. librewolf
             96. output_FL       > Family:playback_FL	[active]

Video
 ├─ Devices:
 │      60. Integrated Camera                   [v4l2]
 │  
 ├─ Sinks:
 │  
 ├─ Sources:
 │  *   61. Integrated Camera (V4L2)
 │  
 └─ Streams:

Settings
 └─ Default Configured Devices:
EOF
# lsblk -P: the internal disk, a USB stick to mount, a mounted SD card reader
stub lsblk '
case "$*" in
-pnPo*) cat "$T/lsblk" ;;
"-no MOUNTPOINT /dev/sdb1") echo "/run/media/arnas/TEST USB" ;;
"-lnpo NAME /dev/sdc") echo /dev/sdc ;;
esac'
cat >"$T/lsblk" <<'EOF'
NAME="/dev/nvme0n1" TYPE="disk" TRAN="nvme" HOTPLUG="0" FSTYPE="" SIZE="476.9G" MOUNTPOINT="" LABEL=""
NAME="/dev/nvme0n1p1" TYPE="part" TRAN="nvme" HOTPLUG="0" FSTYPE="vfat" SIZE="1G" MOUNTPOINT="/boot" LABEL=""
NAME="/dev/mapper/root" TYPE="crypt" TRAN="" HOTPLUG="0" FSTYPE="btrfs" SIZE="475.9G" MOUNTPOINT="/" LABEL="void"
NAME="/dev/sdb" TYPE="disk" TRAN="usb" HOTPLUG="0" FSTYPE="" SIZE="29.3G" MOUNTPOINT="" LABEL=""
NAME="/dev/sdb1" TYPE="part" TRAN="usb" HOTPLUG="0" FSTYPE="exfat" SIZE="29.3G" MOUNTPOINT="" LABEL="TEST USB"
NAME="/dev/sdc" TYPE="disk" TRAN="usb" HOTPLUG="1" FSTYPE="vfat" SIZE="1.9G" MOUNTPOINT="/run/media/arnas/CAM" LABEL="CAM"
EOF
# rec: a recording runs while $T/recording exists
stub pkill '[ "$1" != -INT ] || [ -e "$T/recording" ]'
stub pgrep '[ -e "$T/recording" ]'
# slurp: $T/cancel makes it an Escape
stub slurp '[ ! -e "$T/cancel" ] || exit 1; echo "0,0 640x480"'
# grim: writes a fake picture to the path it was given (the last argument)
stub grim 'for f; do :; done; echo png >"$f"'
for c in udisksctl foot wf-recorder; do stub $c ''; done
export TERMINAL= # menus fall back to foot
# swaymsg -p -t get_outputs as sway 1.11 prints it (mode lists cut), from $T/outputs
stub swaymsg '[ "$*" != "-p -t get_outputs" ] || cat "$T/outputs"'
stub cliphist 'case $1 in list) printf "12\thello world\n11\tsecond\n" ;; decode) echo "stdin: $(cat)" >>"$LOG" ;; esac'
# pactl list cards as pipewire-pulse prints it for Bluetooth headphones (cut down)
stub pactl '
case "$*" in
"list cards short") printf "85\tbluez_card.AA_AA_AA_AA_AA_01\tmodule-bluez5-device.c\n" ;;
"list cards") cat "$T/cards" ;;
esac'
cat >"$T/cards" <<'EOF'
Card #84
	Name: alsa_card.pci-0000_05_00.6
	Profiles:
		off: Off (sinks: 0, sources: 0, priority: 0, available: yes)
		HiFi: Play HiFi quality Music (sinks: 2, sources: 2, priority: 0, available: yes)
	Active Profile: HiFi
Card #85
	Name: bluez_card.AA_AA_AA_AA_AA_01
	Driver: module-bluez5-device.c
	Properties:
		device.description = "WH-1000XM4"
	Profiles:
		off: Off (sinks: 0, sources: 0, priority: 0, available: yes)
		a2dp-sink-sbc: High Fidelity Playback (A2DP Sink, codec SBC) (sinks: 1, sources: 0, priority: 18, available: yes)
		a2dp-sink-sbc_xq: High Fidelity Playback (A2DP Sink, codec SBC-XQ) (sinks: 1, sources: 0, priority: 17, available: yes)
		a2dp-sink: High Fidelity Playback (A2DP Sink, codec AAC) (sinks: 1, sources: 0, priority: 19, available: yes)
		a2dp-sink-ldac: High Fidelity Playback (A2DP Sink, codec LDAC) (sinks: 1, sources: 0, priority: 20, available: yes)
		a2dp-sink-aptx_hd: High Fidelity Playback (A2DP Sink, codec aptX HD) (sinks: 1, sources: 0, priority: 21, available: no)
		headset-head-unit-cvsd: Headset Head Unit (HSP/HFP, codec CVSD) (sinks: 1, sources: 1, priority: 1, available: yes)
		headset-head-unit: Headset Head Unit (HSP/HFP, codec mSBC) (sinks: 1, sources: 1, priority: 2, available: yes)
	Active Profile: a2dp-sink-ldac
	Ports:
		headset-output: Headset (type: Headset, priority: 0, latency offset: 0 usec, availability unknown)
EOF
for c in loginctl gtklock gdbus wl-copy; do stub $c ''; done
export PATH=$T/bin:$PATH
export POWER_SUPPLY=$T/ps
mkdir -p "$T/ps/BAT0"
battery() { echo "$1" >"$T/ps/BAT0/capacity"; echo "$2" >"$T/ps/BAT0/status"; }
printf '%s\n' "wifi:connected:Café: 5G" "ethernet:unavailable:" "loopback:connected (externally):lo" >"$T/nmdev"

# menu <args>, choosing the given lines in turn
run() {
    printf '%s\n' "${PICKS[@]}" >"$T/picks"
    : >"$LOG"
    timeout 10 sh "$D/menu" "$@" </dev/null
}
logged() { grep -qxF -- "$1" "$LOG"; }
offered() { [ "$(cat "$T/menu.in")" = "$1" ]; }

echo none >"$T/bt"
: >"$T/pw"

PICKS=()
run net
check "net: Wi-Fi by signal, ':' in names kept, duplicates and hidden SSIDs dropped" offered "wifi  72* Café: 5G
wifi  54  Open Net
wifi rescan"
check "net: Escape changes nothing" bash -c '! grep -qE "\[(up|down|connect)\]" "$LOG"'

PICKS=("wifi  72* Café: 5G")
run net
check "net: saved network comes up by its profile" logged "nmcli [connection] [up] [id] [Café: 5G]"
check "net: bar refreshed" logged "pkill [-USR1] [-x] [sway-status]"

PICKS=("wifi  54  Open Net")
echo 'hunter2 pass' >"$T/pw"
run net
check "net: new network gets its password on stdin" bash -c 'grep -qxF "nmcli [--ask] [device] [wifi] [connect] [Open Net]" "$LOG" && grep -qxF "stdin: hunter2 pass" "$LOG"'
check "net: password never in a command line" bash -c '! grep "^[a-z]* \[" "$LOG" | grep -q hunter2'
: >"$T/pw"
run net
check "net: open network, empty password, joins without --ask" logged "nmcli [device] [wifi] [connect] [Open Net]"

PICKS=()
run audio
check "audio: outputs then inputs, defaults starred, video and streams left out" offered "out Family 17h/19h HD Audio Controller Speaker *  (#46)
out Renoir Radeon HDMI / DisplayPort 1 Output  (#48)
out WH-1000XM4  (#91)
in Family 17h/19h HD Audio Controller Digital Microphone *  (#47)"
PICKS=("out WH-1000XM4  (#91)")
run audio
check "audio: a pick becomes the default" logged "wpctl [set-default] [91]"

PICKS=()
run usb
check "usb: USB disks only (also on a \"fixed\" port); mount, unmount, eject" offered "eject /dev/sdb 29.3G
mount /dev/sdb1 29.3G TEST USB
unmount /dev/sdc /run/media/arnas/CAM
eject /dev/sdc 1.9G"
PICKS=("mount /dev/sdb1 29.3G TEST USB")
run usb
check "usb: mount through udisks, then lf in the mountpoint" bash -c 'grep -qxF "udisksctl [mount] [-b] [/dev/sdb1]" "$LOG" && grep -qxF "foot [lf] [/run/media/arnas/TEST USB]" "$LOG"'
PICKS=("eject /dev/sdc 1.9G")
run usb
check "usb: eject powers the disk off" logged "udisksctl [power-off] [-b] [/dev/sdc]"

: >"$LOG"
HOME=$T timeout 5 sh "$D/rec"
check "rec: records the picked region to ~/visual" bash -c 'grep -qE "^wf-recorder \[-g\] \[0,0 640x480\] \[-f\] \[$0/visual/[0-9T:-]+\.mp4\]$" "$LOG"' "$T"
touch "$T/recording"
: >"$LOG"
HOME=$T timeout 5 sh "$D/rec"
check "rec: run again, stops it" bash -c 'grep -qxF "pkill [-INT] [-x] [wf-recorder]" "$LOG" && ! grep -q ^wf-recorder "$LOG"'

: >"$LOG"
HOME=$T timeout 5 sh "$D/shot"
check "shot: every screen saved to ~/visual/screenshots, then copied" bash -c 'grep -qE "^grim \[$0/visual/screenshots/[0-9T:-]+\.png\]$" "$LOG" && grep -qxF "wl-copy [-t] [image/png]" "$LOG" && grep -qx png "$0"/visual/screenshots/*.png' "$T"
rm -r "$T/visual/screenshots"
: >"$LOG"
HOME=$T timeout 5 sh "$D/shot" region
check "shot region: the picked region" bash -c 'grep -qE "^grim \[-g\] \[0,0 640x480\] \[$0/visual/screenshots/[0-9T:-]+\.png\]$" "$LOG" && grep -q ^wl-copy "$LOG"' "$T"
rm -r "$T/visual/screenshots"
touch "$T/cancel"
: >"$LOG"
HOME=$T timeout 5 sh "$D/shot" region
check "shot region: Escape saves and copies nothing" bash -c '! grep -qE "^(grim|wl-copy)" "$LOG" && [ -z "$(ls "$0/visual/screenshots")" ]' "$T"
rm "$T/cancel"

PICKS=()
run bt
check "bt: no adapter says so and does nothing else" bash -c '[ "$(cat "$T/menu.in")" = "no Bluetooth adapter" ] && [ "$(grep -c "^bluetoothctl" "$LOG")" = 1 ]'

echo off >"$T/bt"
PICKS=("power on")
run bt
check "bt: adapter off offers power on, then the device list" bash -c 'grep -qxF "bluetoothctl [power] [on]" "$LOG" && grep -qx scan "$T/menu.in"'

PICKS=()
run bt
check "bt: connected to disconnect, paired to connect, then scan and power off" offered "disconnect AA:AA:AA:AA:AA:01 WH-1000XM4
connect AA:AA:AA:AA:AA:02 MX Master 3
codec
scan
power off"

PICKS=("connect AA:AA:AA:AA:AA:02 MX Master 3")
run bt
check "bt: connect by MAC" logged "bluetoothctl [connect] [AA:AA:AA:AA:AA:02]"

PICKS=("scan" "pair AA:AA:AA:AA:AA:03 JBL Go 3")
run bt
check "bt: scan offers only unpaired devices" offered "pair AA:AA:AA:AA:AA:03 JBL Go 3"
check "bt: scan, then pair, trust, connect in that order" bash -c 'grep -E "\[(scan|pair|trust|connect)\]" "$LOG" | tr "\n" " " |
    grep -qxF "bluetoothctl [--timeout] [10] [scan] [on] bluetoothctl [--agent] [NoInputNoOutput] [pair] [AA:AA:AA:AA:AA:03] bluetoothctl [trust] [AA:AA:AA:AA:AA:03] bluetoothctl [connect] [AA:AA:AA:AA:AA:03] "'

PICKS=("codec")
run bt
check "bt: codec lists each available profile, the active one starred, other cards left out" offered "music SBC  (a2dp-sink-sbc @ AA_AA_AA_AA_AA_01)
music SBC-XQ  (a2dp-sink-sbc_xq @ AA_AA_AA_AA_AA_01)
music AAC  (a2dp-sink @ AA_AA_AA_AA_AA_01)
music LDAC *  (a2dp-sink-ldac @ AA_AA_AA_AA_AA_01)
calls CVSD  (headset-head-unit-cvsd @ AA_AA_AA_AA_AA_01)
calls mSBC  (headset-head-unit @ AA_AA_AA_AA_AA_01)"
PICKS=("codec" "calls mSBC  (headset-head-unit @ AA_AA_AA_AA_AA_01)")
run bt
check "bt: codec switch sets that profile on that card" logged "pactl [set-card-profile] [bluez_card.AA_AA_AA_AA_AA_01] [headset-head-unit]"

PICKS=("suspend")
run power
check "power: suspend through loginctl" logged "loginctl [suspend]"

PICKS=("charge to 100%")
echo 80 >"$T/ps/BAT0/charge_control_end_threshold"
run power
check "power: limit at 80% offers a full charge, which lifts it" bash -c 'grep -qx "charge to 100%" "$T/menu.in" && [ "$(cat "$T/ps/BAT0/charge_control_end_threshold")" = 100 ]'
PICKS=("charge limit 80%")
run power
check "power: at 100% offers the limit back" bash -c '[ "$(cat "$T/ps/BAT0/charge_control_end_threshold")" = 80 ]'
rm "$T/ps/BAT0/charge_control_end_threshold"

export PLATFORM_PROFILE=$T/profile CPU_BOOST=$T/boost
echo balanced >"$T/profile"
echo "low-power balanced performance" >"$T/profile_choices"
echo 1 >"$T/boost"
PICKS=("power mode: balanced" "low-power")
run power
# (wmenu's stub only answers lines it was offered, so "power mode: balanced" was shown)
check "power: mode shows the current one, offers the firmware's choices, low-power turns boost off" bash -c '[ "$(cat "$0/menu.in")" = "$(printf "low-power\nbalanced\nperformance")" ] && [ "$(cat "$0/profile")" = low-power ] && [ "$(cat "$0/boost")" = 0 ]' "$T"
PICKS=("power mode: low-power" "performance")
run power
check "power: performance turns boost back on" bash -c '[ "$(cat "$0/profile")" = performance ] && [ "$(cat "$0/boost")" = 1 ]' "$T"
chmod a-w "$T/profile"
PICKS=()
run power
check "power: no mode entry when the profile isn't writable" bash -c '! grep -q "^power mode" "$0/menu.in"' "$T"
rm -f "$T/profile" "$T/profile_choices" "$T/boost"
unset PLATFORM_PROFILE CPU_BOOST

# xdg-open: what each kind of file or link opens in
for c in librewolf imv mpv; do stub $c ''; done
stub setsid 'shift; exec "$@"'
mkdir -p "$T/open/a dir"
echo text >"$T/open/notes.txt"
printf '\211PNG\r\n\032\n\0\0\0\rIHDR\0\0\0\1\0\0\0\1\10\2\0\0\0' >"$T/open/p.png"
printf 'RIFF\044\0\0\0WAVEfmt \020\0\0\0\1\0\1\0\104\254\0\0\210\130\1\0\2\0\20\0data\0\0\0\0' >"$T/open/s.wav"
printf '%%PDF-1.4\n%%\342\343\317\323\n' >"$T/open/d.pdf"
xo() { : >"$LOG"; EDITOR=nvim BROWSER=librewolf TERMINAL= sh "$D/xdg-open" "$@"; }
xo https://example.org/a?b=1
check "xdg-open: a link goes to LibreWolf" logged "librewolf [https://example.org/a?b=1]"
xo "$T/open/p.png"
check "xdg-open: an image goes to imv" logged "imv [$T/open/p.png]"
xo "$T/open/s.wav"
check "xdg-open: audio goes to mpv" logged "mpv [--] [$T/open/s.wav]"
xo "file://$T/open/notes.txt"
check "xdg-open: a file:// text file goes to nvim in foot" logged "foot [nvim] [--] [$T/open/notes.txt]"
xo "$T/open/d.pdf"
check "xdg-open: a PDF goes to LibreWolf" logged "librewolf [$T/open/d.pdf]"
xo "$T/open/a dir"
check "xdg-open: a folder goes to lf in foot" logged "foot [lf] [$T/open/a dir]"
check "xdg-open: a missing file fails and opens nothing" bash -c ': >"$LOG"; ! sh "$0/xdg-open" /nonexistent 2>/dev/null && [ ! -s "$LOG" ]' "$D"

# Laptop panel listed second on purpose: the menu puts eDP first.
cat >"$T/outputs" <<'EOF'
Output DP-3 'Dell Inc. DELL U2723QE 1234' (focused)
  Current mode: 2560x1440 @ 59.951 Hz
  Power: on
  Position: 0,0
  Scale factor: 1.000000
  Available modes:

Output eDP-1 'AU Optronics 0xD291 Unknown'
  Current mode: 1920x1080 @ 60.020 Hz
  Power: on
  Position: 2560,0
  Scale factor: 1.250000
  Available modes:
EOF
PICKS=()
run display
check "display: per external, extend right/left or only it, then laptop only" offered "extend DP-3 right
extend DP-3 left
only DP-3
laptop only"
PICKS=("extend DP-3 right")
run display
check "display: extend right puts DP-3 at the laptop's logical width (1920/1.25)" logged "swaymsg [output eDP-1 pos 0 0; output DP-3 pos 1536 0]"
PICKS=("extend DP-3 left")
run display
check "display: extend left puts the laptop after DP-3" logged "swaymsg [output DP-3 pos 0 0; output eDP-1 pos 2560 0]"
PICKS=("only DP-3")
run display
check "display: only DP-3 turns the panel off" logged "swaymsg [output DP-3 enable; output eDP-1 disable]"
PICKS=("laptop only")
run display
check "display: laptop only turns DP-3 off" bash -c 'grep -qxF "swaymsg [output eDP-1 enable]" "$LOG" && grep -qxF "swaymsg [output DP-3 disable]" "$LOG"'
printf '%s\n' "Output eDP-1 'AU Optronics 0xD291 Unknown' (focused)" "  Current mode: 1920x1080 @ 60.020 Hz" >"$T/outputs"
PICKS=()
run display
check "display: one display says so" offered "no external display"

PICKS=("$(printf '12\thello world')")
run clip
check "clip: history newest first, then wipe" offered "$(printf '12\thello world\n11\tsecond\nwipe history')"
check "clip: a pick is decoded back into the clipboard" bash -c 'grep -qxF "$(printf "stdin: 12\thello world")" "$LOG" && grep -q "^wl-copy" "$LOG"'
PICKS=("wipe history")
run clip
check "clip: wipe" logged "cliphist [wipe]"

# The bar: swaybar's JSON protocol, one array per second after the header.
stub iw '[ "$*" = "dev wlan0 link" ] && printf "Connected to aa:bb\n\tsignal: -56 dBm\n"'
stub xbps-install 'cat "$T/xbps"'
: >"$T/xbps"
echo 52000 >"$T/temp"
export CPU_TEMP=$T/temp UPDATES=$T/updates
bar() { : >"$LOG"; timeout 2 sh "$D/sway-status" | sed -n 3p; }
# a bar line without the reading colours (digits white, units and names in the
# accent), so values read as text: "vol</span> 40%"; red and dim spans stay
plain() { printf '%s' "$1" | sed "s/<span color='#\(ffffff\|9370db\)'>\([^<]*\)<\/span>/\2/g"; }
battery 64 Discharging
line=$(bar)
check "bar: recording in red, Wi-Fi name with ':' and signal, volume, mic, CPU temperature, load, memory, disk, battery, dim labels ($line)" bash -c '[[ $0 == "[{\"full_text\":\"<span color='"'#ff5555'"'>rec</span>\""*"net</span> Café: 5G -56dBm\""*"vol</span> 40%\""*"mic</span> 40%\""*"cpu</span> 52°C\""*"load</span> "[0-9]*"mem</span> "[0-9]*.[0-9]G*"disk</span> "[0-9]*G*"bat</span> 64%\""* ]]' "$(plain "$line")"
check "bar: readings' digits white, units in the accent" bash -c '[[ $0 == *"vol</span> <span color='"'#ffffff'"'>40</span><span color='"'#9370db'"'>%</span>"* ]]' "$line"
check "bar: no updates block when nothing is pending, and the check ran" bash -c '[[ $0 != *updates* ]] && grep -qxF "xbps-install [-Mun]" "$1"' "$line" "$LOG"
printf '%s\n' a b c >"$T/xbps"
bar >/dev/null
line=$(bar)
check "bar: pending updates counted, in red" bash -c '[[ $0 == *"updates</span> <span color='"'#ff5555'"'>3</span>"* ]]' "$line"
: >"$T/xbps"; rm -f "$T/updates"
echo 95000 >"$T/temp"
line=$(bar)
check "bar: CPU at 95°C in red" bash -c '[[ $0 == *"cpu</span> <span color='"'#ff5555'"'>95°C</span>"* ]]' "$line"
echo 52000 >"$T/temp"
echo 30000000 >"$T/ps/BAT0/energy_now"; echo 50000000 >"$T/ps/BAT0/energy_full"; echo 7100000 >"$T/ps/BAT0/power_now"
line=$(bar)
check "bar: battery time left and power draw while discharging" bash -c '[[ $0 == *"bat</span> 64% 4:13 7.1W\""* ]]' "$(plain "$line")"
battery 64 Charging
line=$(bar)
check "bar: battery time to full while charging" bash -c '[[ $0 == *"bat</span> 64%+ 2:49 7.1W\""* ]]' "$(plain "$line")"
rm "$T/ps/BAT0/energy_now" "$T/ps/BAT0/energy_full" "$T/ps/BAT0/power_now"
battery 64 Discharging
rm "$T/recording"
printf '%s\n' 'wifi:connected:Joe'"'"'s "Net" \ 2' >"$T/nmdev"
line=$(bar)
check "bar: quotes and backslashes in names escaped" bash -c '[[ $0 == *"Joe'"'"'s \\\"Net\\\" \\\\ 2"* ]]' "$line"
printf '%s\n' 'wifi:connected:<b>Tom & Jerry</b>' >"$T/nmdev"
line=$(bar)
check "bar: markup in names shown as text, not applied" bash -c '[[ $0 == *"net</span> &lt;b&gt;Tom &amp; Jerry&lt;/b&gt; -56dBm\""* ]]' "$(plain "$line")"
printf '%s\n' "wifi:connected:Café: 5G" >"$T/nmdev"
battery 15 Discharging
line=$(bar)
check "bar: the clock labelled date, ISO time, digits white and -T: in the accent" bash -c '[[ $(sed "s/<span color=.#\(ffffff\|9370db\).>\([^<]*\)<\/span>/\2/g" <<<"$0") =~ date\</span\>\ [0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}\" ]] && [[ $0 == *"<span color='"'#9370db'"'>T</span><span color='"'#ffffff'"'>"* ]]' "$(bar)"
check "bar: battery red at 15%, no notification yet" bash -c '[[ $0 == *"bat</span> <span color='"'#ff5555'"'>15%</span>\""* ]] && ! grep -q ^gdbus "$LOG"' "$line"
battery 9 Discharging
bar >/dev/null
check "bar: 9% sends one critical notification, no suspend" bash -c '[ "$(grep -c "^gdbus.*\[Battery 9%\]" "$LOG")" = 1 ] && ! grep -q "^loginctl" "$LOG"'
battery 4 Discharging
bar >/dev/null
check "bar: 4% suspends once" bash -c '[ "$(grep -c "^loginctl \[suspend\]" "$LOG")" = 1 ]'
battery 4 Charging
line=$(bar)
check "bar: charging at 4% is neither red nor suspended" bash -c '[[ $0 == *"bat</span> 4%+\""* ]] && ! grep -q "^loginctl" "$LOG"' "$(plain "$line")"

# Volume key: osd records it, the bar shows its name and a line 45% of (1280 - 200) px
XDG_RUNTIME_DIR=$T sh "$D/osd" vol up
check "osd: volume level recorded, bar woken" bash -c '[ "$(cat "$0/osd")" = "volume 40 40%" ] && grep -qxF "pkill [-USR1] [-x] [sway-status]" "$1"' "$T" "$LOG"
echo "volume 45 45%" >"$T/osd"
line=$(XDG_RUNTIME_DIR=$T bar)
check "bar: volume key shows its name and a line across the width in the accent" bash -c '[[ $0 == "[{\"full_text\":\"<span color='"'#666666'"'>volume</span>\""*"\"min_width\":486,\"background\":\"#9370db\""*"\"min_width\":594,\"background\":\"#262626\""*"\"full_text\":\"45%\""* ]]' "$line"

echo
if [ "$fails" = 0 ]; then echo "all menu checks passed"; else echo "$fails menu check(s) failed"; fi
[ "$fails" = 0 ]
