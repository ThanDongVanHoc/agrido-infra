# M1 · Tài khoản, xác thực và nhu cầu theo dõi

**Bàn giao** Nguyễn Trọng Hùng Phong · `phong`

## Hành vi và điểm vào

Người đọc đăng ký, đăng nhập, đổi tên hiển thị, đổi mật khẩu và chọn khu vực, ngành hàng, chủ đề. Vai trò được kiểm tra từ phiên tại backend. Web dùng cookie phiên HttpOnly. Client API có thể dùng Bearer với token phiên opaque. Người đọc đăng ký mới nhận vai trò `READER`. Phiên hết hạn hoặc đã thu hồi trả 401.

- Web có `/register`, `/login`, `/account` và `/preferences`.
- API có `POST /auth/register`, `POST /auth/login`, `POST /auth/logout`, `GET/PUT /auth/me`, `POST /auth/change-password`, `GET/PUT /preferences` và `GET /taxonomy`. Tiền tố API là `/api/v1`.
- Khôi phục mật khẩu đã tắt ở production. Case email dùng test adapter trong môi trường test riêng.

Backend nằm tại `src/modules/identity`, `src/modules/preferences`, `src/modules/taxonomy` và `src/platform/auth`. Web nằm tại `src/features/auth` và `src/features/live/session.tsx`. [Hợp đồng hiện tại](https://github.com/ThanDongVanHoc/agrido-backend/blob/af45fdbb3a5fc784943df0490cf6453f760d3165/contracts/openapi.json)

## Luồng test cho Phong

| ID | Thao tác | Kết quả mong đợi |
| --- | --- | --- |
| M1-T01 | Đăng ký email test mới trên staging. Kiểm `/account` rồi mở `/admin`. | Có phiên đọc. Trang quản trị thông báo tài khoản cần quyền admin. API quản trị trả 403 với phiên reader. |
| M1-T02 | Đăng nhập sai mật khẩu rồi nhập đúng. Đăng xuất và gọi lại `GET /auth/me` bằng phiên cũ. | Sai mật khẩu trả 401. Đăng nhập đúng mở được tài khoản. Phiên cũ trả 401 sau logout. |
| M1-T03 | Đổi tên hiển thị và lưu một khu vực cùng một chủ đề ở `/preferences`. Đăng nhập lại. | Tên và sở thích được giữ. Feed theo dõi áp dụng đúng lựa chọn khi có dữ liệu phù hợp. |
| M1-T04 | Đổi mật khẩu tài khoản test. Thử mật khẩu cũ và mật khẩu mới. | Chỉ mật khẩu mới đăng nhập được. Những phiên trước bị thu hồi theo chính sách của backend. |
| M1-T05 | Gửi một slug taxonomy không tồn tại qua API sở thích trên môi trường test. | Lệnh bị từ chối và giá trị đã lưu trước đó vẫn đọc được. |

Chạy `npm test`, `npm run test:db` và CI backend. Web có browser test phiên và sở thích trong `tests/browser/reader.spec.ts`. Bằng chứng gồm ảnh quyền reader, kết quả 401 sau logout và ảnh sở thích sau tải lại. [Quy trình làm việc](VPS-WORKFLOW.md)
