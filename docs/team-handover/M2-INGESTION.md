# M2 · Thu thập nguồn và thông báo

**Bàn giao** Dương Gia Khương · `khuong`

## Hành vi và điểm vào

API nhận lệnh quản trị và lưu job. Worker lấy JSON qua proxy, chuẩn hóa và lưu snapshot nguồn. Một lần kiểm tra PREVIEW chỉ trả mẫu. Khi bật nguồn thành công, scheduler tự xếp lượt INGEST đầu tiên, sau đó dùng chu kỳ cấu hình. Khi có bản ghi mới, chuông quản trị cập nhật theo kết quả đã lưu. Cùng liên kết và cùng nội dung được nhận diện là đã có.

| Nguồn | Phạm vi đang chạy |
| --- | --- |
| Open-Meteo | Dự báo tại các điểm tham chiếu và luồng tự xuất bản |
| World Bank Pink Sheet | Giá tham chiếu tháng cho gạo và cà phê, so mốc có dữ liệu, tự xuất bản |
| KTTV Quốc gia | Tin thủy văn lưu vực sông Mê Công, phân biệt hiện trạng và dự báo, tự xuất bản |
| Tạp chí Thức ăn Chăn nuôi Việt Nam | Kiểm tra mỗi 30 phút, nhận tiêu đề, ngày đăng và link gốc, báo tin mới trong quản trị |

Web có [Thu thập nguồn](https://staging.94-237-52-174.sslip.io/admin/thu-thap) và chuông ở header quản trị. API có `/ingestion/sources`, `/ingestion/sources/{id}/runs`, `/ingestion/runs/{id}`, `/ingestion/records` và `/ingestion/news-notices`. Code ở `src/hosts/source-proxy` và `src/modules/ingestion`. Proxy trả JSON có trường phiên bản và danh tính nguồn.

## Luồng test cho Khương

| ID | Thao tác trên staging | Kết quả mong đợi |
| --- | --- | --- |
| M2-T01 | Chọn một nguồn đã bật và xem lần chạy gần nhất. Ghi `sourceId` và `runId`. | Màn nguồn hiển thị trạng thái, lần chạy, số tin mới, cập nhật và đã có. |
| M2-T02 | Chạy **Thu thập ngay** trên nguồn chăn nuôi và theo dõi đến kết quả. | Nguồn phản hồi hợp lệ. Có thể mở danh sách đã lọc đến đúng nguồn. |
| M2-T03 | Lặp lại cùng dữ liệu. Nếu nguồn vừa cập nhật, đối chiếu bằng ID bản ghi trước và sau. | Bản ghi đã có chuyển vào số **Đã có**. Lượt chỉ chứa bản ghi cũ không tạo thông báo mới. |
| M2-T04 | Mở chuông trước lần chạy có dữ liệu mới. Chờ scheduler hoặc dựng lượt test với connector fixture. | Thông báo mới tự hiện trong khoảng 15 giây khi tab đang mở. Link mở danh sách của đúng nguồn. |
| M2-T05 | Trên database test, chạy PREVIEW rồi xác minh danh sách record của nguồn. Thử bật trước khi có preview hợp lệ. | PREVIEW trả mẫu và giữ danh sách record như cũ. Bật nguồn trước khi preview đạt bị từ chối. |

Chạy `npm test` cho parser và `npm run test:db` cho dedup và snapshot. Web có `tests/browser/collection.spec.ts` và `tests/browser/news-notices.spec.ts`. Bằng chứng gồm hai run ID, số liệu hai lần chạy và ảnh chuông. [Đặc tả M2 trước tích hợp](https://github.com/ThanDongVanHoc/agrido-backend/blob/af45fdbb3a5fc784943df0490cf6453f760d3165/docs/MODULE_2/MODULE_2_INGESTION_SPECIFICATION.md)
