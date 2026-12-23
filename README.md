# agrido-infra

Cấu hình triển khai của [agrido-web](https://github.com/ThanDongVanHoc/agrido-web) và [agrido-backend](https://github.com/ThanDongVanHoc/agrido-backend). Repo này tiêu thụ Docker images, không build source ứng dụng.

Chạy toàn bộ trên một máy ảo: xem [hướng dẫn một máy](docs/SINGLE_VM.vi.md).

## Cấu trúc

```text
compose.yaml             Caddy, web, API, worker, migrator, PostgreSQL, Redis
caddy/                   HTTPS và reverse proxy
releases/                Mẫu manifest: web SHA riêng, backend SHA chung
scripts/                 Provision secrets, validate, deploy, backup, restore
tests/                   Release validation và deploy rollback
.github/workflows/       CI và deploy thủ công theo GitHub environment
```

Database/Redis/API/worker không publish host ports. Caddy là điểm vào HTTP/HTTPS; network dữ liệu nội bộ. Container có healthcheck, giới hạn CPU/RAM/pids và log rotation. Persistent volumes giữ dữ liệu qua rollout; backup ngoài VPS dùng restic.

## Chuẩn bị host

Host cần Docker Compose, Node.js 24, Git, curl, flock, openssl, restic và Python 3. Checkout repo này ở `/opt/agrido-infra`. Dùng tài khoản vận hành có quyền Docker; không dùng tài khoản developer cho deploy.

Copy `.env.example` thành `.env`, đặt domain và đường dẫn data/secrets đúng host, rồi chạy `sudo bash scripts/provision-vps.sh` với các biến AGRIDO_SECRETS_DIR/AGRIDO_AUDIO_DIR/AGRIDO_RAW_DIR trùng `.env`. Script mặc định UID/GID 1000; kiểm tra tài khoản vận hành trước khi chạy. Trỏ DNS về host, cho phép 22/80/443 và đăng nhập GHCR với quyền đọc packages của hai repo ứng dụng. Giữ credentials trong credential store của operator.

Cấu hình `/etc/agrido/backup.env` do operator sở hữu với `RESTIC_REPOSITORY` và `RESTIC_PASSWORD_FILE`; khởi tạo repository restic ngoài VPS trước rollout. Không commit file này. Script backup phải thành công trước migration. Thiết lập lịch backup riêng bằng systemd timer hoặc công cụ vận hành, theo dõi kết quả và diễn tập restore trên staging; bản nền chưa bật lịch trên VPS thực tế.

## VieNeu-TTS cho demo

Space ZeroGPU riêng tư của AgriDo chạy VieNeu-TTS v3 Turbo từ
`services/vieneu-zerogpu/`. Mở [AgriDo VieNeu TTS](https://huggingface.co/spaces/tlinh1405/agrido-vieneu-tts)
trong tài khoản có quyền đọc Space để nghe thử.

Khi dùng endpoint này từ staging, đặt trong `.env` của VPS.

```dotenv
AGRIDO_TTS_ADAPTER=vieneu
VIENEU_URL=https://tlinh1405-agrido-vieneu-tts.hf.space
VIENEU_TRANSPORT=gradio
VIENEU_VOICE=north
VIENEU_TOKEN_FILE=/run/providers/vieneu_token
```

Operator lưu token Hugging Face chỉ đọc Space trong thư mục `providers` của
VPS rồi rollout API và worker. Worker cần đường ra HTTPS. Compute ZeroGPU
được cấp theo hàng đợi và quota của Hugging Face. Dùng endpoint này cho demo
và kiểm thử, còn môi trường cần chạy đều dùng container CPU riêng.

## VieNeu-TTS bằng container CPU

VieNeu-TTS v3 Turbo chạy ONNX trên CPU Linux trong container `vieneu`. Worker
gọi HTTP qua mạng Docker riêng `tts_net`. Image tải model công khai lúc build
và chạy offline sau đó. Một lần thử với 2.000 ký tự dùng khoảng 5,2 GiB RAM
ở đỉnh. Compose đặt giới hạn 2 vCPU và 7 GiB RAM. VPS AgriDo hiện có
khoảng 4 GiB RAM dùng chung, vì vậy dùng một Linux host riêng với ít nhất
8 GiB RAM cho container CPU, hoặc chỉ bật profile khi hệ thống được nâng cấp.

Với máy đã đủ RAM để chạy cả worker và VieNeu, build và kiểm tra service
trước khi bật adapter. Giữ các file Compose bổ sung của môi trường nếu có.

```bash
docker compose --env-file .env --env-file .release.env up -d --build --wait --wait-timeout 150 vieneu
```

Sau khi các image API và worker chứa adapter VieNeu theo quy trình release
bên dưới, đặt các giá trị sau trong `.env` staging và chạy rollout.

```dotenv
AGRIDO_TTS_ADAPTER=vieneu
VIENEU_URL=http://vieneu:8000
VIENEU_TRANSPORT=wav
VIENEU_VOICE=north
```

Kiểm tra worker đã kết nối được sau rollout.

```bash
docker compose --env-file .env --env-file .release.env exec -T worker \
  node -e "fetch('http://vieneu:8000/healthz').then(async r=>{if(!r.ok)process.exit(1);console.log(await r.json())}).catch(()=>process.exit(1))"
```

`north` là Mai Anh, `central` là Ngọc Trân và `south` là Thùy Dung. Tạo audio
cho một bản tin đã duyệt, kiểm tra job thành công rồi phát preview trong
admin. Khi đổi preset, redeploy API và worker để áp dụng cho job mới.
Khi quay về eSpeak, chờ job VieNeu đang chạy hoặc đang chờ hoàn tất rồi đặt
`AGRIDO_TTS_ADAPTER=espeak-ng` và rollout.

Nếu host riêng, chạy container với `VIENEU_TOKEN` do operator cấp, đặt HTTPS ở
reverse proxy của host đó và trỏ `VIENEU_URL` đến HTTPS origin. Lưu cùng giá
trị token tại thư mục `providers` của VPS và cấu hình
`VIENEU_TOKEN_FILE=/run/providers/vieneu_token` cho worker. Worker cần đường
ra mạng đã cấu hình của môi trường.

## Phát hành một phiên bản

1. CI web và backend phải thành công ở đúng commit.
2. Chạy Publish tested images tại mỗi repo. Grant package-read cho host/deployment account; các repo mới đều private.
3. Copy `releases/example.env` sang file release mới; thay SHA zero bằng commit thực đã publish. API/worker/migrator phải cùng SHA backend; web có SHA độc lập.
4. `node scripts/validate-release.mjs /path/to/release.env`.
5. Trên host: `AGRIDO_ROOT=/opt/agrido-infra bash scripts/deploy.sh /path/to/release.env`.

Script pull image, khởi động dependency, backup, migrate, rollout và kiểm tra HTTPS readiness. Sau khi thành công, `.release.env` là bộ pins đang chạy; `.release.previous.env` giữ bộ pins trước. Khi rollout lỗi, script thử khôi phục image ứng dụng trước đó. Database migration không tự đảo ngược: thiết kế migration tương thích trước/sau và dùng restore staging khi cần.

`restore-staging.sh` yêu cầu marker `.staging-only`, root staging riêng, bộ release `.release.env` và snapshot restic được chỉ định. Không chạy restore drill lên production. Restore dừng ứng dụng staging, phục hồi DB/media rồi kiểm tra lại; vận hành cần quyết định release tương thích snapshot.

## CI và CD

```sh
npm ci
npm test
npm run validate
docker compose --env-file .env.example --env-file releases/example.env config --quiet
```

CI kiểm tra release pins, Compose, shell scripts và cấu hình Caddy. Workflow **Deploy release** dùng hai SHA đã publish qua CI. Staging theo nhánh `main`. Khi `releases/staging.env` thay đổi trên `main`, workflow tự triển khai các image được ghi trong file đó. Production theo nhánh `master`. Sau khi nghiệm thu staging, ghi cùng bộ image vào `releases/production.env` trên `master`, rồi chạy **Deploy release** với nhánh `master` và môi trường `production`. Host kéo image từ GHCR.

## Staging với khóa SSH giới hạn

Workflow **Deploy release** với environment staging đọc `STAGING_HOST`, `STAGING_SSH_KEY` và `STAGING_KNOWN_HOSTS` từ GitHub environment staging. Repository infrastructure cần quyền Read cho bốn package GHCR. Tài khoản `agrido-deploy` chỉ thực hiện forced command nhận hai SHA và GitHub token ngắn hạn qua stdin. Nó không có shell tương tác, forwarding hoặc Docker group.

Operator kiểm tra thay đổi hạ tầng trước khi cập nhật bản sao do root sở hữu ở `/opt/agrido-infra`. Chạy `sudo bash scripts/bootstrap-staging-deploy.sh /path/to/key.pub` để cài lệnh deploy và tạo Restic cho dữ liệu staging. Script chỉ chạy khi `.env` dùng project `agrido-staging`. Lần triển khai dùng snapshot đĩa UpCloud và checkpoint Restic mã hóa trên cùng máy. Trước khi dùng production, cấu hình kho Restic ngoài VPS và kiểm tra restore ở môi trường riêng.

Sau khi CI của hai repo ứng dụng thành công, publish các image và cập nhật `releases/staging.env` trên `main`. Để triển khai lại bộ image đó, chạy **Deploy release** thủ công với nhánh `main` và môi trường `staging`. Workflow kiểm HTTPS cho Web và API, còn Compose chờ Worker báo healthy. Caddy staging trả 404 cho route tệp audio tĩnh cho đến khi API streaming kiểm tra được trạng thái phát hành.

Trong lúc chờ thiết lập quyền registry, operator có thể nạp trước các image từ commit đã qua CI và tạo marker do root sở hữu `.staging-preloaded-images`. Lệnh deploy đối chiếu SHA trong label image với release manifest. Cách này chỉ áp dụng cho staging. Gỡ marker sau khi workflow có thể đọc các package GHCR.

## Production dùng chung VPS

`scripts/prepare-production.sh <domain> <release.env>` khởi động Web, API và Worker tại `/opt/agrido-production` từ bộ image đã kiểm thử trên staging. PostgreSQL, Redis, media và secrets thuộc riêng production. `AGRIDO_PASSWORD_RECOVERY=0` ẩn màn hình khôi phục và vô hiệu hóa API tương ứng. Hai môi trường dùng chung Caddy và hệ thống log. Lọc log theo `deployment_environment_name` để chọn môi trường.

Trước khi mở tên miền, xác minh gửi email khôi phục, sao lưu và phục hồi dữ liệu ngoài VPS, sau đó kiểm tra luồng người đọc và biên tập với dữ liệu thật. Một Caddy duy nhất định tuyến hai hostname bằng `caddy/Caddyfile.shared-edge`. Cài `compose.shared-edge.yaml` ở thư mục staging để Caddy giữ kết nối vào mạng production qua các lần cập nhật. Sau khi kiểm tra URL Web và API qua HTTPS, đánh dấu `.public-release` trong thư mục production.

Cài `deploy.sh`, `backup.sh` và `validate-release.mjs` trong `/opt/agrido-production/scripts`. Đăng ký khóa SSH riêng cho GitHub environment production với forced command `sudo -n /usr/local/sbin/agrido-production-deploy` trỏ vào `scripts/production-ssh-deploy.sh`. Chỉ cấp sudo cho lệnh đó. Đặt `PRODUCTION_HOST`, `PRODUCTION_SSH_KEY` và `PRODUCTION_KNOWN_HOSTS` trong environment production. Mỗi lần deploy sao lưu qua cấu hình `/etc/agrido/production-backup.env`, cập nhật các container production rồi kiểm tra HTTPS. Caddy và staging dùng cấu hình riêng.

## Content Radar trên VPS

Xem [hướng dẫn triển khai thu thập nguồn](docs/CONTENT_RADAR_VPS.md) để cấu hình allowlist cho API/worker, mạng source proxy, truy cập báo gốc và kiểm tra sau rollout. Môi trường VPS dùng Docker service names, không dùng địa chỉ proxy localhost của máy Windows.
