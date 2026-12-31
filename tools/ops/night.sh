cd ${GF:-$PWD}; S=$(git rev-parse HEAD); A=https://api.github.com/repos/khacluatit/game-factory
for i in $(seq 1 ${1:-30}); do sleep 15; curl -s "$A/actions/runs?head_sha=$S" | python3 -c "
import json,sys
for x in json.load(sys.stdin)['workflow_runs']:
  if x['name']=='Personas': print(x['id'])" > /tmp/r; [ -s /tmp/r ] && curl -s $A/actions/runs/$(head -1 /tmp/r)/jobs | python3 -c "
import json,sys
for j in json.load(sys.stdin)['jobs']:
  if j['name']==('night'): print(j['id'],j['status'],j['conclusion'])" > /tmp/j; grep -q completed /tmp/j && break; done; cat /tmp/j
curl -s "$A/check-runs/$(cut -d' ' -f1 /tmp/j)/annotations" | python3 -c "
import json,sys
for a in json.load(sys.stdin):
  if 'Node.js' not in a['message'] and a['message'].strip(): print(a['message'].replace('|','\n') if a['annotation_level']!='failure' else 'LOI '+a['message'].replace('|','\n'))"
