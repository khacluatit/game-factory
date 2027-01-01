Mô hình 3D dựng bằng code (Three.js). kho.html xem khối và đóng gói; pack.mjs chạy nó bằng Chrome rồi ghi Resources/cast3d.bin và hatch3d.png. Đường dẫn trong pack.mjs là của máy làm việc, sửa lại khi dùng.

## Sửa hình và hiệu ứng (từ 0.8.5)
- `cast2.js`: 5 zombie mới và 15 món cảnh. `glsl.js`: shader gốc. Bàn thử: chạy `lab.mjs` với `lab.html`, `scene.js`.
- Sửa `glsl.js` xong thì chạy `metal.py` để sinh `Sources/Ink3DShaders.swift`, rồi `check.sh` để soát cú pháp.
- Xem trong app: `-shot fx -ink3D 1` (dừng hình giữa hiệu ứng). Quay phim: đặt `SHOT_VIDEO="boss fight"` trong `game.env`.
