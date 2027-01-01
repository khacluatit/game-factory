# Bộ sinh khu phố 3D (mẫu trình duyệt, 01/01/2027)

Mẫu chạy: https://claude.ai/artifact/Esr77quZ6jtWBQTrNx2yZu
Kế hoạch chuyển vào game: D20 trong Project, phiếu ZC-29. Mã ở đây CHƯA nằm trong app.

- `city.js`: `build(seed, kiểu)` trả về lưới từng khối phố, vật cản, chỗ đốt lửa, chỗ để thùng. Cùng seed thì ra cùng khu.
- `nav.js`: lưới đường đi, tìm đường, trượt dọc tường.
- `ink.js`: shader nét chì của mẫu trại, thêm đèn phụ (`lamps`), khoét tường che nhân vật (`hole`), cửa sổ sáng đêm (kind 6), mức chi tiết (`detail`).
- `actors.js`, `cast.js`: nhân vật của mẫu trại. `main.js`: luật nhỏ, máy quay, nút bấm.
- `autoplay.js`: máy tự chơi 36 khu, dùng lại mỗi khi sửa `city.js`.

Chạy: mở một máy chủ tĩnh trong thư mục này, ví dụ `python3 -m http.server`, rồi vào `index.html`. Three.js 0.180 tải từ jsDelivr.
