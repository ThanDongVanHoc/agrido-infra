# M4 · Bản tin và audio tiếng Việt

**Bàn giao** Trần Đình Quốc Thắng · `thang`

## Hành vi và điểm vào

Có hai dạng nội dung. Audio bài viết là lời đọc ngắn do worker tạo sau kiểm chứng. Bản tin tổng hợp kết hợp các bài nguồn theo một phiên bản riêng. Cả hai phiên bản được phát qua API; media gắn với bản phát hành còn hiệu lực. Audio tiếng Việt hiện dùng TTS trên worker.

- Quản trị mở [Bản tin audio](https://staging.94-237-52-174.sslip.io/admin/ban-tin) để xem trạng thái, lời đọc, thời lượng và nghe. Độc giả nghe trực tiếp trên bài hoặc thư viện `/briefings`.
- Backend có `src/modules/audio`, `src/modules/briefings`, `src/modules/articles/adapters/automation` và API audio công khai. Frontend dùng player ở `src/features/live/live-audio.tsx` và phần nghe trong trang chi tiết bài.
- Hai route media chính là `GET /articles/{id}/publications/{publicationId}/audio` và `GET/HEAD /briefings/{slug}/publications/{publicationId}/audio`. Cả hai có tiền tố `/api/v1`.
- Luồng tổng hợp qua `/editorial/briefings`: lấy ứng viên → draft job → revision được duyệt → audio job → publication. Dùng contract HTTP và CI integration để thử luồng tổng hợp riêng.

## Luồng test cho Thắng

| ID | Thao tác | Kết quả mong đợi |
| --- | --- | --- |
| M4-T01 | Mở audio World Bank ở admin staging. Đọc lời và đối chiếu báo giá với bài nguồn. | Audio có thời lượng và lời đọc cùng phiên bản bài đã xuất bản. Hai số liệu và đơn vị chính đúng. |
| M4-T02 | Mở cùng bài bên public. Phát, tạm dừng và kéo thanh thời gian trên desktop và điện thoại. | Hành vi phát và tua hoạt động. Màn hình không tràn ngang. |
| M4-T03 | Lấy `audioUrl` từ API công khai và gửi header `Range: bytes=0-11`. | Trả 206, `Content-Range`, content type audio và byte WAV với RIFF/WAVE. |
| M4-T04 | Dùng data test để tạo bản tổng hợp qua các bước trong OpenAPI. Kiểm trường hợp nguồn không hợp lệ hoặc audio chưa sẵn sàng. | Lệnh bị chặn đúng trạng thái. Bản tổng hợp hợp lệ có nguồn, transcript và media của phiên bản vừa phát hành. |
| M4-T05 | Cùng Lĩnh thu hồi một bài/bản tin test hoặc dùng CI integration để kiểm. Gọi lại URL media của lần phát hành cũ. | Media đã thu hồi không phát được công khai. |

Lưu phiên bản, publication ID, thời lượng, ảnh player và kết quả Range. Chạy backend integration trên database test riêng và web browser test `reader.spec.ts`. [Đặc tả M4 trước tích hợp](https://github.com/ThanDongVanHoc/agrido-backend/blob/af45fdbb3a5fc784943df0490cf6453f760d3165/docs/MODULE_4/MODULE_4_API_SPECIFICATION.md)
