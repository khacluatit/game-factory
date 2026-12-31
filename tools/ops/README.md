# Công cụ dùng khi làm game qua CI (chạy từ gốc kho)

- `bash tools/ops/push.sh "thông điệp [ship:screenshots] [game:ZombieCamp]" 540`: commit, đẩy lên main, chờ CI. Kết quả ở /tmp/ci.out.
- Thẻ: `[ship:screenshots]` chụp máy ảo, `[ship:beta]` lên TestFlight, `[ship:testers]` xem bản mới nhất trên TestFlight, `[intel]` khi hết máy ARM.
- `bash tools/ops/ci.sh N`: chờ thêm N × 30 giây. Một lượt chụp mất 10 đến 30 phút, lệnh có hạn 10 phút thì gọi nhiều lần.
- `bash tools/ops/get.sh`: tải ảnh vào /tmp/sh, ghép /tmp/q0.png (ảnh màn hình) và /tmp/e0.png (lượt tự chơi). Kiểm tra giờ commit in ra để khỏi xem nhầm ảnh cũ.
- `camp.sh`, `night.sh`, `rules.sh`: đọc kết quả người chơi giả lập và kiểm thử luật.
- Chọn màn chụp trong `Games/ZombieCamp/game.env`: `SHOT_LIST`, `SHOT_DEVICE`, `SHOT_DEMO="75"` (tự chơi, có số khung hình), xóa DEVICE và DEMO sau khi dùng.
