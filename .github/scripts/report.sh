log=$2
[ -s "$log" ] || log=$(ls -t build*/meson-logs/meson-log.txt 2>/dev/null | head -1)
[ -n "$log" ] || exit 0
text=$( { grep -E 'FAILED|error|Error|ERROR|undefined symbol|not found' "$log" | head -30; tail -12 "$log"; } | cut -c1-300 | sed 's/%/%25/g' | awk '{printf "%s%%0A", $0}')
echo "::error title=$1::$text"
