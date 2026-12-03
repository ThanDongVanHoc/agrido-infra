# Bàn giao AgriDo

**Nhóm 09 · 29/11/2026**

[Vào sản phẩm](https://agrido.id.vn/) · [Mở staging](https://staging.94-237-52-174.sslip.io/) · [Hướng dẫn SSH và làm việc với Git](VPS-WORKFLOW.md) · [Kịch bản demo](DEMO-MAINFLOW.md)

## Nhánh và phiên bản đang chạy

| Repo | Nhánh dùng làm gốc phát triển | Mốc production | Phạm vi |
| --- | --- | --- | --- |
| [agrido-backend](https://github.com/ThanDongVanHoc/agrido-backend/tree/main) | `main` | [af45fdb](https://github.com/ThanDongVanHoc/agrido-backend/commit/af45fdbb3a5fc784943df0490cf6453f760d3165) | API, worker, proxy nguồn, Prisma, OpenAPI |
| [agrido-web](https://github.com/ThanDongVanHoc/agrido-web/tree/main) | `main` | [e335a80](https://github.com/ThanDongVanHoc/agrido-web/commit/e335a8038844e30a6f66d3b1f85524b37246388e) | Web người đọc và trang quản trị |
| [agrido-infra](https://github.com/ThanDongVanHoc/agrido-infra/tree/main) | `main` | [40d7910](https://github.com/ThanDongVanHoc/agrido-infra/commit/40d7910) | Compose, phát hành, giám sát, sao lưu |
| [Tài liệu bàn giao](https://github.com/ThanDongVanHoc/agrido-infra/tree/main/docs/team-handover) | `main` | — | Tài liệu, luồng test và kịch bản demo |

Bắt đầu từ `main`, tạo `feature/<tên>-<ticket>` và mở PR về `main`. CI kiểm tra khi mở PR và khi push lên `main` hoặc `master`. Staging theo `main`. Production theo `master` và chỉ triển khai khi người vận hành chạy workflow sau khi nghiệm thu staging. Bộ image của bản chạy production được ghi trong [manifest production](https://github.com/ThanDongVanHoc/agrido-infra/blob/master/releases/production.env). Repo `Agrido` gốc giữ lịch sử monorepo và bài nộp. [Lượt triển khai production](https://github.com/ThanDongVanHoc/agrido-infra/actions/runs/46238841061)

## Người nhận bàn giao

| Người phụ trách | MSSV | Tài khoản VPS | Tài liệu và luồng test |
| --- | --- | --- | --- |
| Nguyễn Chí Tính | 24125019 | `tinh` | [M3 · Tra cứu, đọc và lưu](M3-READ.md), [M0 · Vận hành phát hành](M0-PLATFORM.md) |
| Dương Gia Khương | 24125062 | `khuong` | [M2 · Thu thập nguồn và thông báo](M2-INGESTION.md) |
| Trần Đình Quốc Thắng | 24125079 | `thang` | [M4 · Bản tin và audio](M4-AUDIO.md) |
| Bùi Trọng Tuấn Lĩnh | 24125066 | `linh` | [M5 · Biên tập và vận hành nội dung](M5-EDITORIAL.md) |
| Nguyễn Trọng Hùng Phong | 24125073 | `phong` | [M1 · Tài khoản và theo dõi](M1-ACCOUNT.md), [M0 · Kiểm tra CI/CD cùng Tính](M0-PLATFORM.md) |

Mỗi người ghi kết quả lên ticket hoặc PR dưới dạng **mã ca · môi trường · commit · kết quả mong đợi · kết quả thực tế · ảnh hoặc request/job ID**. Chạy ca thay đổi dữ liệu trên staging hoặc database kiểm thử riêng. Dùng production để kiểm tra đường đọc và phát audio.

## Main flow hiện tại

1. Các proxy đọc dữ liệu nguồn và trả JSON. Worker thu thập theo lịch và lưu snapshot có nguồn gốc.
2. Open-Meteo, World Bank Pink Sheet và KTTV đi qua Gemini biên soạn → model Gemini thứ hai kiểm chứng → tạo audio → tự xuất bản nếu đạt.
3. Nguồn Tạp chí Thức ăn Chăn nuôi cập nhật mỗi 30 phút để nhận tiêu đề, ngày đăng và liên kết gốc. Quản trị nhận thông báo khi có tin mới.
4. Người đọc tìm bài, đối chiếu nguồn, nghe audio và lưu bài vào tài khoản. Quản trị theo dõi trạng thái, chạy lại job lỗi và xử lý thu hồi khi cần.

Hợp đồng HTTP trong [OpenAPI của backend tại đúng bản production](https://github.com/ThanDongVanHoc/agrido-backend/blob/af45fdbb3a5fc784943df0490cf6453f760d3165/contracts/openapi.json) là căn cứ để kiểm tra API. Các đặc tả ở PA và README cũ thể hiện những mốc thiết kế trước khi triển khai.
