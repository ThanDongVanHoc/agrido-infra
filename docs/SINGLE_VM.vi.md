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

## Bật nguồn tin

```sh
docker compose run --rm -T migrator npm run db:seed
docker compose exec -T api node - < scripts/enable-sources.cjs
```

Mỗi nguồn được thu thập thử trước. Nguồn không phản hồi vẫn ở trạng thái tạm dừng và có thể bật sau trong trang quản trị.

## Tự đăng bài

Đặt `AGRIDO_AUTO_PUBLISH=1` trong `.env` rồi chạy `docker compose up -d worker`. Worker tự viết lại tin báo kèm nguồn, đăng bài đã qua đối chiếu, thu âm ba giọng và ghép bản tin sáng, chiều. Đặt `0` để mọi bài chờ biên tập viên duyệt. `AGRIDO_AUTO_NEWS_DAILY` giới hạn số tin báo mỗi ngày (mặc định 30).

## Sao lưu

`backup-local.sh` giữ bảy bản gần nhất trong `/var/backups/agrido/local`. Bật lịch hằng ngày:

```sh
echo "AGRIDO_ROOT=$PWD" | sudo tee /etc/agrido/local-backup.env
sudo cp systemd/agrido-local-backup.* /etc/systemd/system/
sudo systemctl enable --now agrido-local-backup.timer
```

Mỗi bản gồm `db.dump`, `published/` (bản ghi âm, dùng liên kết cứng nên không tốn thêm chỗ) và `settings.env`. Bản sao trên cùng máy không bảo vệ khi mất máy. Dùng `backup.sh` với restic cho bản ngoài máy. Kiểm tra bản sao bằng `scripts/rehearse-restore.sh <thư-mục-bản-sao>`.
