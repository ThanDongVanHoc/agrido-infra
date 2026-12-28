# Chạy AgriDo trên một máy ảo

Dùng khi web, API, worker, cơ sở dữ liệu và Video Studio cùng nằm trên một VPS. Mỗi bản phát hành dùng ảnh Docker đã có sẵn trên máy, gắn thẻ theo commit.

## Cấu hình

Thêm vào `.env` cạnh `compose.yaml`:

```dotenv
COMPOSE_FILE=compose.yaml:compose.source-proxies.yaml:compose.single-vm.yaml
AGRIDO_VIDEO_JOBS_DIR=/srv/agrido-data/jobs
AGRIDO_WORKER_EGRESS_INTERNAL=false
INGEST_APPROVED_CONNECTORS=<danh sách trong CONTENT_RADAR_VPS.md>
```

| Tệp                      | Việc                                                       |
| ------------------------ | ---------------------------------------------------------- |
| `compose.single-vm.yaml` | Video Studio cho nhân sự và PostgreSQL có pgvector         |
| `compose.ai.yaml`        | Groq, OpenRouter, Cloudflare. `enable-ai.sh` tự thêm vào   |
| `services/postgres`      | Ảnh `postgres:16` kèm pgvector, giữ nguyên dữ liệu hiện có |

## Phát hành

```sh
docker build -t agrido-postgres:16-pgvector services/postgres
bash scripts/deploy-single-vm.sh release.env
```

`release.env` ghi các biến `*_IMAGE`. Script lần lượt: sao lưu, khôi phục thử bản sao lưu vào cơ sở dữ liệu tạm rồi chạy migration trên đó, so số dòng, chạy migration thật, khởi động và kiểm tra qua HTTPS. Nếu một bước lỗi, script quay lại ảnh trước và giữ nguyên migration.

## Bật AI

Từ máy Windows đang giữ các tệp khóa:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\enable-ai.ps1 -HostName <ssh-host> -KeyDir <thư-mục-khóa> -Root <thư-mục-infra> -VieNeuUrl <https://...>
```

Khóa đi qua SSH, được thử với từng nhà cung cấp trước khi lưu ở `providers/` với quyền `0400`. Nếu dịch vụ không khỏe lại, cấu hình cũ được khôi phục. Chạy lại lệnh khi đổi khóa.

Đặt thêm tệp `env.groq-editor` trong thư mục khóa để phần biên tập dùng tài khoản Groq riêng. Khi thiếu tệp này, phần biên tập dùng chung `env.groq` với chatbot, hoặc giữ khóa riêng đã cài trước đó.

Đổi khóa Groq trên máy đang chạy: chép khóa mới rồi dán vào lệnh dưới đây (khóa không hiện ra màn hình). Khóa sai thì không có gì thay đổi, dịch vụ không lên thì khóa cũ được trả lại.

```bash
read -rsp 'Dán khóa Groq: ' k && printf '%s' "$k" | sudo bash scripts/replace-groq-key.sh; unset k
```

## Bật nguồn tin

```sh
docker compose run --rm -T migrator npm run db:seed
docker compose exec -T api node - < scripts/enable-sources.cjs
```

Mỗi nguồn được thu thập thử trước. Nguồn không phản hồi vẫn ở trạng thái tạm dừng và có thể bật sau trong trang quản trị.

## Bản đồ ruộng

Nền bản đồ là một tệp PMTiles cắt từ bản dựng OpenStreetMap của Protomaps, khoảng 330 MB, đặt ở `AGRIDO_MAP_DIR`. Caddy phục vụ thẳng tệp này ở `/map/`. Thiếu tệp thì web vẽ ranh giới tỉnh thay thế.

```sh
U=https://build.protomaps.com/<yyyymmdd>.pmtiles
P="docker run --rm -v $PWD/map:/m protomaps/go-pmtiles"
$P extract $U /m/near.pmtiles --bbox=95,3,120,26 --maxzoom=8
$P extract $U /m/vn.pmtiles --region=/m/vietnam-region.json --minzoom=9 --maxzoom=14
$P merge /m/near.pmtiles /m/vn.pmtiles /m/vietnam.pmtiles
```

Chép `vietnam.pmtiles` vào `AGRIDO_MAP_DIR`, rồi nạp danh sách xã và dữ liệu mẫu (chạy lại được):

```sh
docker compose run --rm -T migrator npm run db:market
```

Đặt `AGRIDO_MARKET_SAMPLES=0` rồi chạy `docker compose up -d api worker` để ẩn toàn bộ dữ liệu mẫu.

## Trợ lý trò chuyện

Đặt `AGRIDO_ASSISTANT=0` rồi chạy `docker compose up -d api` để tắt trợ lý; trang chủ tự về trang tin. Khi hết lượt AI trong ngày, trợ lý vẫn làm được các việc thường gặp bằng luật có sẵn. Giới hạn mỗi ngày: `AGRIDO_ASSISTANT_DAILY` (cả hệ thống, mặc định 3000), `AGRIDO_ASSISTANT_PERSON_DAILY` (mỗi người, 150), `AGRIDO_ASSISTANT_VISITOR_DAILY` (mỗi địa chỉ mạng chưa đăng nhập, 300, vì cả lớp học hay một nhà mạng dùng chung một địa chỉ).

Worker tự đọc giá từ tin báo đã thu. Đặt `AGRIDO_PRICES=0` rồi chạy `docker compose up -d worker` để tắt.

Dự báo theo xã dùng Open-Meteo, cần `OPEN_METEO_ACCESS_MODE=non-commercial` (hoặc `customer` khi đã mua gói).

## Tự đăng bài

Đặt `AGRIDO_AUTO_PUBLISH=1` trong `.env` rồi chạy `docker compose up -d worker`. Worker tự viết lại tin báo kèm nguồn, đăng bài đã qua đối chiếu, thu âm ba giọng và ghép bản tin sáng, chiều. Đặt `0` để mọi bài chờ biên tập viên duyệt. `AGRIDO_AUTO_NEWS_DAILY` giới hạn số tin báo mỗi ngày (mặc định 30). `AGRIDO_AUTO_MERGE_DAILY` giới hạn số bài gộp từ nhiều báo (mặc định 5, đặt `0` để tắt); bài gộp luôn chờ biên tập viên duyệt.

## Nghe và đọc trên máy chủ

Trợ lý nghe bằng một mô hình tiếng Việt mở chạy ngay trên VPS, nên đoạn ghi âm không rời khỏi máy và bị bỏ ngay sau khi thành chữ. Một câu mất khoảng 0,25 giây, 6 người nói cùng lúc mất khoảng 1,2 giây, tốn 250 MB RAM.

Space ZeroGPU miễn phí chỉ đủ khoảng một giờ audio mỗi ngày. Bản nén int8 chạy ngay trên VPS 2 vCPU, 4 GB RAM: đỉnh 0,9 GB RAM, đọc nhanh hơn thời gian thực (28 giây audio mất 19 giây). CPU cần VNNI, kiểm tra bằng `grep -o '[a-z0-9_]*vnni' /proc/cpuinfo`.

```sh
docker build --build-arg VIENEU_PRECISION=int8 -t agrido-vieneu:3.7.1-talk1 services/vieneu
docker build -t agrido-hearing:2 services/hearing
```

Trong `.env`, thêm `:compose.local-voice.yaml` vào cuối `COMPOSE_FILE` và đặt:

```dotenv
VIENEU_IMAGE=agrido-vieneu:3.7.1-talk1
HEARING_IMAGE=agrido-hearing:2
VIENEU_URL=http://vieneu:8000
VIENEU_TRANSPORT=wav
```

Chạy `docker compose up -d --wait hearing vieneu api worker`. Người đang trò chuyện luôn được đọc trước, việc thu âm bài báo tự dừng lại chờ. Đặt `AGRIDO_VOICE=0` rồi chạy `docker compose up -d api` để tắt nghe và nói; trợ lý vẫn dùng được bằng chữ. Để quay lại Space, bỏ tệp khỏi `COMPOSE_FILE` rồi đặt lại `VIENEU_URL` và `VIENEU_TRANSPORT=gradio`.

## Thông báo về điện thoại

```sh
sudo bash scripts/enable-push.sh
docker compose up -d api worker
```

Script tạo khóa ký thông báo ngay trên máy chủ và không hiện khóa ra. Giữ lại khóa này khi chuyển máy, vì đổi khóa thì mọi điện thoại phải bật thông báo lại. Bỏ `compose.push.yaml` khỏi `COMPOSE_FILE` để tắt.

Hình ruộng nằm trong PostgreSQL nên được sao lưu cùng dữ liệu. `AGRIDO_PHOTOS_MB` (mặc định 150) giới hạn tổng dung lượng hình.

## Sao lưu

`backup-local.sh` giữ bảy bản gần nhất trong `/var/backups/agrido/local`. Bật lịch hằng ngày:

```sh
echo "AGRIDO_ROOT=$PWD" | sudo tee /etc/agrido/local-backup.env
sudo cp systemd/agrido-local-backup.* /etc/systemd/system/
sudo systemctl enable --now agrido-local-backup.timer
```

Mỗi bản gồm `db.dump`, `published/` (bản ghi âm, dùng liên kết cứng nên không tốn thêm chỗ) và `settings.env`. Bản sao trên cùng máy không bảo vệ khi mất máy. Dùng `backup.sh` với restic cho bản ngoài máy. Kiểm tra bản sao bằng `scripts/rehearse-restore.sh <thư-mục-bản-sao>`.
