# push.sh "thông điệp": đẩy, chờ; hết máy thì đẩy lại
cd ${GF:-$PWD}
for k in 1 2; do
  sed -i '/^# lượt /d' Games/ZombieCamp/game.env; echo "# lượt $(date +%d%H%M%S)" >> Games/ZombieCamp/game.env
  git add -A; git commit -qm "$1"; git push -q origin HEAD:main
  timeout ${2:-560} bash tools/ops/ci.sh 18 > /tmp/ci.out; grep -q "not acquired" /tmp/ci.out || break
done
grep -v "^  success" /tmp/ci.out
