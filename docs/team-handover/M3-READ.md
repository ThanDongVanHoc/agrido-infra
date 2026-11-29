# M3 · Tra cứu, đọc và lưu thông tin

**Bàn giao** Nguyễn Chí Tính · `tinh`

## Hành vi và điểm vào

Người đọc vào trang nhất hoặc `/news` để duyệt và tìm bài theo từ khóa và nhãn. Chi tiết bài hiện tóm tắt, văn bản, nguồn và audio khi đã phát hành cùng bài. Tài khoản reader có feed theo dõi và có thể lưu bài. Điều kiện công khai dùng chung cho danh sách, chi tiết, lưu bài và đường audio.

- Danh sách và chi tiết dùng `GET /articles` và `GET /articles/{id}`.
- Feed theo dõi dùng `GET /me/feed`. Danh sách đã lưu dùng `GET /me/bookmarks`; lưu hoặc bỏ lưu qua `PUT/DELETE /me/bookmarks/{slug}`.
- Backend có `src/modules/articles` và `src/modules/library`. Web có `src/features/live/reader.tsx` và `src/app/(public)/articles/[id]/page.tsx`.

Mốc đọc thật [World Bank · Giá cà phê và gạo](https://agrido.id.vn/articles/gia-ca-phe-robusta-va-gao-viet-nam-5-tam-thang-10-2026-theo-world-bank-pink-sheet-45fc3e1c-48bc-4cda-90c5-022185404611).

## Luồng test cho Tính

| ID | Môi trường | Thao tác | Kết quả mong đợi |
| --- | --- | --- | --- |
| M3-T01 | Staging hoặc production đọc | Tìm `ca phe` và `cà phê` ở trang Tin. Mở một bài và bấm nguồn gốc. | Tìm không dấu vẫn đối chiếu được từ khóa tiếng Việt. Bài và link nguồn đúng. |
| M3-T02 | Staging | Kết hợp từ khóa, khu vực hoặc ngành hàng. Đổi lọc và đổi trang nếu có trang tiếp. | Danh sách phản ánh bộ lọc; kết quả và cursor đổi theo truy vấn mới. |
| M3-T03 | Staging · reader | Lưu bài, mở `/saved`, tải lại và bỏ lưu. | Danh sách đã lưu giữ trạng thái qua tải lại và bỏ đúng bài yêu cầu. |
| M3-T04 | Staging · hai reader | Reader A lưu bài. Reader B đăng nhập ở cửa sổ riêng và kiểm danh sách đã lưu. | B chỉ thấy danh sách của B. |
| M3-T05 | Staging · dữ liệu test | Phối hợp Lĩnh thu hồi bài test, rồi kiểm tìm kiếm, chi tiết và URL audio cũ. | Bài mất khỏi danh sách công khai; chi tiết và audio bị chặn. Bản đã lưu thể hiện nội dung không còn khả dụng. |

Chạy browser test ở `tests/browser/reader.spec.ts`. Chụp kết quả tìm và bộ lọc, trạng thái nút lưu sau tải lại và mã HTTP chi tiết thu hồi. [Hợp đồng API](https://github.com/ThanDongVanHoc/agrido-backend/blob/af45fdbb3a5fc784943df0490cf6453f760d3165/contracts/openapi.json)
