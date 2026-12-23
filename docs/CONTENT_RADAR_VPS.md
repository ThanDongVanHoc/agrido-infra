# Content Radar trên VPS

Branch bàn giao chung: `codex/content-radar-vps` trong ba repo. API, worker và migrator phải dùng cùng SHA backend; web dùng SHA riêng. Không đưa database, session hay file `.env` local lên GitHub/VPS.

## Cấu hình môi trường

Giữ domain HTTPS, secrets và đường dẫn Linux theo `.env.example`/runbook. Để bật các báo và nguồn chuyên ngành, đặt trong `.env` riêng của VPS:

```dotenv
AGRIDO_WORKER_EGRESS_INTERNAL=false
INGEST_APPROVED_CONNECTORS=news-cantho-v1,news-gialai-v1,news-hatinh-v1,news-quangninh-v1,news-laocai-v1,news-sggp-v1,news-thanhhoa-v1,news-nnmt-v1,news-khuyennong-trongtrot-v1,news-khuyennong-dichhai-v1,news-congthuong-giaca-v1,news-chinhphu-nongnghiep-v1,news-vasep-v1,proxy-farm-news-v1
```

Đây là cấu hình bật thu thập chủ động, không thay đổi mặc định đóng của `.env.example`. Không đặt `INGEST_PROXY_BASE_URLS` thành `127.0.0.1:4101`–`4104`: trong container, địa chỉ đó là chính container. Backend tự dùng DNS `source-farm-news:4100` và các service tương ứng. Compose overlay nối cả API và worker vào `proxy_net`; API dùng để kiểm tra readiness, worker lấy dữ liệu. Chỉ worker/proxy có đường outbound; PostgreSQL/Redis vẫn ở mạng nội bộ, các proxy không mở cổng host.

Các báo `news-*` được worker tải HTTPS trực tiếp với timeout, giới hạn dung lượng và kiểm tra host; vì vậy phải mở worker egress. Source proxy có egress riêng. DNS và HTTPS 443 outbound cần hoạt động trên VPS.

Web container gọi `http://api:4000`; trình duyệt gọi API qua domain hiện tại và Caddy. Ảnh được hiển thị từ URL CDN gốc, caption được lưu cùng URL trong database. Không cần Node/Chrome chạy trên máy người dùng cuối hay đường dẫn ổ D của Windows.

## Phát hành

1. CI trên branch phải đạt, rồi chạy **Publish tested images** trong repo backend và web ở đúng branch/commit.
2. Dùng SHA backend cho API/worker/migrator và SHA web cho web trong release manifest; không dùng tag `latest`.
3. Cập nhật bản infra đã review trên VPS. Giữ file `.env`, secrets, database và volumes hiện tại. Không chạy reset hoặc `down -v`.
4. Thực hiện rollout theo README/`scripts/deploy.sh`: backup, migration tiến, healthcheck và rollback image khi cần. Script tự ghép `compose.source-proxies.yaml` nếu file có trong checkout.
5. Production vẫn qua quy trình `master` và nghiệm thu staging. Push branch bàn giao không tự triển khai VPS.

Kiểm tra cấu hình trước rollout (dùng file env thật trên VPS, không đưa nội dung secrets vào log):

```sh
docker compose --env-file .env --env-file /path/to/release.env \
  -f compose.yaml -f compose.source-proxies.yaml config --quiet
```

## Kiểm tra sau rollout

- HTTPS `/health` và `/api/v1/health/ready` trả thành công; worker và source proxy healthy.
- Đăng nhập admin, mở Thu thập nguồn; các connector được bật không báo `SOURCE_POLICY_BLOCKED` hoặc `PROXY_UNAVAILABLE`.
- Tạo/kiểm tra từng nguồn từ UI, chạy preview, bật lịch rồi xác nhận có crawl và snapshot thật. Code không tự tạo nguồn hoặc chép dữ liệu local sang VPS.
- Kiểm tra bài Cần Thơ lấy ngày giờ trên bài gốc; bài mới đăng xếp trước, lỗi tải trang không ghi đè snapshot tốt.
- Mở tin có ảnh: caption đi cùng đúng ảnh. UI địa bàn chỉ hiện tên; thuật toán tự gán theo 34 tỉnh thành và nguồn báo.
- Nếu database VPS đã có bản ghi cũ, sao lưu rồi dùng script metadata-only `dist/scripts/reclassify-news-geography.js` trong image backend: xem trước với `--report /tmp/geography.json`; chỉ áp dụng bằng `--apply --actor-email <email-admin-thật>`. Script giữ revision cũ và ghi audit. Không dùng tài khoản admin local làm tài khoản production.
- Sửa ngày đăng/thu thập lại ảnh cho dữ liệu cũ là thao tác riêng qua `dist/scripts/refresh-publisher-evidence.js --source-id <UUID> --report /tmp/plan.json`; mặc định dry-run, có kiểm tra host và dữ liệu. Xem kế hoạch trước khi thêm `--apply --actor-email <email-admin-thật>`.

Bản cập nhật này được chuẩn bị và kiểm tra tại local; chưa chạy deployment hay migration trên VPS thực tế.

## Nguồn bổ sung phục vụ nông dân (14/12/2026)

| Connector                      | Công dụng                                                   | Chu kỳ đề xuất (phút) | maxItems |
| ------------------------------ | ----------------------------------------------------------- | --------------------: | -------: |
| `news-khuyennong-trongtrot-v1` | Quy trình trồng trọt, chăm sóc, phục hồi sản xuất           |                  1440 |       12 |
| `news-khuyennong-dichhai-v1`   | Dịch bệnh, sâu hại, hạn hán và ứng phó thiên tai            |                   180 |       12 |
| `news-congthuong-giaca-v1`     | Giá lúa/gạo, cà phê, tiêu, heo và nông sản; lọc bỏ vàng/bạc |                    60 |       20 |
| `news-chinhphu-nongnghiep-v1`  | Chính sách, hỗ trợ và quản lý sản xuất nông nghiệp          |                   360 |       12 |
| `news-vasep-v1`                | Thị trường/đầu ra tôm cá và thủy sản xuất khẩu              |                   180 |       12 |

Các connector nằm trong danh sách động của API/UI. Sau rollout và cập nhật allowlist ở trên, tạo nguồn từ UI bằng đúng endpoint connector cung cấp, chạy Kiểm tra kết nối, rồi bật tự thu thập. Database nguồn local không tự chuyển sang VPS. Không tạo lại nguồn QA đã lưu trữ.

Kiểm tra cả việc trích nội dung và ngày đăng trên bài, không chỉ HTTP 200. Tài liệu kỹ thuật có thể là bài cũ còn hữu ích: giữ ngày gốc, không đổi thành ngày crawl. Thông tin giá là bản tin tham khảo có ngày và địa bàn của nguồn; không coi đó là giá giao dịch bảo đảm tại ruộng. Chuyên mục dịch hại là thông tin chuyên môn, không thay thế hệ thống cảnh báo khẩn theo thời gian thực.

### Khởi tạo catalog trên database mới

Backend `npm run db:seed` tạo 17 nguồn mẫu ở trạng thái tạm dừng, bảo toàn cấu hình nguồn đã tồn tại. Catalog gồm các luồng báo bên trên, hai nguồn thời tiết Cần Thơ/Open-Meteo bốn khu vực và nguồn thủy văn. Nếu cần ba nguồn thời tiết/thủy văn, bổ sung `open-meteo-can-tho-v1,proxy-open-meteo-v1,proxy-nchmf-v1` vào allowlist của API và worker. Kiểm tra kết nối rồi bật lịch qua UI. Database đã có nguồn không yêu cầu chạy lại seed; dữ liệu test lịch sử được import riêng.
