cd ${GF:-$PWD}; S=$(git rev-parse HEAD); A=https://api.github.com/repos/khacluatit/game-factory
for i in $(seq 1 ${1:-25}); do sleep 15; curl -s "$A/actions/runs?head_sha=$S" | python3 -c "
import json,sys
for x in json.load(sys.stdin)['workflow_runs']:
  if x['name']=='Rules test': print(x['id'],x['status'],x['conclusion'])" > /tmp/r; grep -q completed /tmp/r && break; done; cat /tmp/r
J=$(curl -s $A/actions/runs/$(cut -d' ' -f1 /tmp/r)/jobs|python3 -c "import json,sys;print(json.load(sys.stdin)['jobs'][0]['id'])"); curl -s "$A/check-runs/$J/annotations" | python3 -c "
import json,sys
for a in json.load(sys.stdin):
  if 'Node.js' not in a['message']: print(a['annotation_level'],a['message'].replace('|','\n'))"
