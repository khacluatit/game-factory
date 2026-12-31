# chờ run của commit hiện tại và in kết quả
S=$(git -C ${GF:-$PWD} rev-parse HEAD); A=https://api.github.com/repos/khacluatit/game-factory
for i in $(seq 1 ${1:-18}); do sleep 30
 J=$(curl -s "$A/actions/runs?head_sha=$S"); R=$(echo "$J" | python3 -c "import json,sys;r=json.load(sys.stdin).get('workflow_runs',[]);r=[x for x in r if x['name']=='Ship game'];print(r[0]['id'],r[0]['status'],r[0]['conclusion']) if r else print('-','chua','-')")
 set -- $R; [ "$2" = completed ] && break; done
echo "$R"; [ "$1" = - ] && exit
curl -s "$A/actions/runs/$1/jobs" | python3 -c "
import json,sys
for j in json.load(sys.stdin)['jobs']:
  print(j['id']);[print(' ',s['conclusion'],s['name']) for s in j['steps'] if s['conclusion'] not in('skipped',)]
  open('/tmp/job','w').write(str(j['id']))"
curl -s "$A/check-runs/$(cat /tmp/job)/annotations?per_page=100" | python3 -c "
import json,sys
for a in json.load(sys.stdin): print(a['annotation_level'],a['path'],a['start_line'],a['message'][:600])"
