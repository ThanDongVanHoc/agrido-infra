# M0 · Hạ tầng, tích hợp và phát hành

**Bàn giao** Nguyễn Chí Tính · Nguyễn Trọng Hùng Phong phối hợp kiểm tra CI/CD

## Thành phần và trách nhiệm

Backend là Modular Monolith theo Ports & Adapters. NestJS API và worker BullMQ chạy thành container riêng, dùng chung source và schema. PostgreSQL giữ dữ liệu, snapshot, phiên bản, audit và job. Redis giữ hàng đợi. Bốn proxy nguồn chạy trong network riêng. Caddy phục vụ HTTPS cho web và API. Staging và production có dữ liệu, media và secret riêng trên cùng VPS.

Mỗi lần phát hành dùng ba image backend cùng SHA và một image web riêng. CI build, test và xuất image đã kiểm tra lên GHCR. Infra lấy SHA từ `releases/staging.env` trên `main` để triển khai staging. Sau khi nghiệm thu, ghi cùng bộ SHA vào `releases/production.env` trên `master` và chạy workflow production thủ công. Host chạy backup và migrate trước khi rollout. Có timer backup cho cả hai môi trường và có bản backup tiền triển khai. Restic hiện lưu bản sao trên VPS. Khi cần khôi phục toàn máy, kiểm tra snapshot UpCloud trên console. Việc lưu bản sao ngoài VPS là đầu việc vận hành tiếp theo.

## Chạy local từ ba repo

Dùng máy cá nhân hoặc CI cho các lệnh Docker và build. Backend dùng PostgreSQL và Redis local, web gọi API local qua rewrite cùng origin.

```bash
# Terminal backend
cd agrido-backend
npm ci
cp .env.example .env
docker compose --env-file .env -f compose.dev.yaml up -d --wait
npm run build
npm run db:migrate
npm run db:seed
npm run start:api
```

Mở terminal thứ hai ở backend để chạy `npm run start:worker`. Cài `espeak-ng` nếu thực hiện ca TTS local. Với test mô phỏng mail/TTS, dùng cờ test theo workflow backend và cơ sở dữ liệu test riêng.

```bash
# Terminal web
cd agrido-web
npm ci
cp .env.example .env
npm run dev
```

Mở `http://localhost:3000` và kiểm tra `http://localhost:4000/api/v1/health/ready`. Ba repo có CI riêng. Khi đổi API, export `npm run contract:export` sau build ở backend, cập nhật contract và provenance ở web rồi chạy `npm run api:generate` và `npm run api:check`.

## Luồng test cho Tính và Phong

| ID | Môi trường | Thao tác | Kết quả mong đợi |
| --- | --- | --- | --- |
| M0-T01 | CI | Mở PR backend và PR web. Kiểm kết quả build, migration/integration và browser tests. | CI chạy trên đúng SHA. Web dùng contract khớp backend. |
| M0-T02 | Staging | Kiểm `/health`, `/api/v1/health/ready`, sau đó mở quản trị và xem một job thật. | Web/API sẵn sàng. Có trạng thái và job ID đối chiếu được từ giao diện. |
| M0-T03 | Staging · operator | Tìm log worker theo job ID, kiểm thời gian và trạng thái. Xem kết quả timer backup và không gian đĩa. | Có thể lần từ job trên màn hình đến log. Bản backup có thời điểm rõ ràng. |
| M0-T04 | Staging · operator | Kiểm thử rollout một bộ image đã publish và diễn tập rollback trong môi trường kiểm thử. | Biết bộ pin active và previous. Rollback ứng dụng giữ được dữ liệu tương thích. |
| M0-T05 | Production · read-only | So SHA đã qua staging với manifest production. Mở bài công khai và phát audio từ đường HTTPS. | Trang bài và audio tải được. Manifest và lượt deploy chỉ ra đúng SHA. |

Khi rollout lỗi, xem GitHub Actions và `.release.previous.env`. Rollback image không đảo migration. Nếu sự cố liên quan dữ liệu, operator xác định snapshot và chạy restore drill trên staging trước. [Runbook staging](https://github.com/ThanDongVanHoc/agrido-infra/blob/main/docs/STAGING_RUNBOOK.md) · [Workflow triển khai](https://github.com/ThanDongVanHoc/agrido-infra/blob/main/.github/workflows/deploy.yml)
