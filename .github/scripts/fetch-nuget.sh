set -euo pipefail
base="https://api.nuget.org/v3-flatcontainer/$1"
version=$(curl -fsSL "$base/index.json" | python3 -c 'import json,sys
v=[x for x in json.load(sys.stdin)["versions"] if x.startswith("10.0.26100.") and "-" not in x]
print(max(v,key=lambda x:[int(n) for n in x.split(".")]))')
echo "$1 $version" >&2
curl -fsSL -o "$RUNNER_TEMP/$2.nupkg" "$base/$version/$1.$version.nupkg"
unzip -q -o "$RUNNER_TEMP/$2.nupkg" 'c/*' -d "$RUNNER_TEMP/$2"
inc=$(ls -d "$RUNNER_TEMP/$2"/c/Include/10.*/ | head -1)
echo "$3=${inc%/}" >> "$GITHUB_ENV"
