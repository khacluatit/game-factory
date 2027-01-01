# Dựng cảnh 3D (ZC-29)

Mỗi cảnh viết riêng theo luật GD ở D15 mục 10. Không lấy một mẫu phố rồi đổi màu.

- `scene.js`: cảnh phố núi ải 3, gồm hộp, đồ vật, biển chữ, vật cản, đèn, chỗ để đồ kỷ niệm. `land.js`: địa hình; cùng công thức nằm ở `Sources/TownLogic.swift` và `Sources/TownShaders.swift`, đổi một chỗ phải đổi cả ba.
- Xem thử: mở máy chủ tĩnh trong thư mục này rồi vào `index.html`.
- Gói cho app: `python3 bake.py ../../Resources/phonui.bin <thư mục three/build>` (three 0.180, playwright).
- Trong app: `TownLogic` (đọc tệp, đường đi, luật dạo), `Town3D` và `TownShaders` (vẽ, chung khung với `Ink3D`), `Town` (giao diện). Kiểm luật: `Tests/town`.
- Chụp máy ảo: `-shot town`, `town_up`, `town_low`, `town_night`, `town_air`, `town_auto`.
