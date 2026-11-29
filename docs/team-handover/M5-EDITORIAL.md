# M5 · Biên tập và vận hành nội dung

**Bàn giao** Bùi Trọng Tuấn Lĩnh · `linh`

## Hành vi và điểm vào

Với Open-Meteo, World Bank và KTTV, worker chạy biên soạn, kiểm chứng độc lập, tạo audio và xuất bản khi đạt. Màn quản trị dùng để kiểm trạng thái, đối chiếu nguồn, nghe audio, xử lý job lỗi và thu hồi bài. Nguồn chỉ nhận headline xuất hiện dưới trạng thái tin nguồn và có link gốc.

- Quản trị dùng [Bài viết](https://staging.94-237-52-174.sslip.io/admin/bai-viet), [Bản tin audio](https://staging.94-237-52-174.sslip.io/admin/ban-tin) và [Công việc nền](https://staging.94-237-52-174.sslip.io/admin/cong-viec).
- API theo dõi gồm `GET /admin/content`, `GET /admin/content/{id}`, `GET /admin/jobs`, `GET /admin/jobs/{id}`, `POST /admin/jobs/{id}/retry`.
- API biên tập và thu hồi nằm dưới `/editorial/articles` và `/editorial/briefings`. Xác nhận điều kiện version và vai trò theo OpenAPI hiện tại. Code liên quan nằm ở `src/modules/articles`, `src/modules/operations`, `src/modules/briefings` và `src/features/live/editorial-console.tsx`.

## Luồng test cho Lĩnh

| ID | Thao tác trên staging hoặc fixture | Kết quả mong đợi |
| --- | --- | --- |
| M5-T01 | Mở một bài World Bank đã xuất bản. Đối chiếu nội dung bài với tin gốc và job. | Có nguồn gốc, hai model khác nhau và kết quả job `PUBLISHED`. Khi mở bản công khai, slug khớp. |
| M5-T02 | Mở một job lỗi hoặc bị giữ trong dữ liệu test, xem nguyên nhân rồi chọn **Chạy lại** và nhập lý do. | API chấp nhận lệnh hợp lệ, ghi lý do và tạo lần chạy thay thế. Job cũ vẫn tra được. |
| M5-T03 | Gửi lại lệnh retry cùng idempotency key trong ca API hoặc chạy bài regression tương ứng trên CI. | Cùng yêu cầu trả lại lần chạy đã tạo. Một retry khác trên job đã có lần thay thế bị từ chối phù hợp. |
| M5-T04 | Thu hồi một bài test công khai và ghi lý do. Đối chiếu công khai khi mở URL cũ. | Bài và audio cũ bị chặn công khai. Admin tra được lịch sử và lý do. |
| M5-T05 | Dùng reader thử mở trực tiếp trang quản trị và API retry. | Web hiển thị giới hạn quyền. API trả 403 với phiên đăng nhập reader. |

Bằng chứng gồm ảnh chi tiết, job ID cũ/mới, request ID khi có lỗi, lý do retry/thu hồi, và trạng thái HTTP trước/sau. Browser test ở `tests/browser/editorial-console.spec.ts`. [OpenAPI tại bản production](https://github.com/ThanDongVanHoc/agrido-backend/blob/af45fdbb3a5fc784943df0490cf6453f760d3165/contracts/openapi.json)
