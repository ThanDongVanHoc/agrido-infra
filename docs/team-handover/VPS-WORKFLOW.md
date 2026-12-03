# Kết nối VPS và làm việc theo nhánh

## Máy làm việc

- **VPS** `94.237.52.174` · hostname `agrido-staging-01` · SSH cổng 22.
- **Vân tay host ED25519** `SHA256:F/CpIPvvfoqoGbA7OuRXUJbNGgNOYHSDEoZd8352sAk`. Đối chiếu khi OpenSSH hỏi lần đầu.
- **Workspace** `~/projects`. Mỗi tài khoản có ba repository đã clone đúng mốc bàn giao. Quyền ghi thuộc chính tài khoản đó.
- **Tài nguyên** 2 vCPU và khoảng 4 GB RAM dùng chung với staging và production. Mỗi tài khoản developer có giới hạn 35% một CPU, tối đa 320 MiB RAM và 110 tác vụ. Git, Node.js 24, Nano và Vim đã có. Dùng SSH để sửa code và tạo commit. Chạy build, Docker và bộ test tích hợp trên máy cá nhân hoặc CI.

| Thành viên | User SSH | Trạng thái tại ngày bàn giao |
| --- | --- | --- |
| Tính | `tinh` | Đã đăng nhập thử bằng khóa hiện tại |
| Khương | `khuong` | VPS đã cài public key Khương gửi |
| Thắng | `thang` | Workspace đã sẵn sàng, chờ public key |
| Lĩnh | `linh` | Workspace đã sẵn sàng, chờ public key |
| Phong | `phong` | Workspace đã sẵn sàng, chờ public key |

## Đăng nhập bằng PowerShell

Dùng file private key tương ứng với public key đã được cài trên VPS. Ví dụ Tính dùng khóa UpCloud hiện có.

```powershell
ssh -o IdentitiesOnly=yes -i "$env:USERPROFILE\.ssh\agrido_upcloud" tinh@94.237.52.174
```

Nếu dùng key được tạo riêng cho Khương và có tên `agrido_khuong`, lệnh tương ứng là

```powershell
ssh -o IdentitiesOnly=yes -i "$env:USERPROFILE\.ssh\agrido_khuong" khuong@94.237.52.174
```

Thành viên cần đăng ký key mới có thể thay `thang` bằng tên tài khoản của mình trong hai lệnh dưới đây. Gửi dòng trong tệp `.pub` cho Tính để cài. Giữ private key và passphrase trên máy đã tạo key.

```powershell
ssh-keygen -t ed25519 -C "agrido-vps-thang" -f "$env:USERPROFILE\.ssh\agrido_thang"
Get-Content "$env:USERPROFILE\.ssh\agrido_thang.pub"
```

Sau khi vào VPS, chạy `whoami` và `ls -1 ~/projects`. Tên người dùng phải trùng tài khoản ở bảng. Có thể mở `~/projects/agrido-backend` bằng trình soạn thảo qua SSH. VS Code Remote SSH có thể cần tắt bớt extension tùy mức RAM thực tế. Nano và Vim sẵn trên máy. [Kết nối VS Code qua SSH](https://code.visualstudio.com/docs/remote/ssh)

Để mở tài liệu mới nhất, chạy `git -C ~/projects/agrido-infra fetch origin` rồi dùng `git -C ~/projects/agrido-infra show origin/main:docs/team-handover/README.md`.

## Xác thực GitHub và mở PR

Ba repo GitHub đều private. SSH vào VPS và đăng nhập GitHub là hai việc riêng. Mỗi người tạo một key GitHub riêng trong tài khoản VPS của mình rồi thêm **public key** vào phần **Settings → SSH and GPG keys** trên GitHub. So vân tay máy chủ GitHub ở lần kết nối đầu tiên với vân tay chính thức trước khi chấp nhận. [Vân tay GitHub](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/githubs-ssh-key-fingerprints) · [Thêm SSH key trên GitHub](https://docs.github.com/en/authentication/connecting-to-github-with-ssh/adding-a-new-ssh-key-to-your-github-account)

```bash
ssh-keygen -t ed25519 -C "agrido-github" -f "$HOME/.ssh/agrido_github"
cat "$HOME/.ssh/agrido_github.pub"
git config --global core.sshCommand "ssh -o IdentitiesOnly=yes -i $HOME/.ssh/agrido_github"
ssh -o IdentitiesOnly=yes -i "$HOME/.ssh/agrido_github" -T git@github.com
```

Thông báo GitHub xác thực thành công xác nhận key đã đăng ký. Sau đó mở repo và tạo nhánh. Cả ba repo dùng `main` làm nhánh đích của PR. Ví dụ dưới đây dành cho backend.

```bash
cd ~/projects/agrido-backend
git status --short --branch
git fetch origin
git switch -c feature/khuong-m2-12 origin/main
git diff
git add -- path/to/changed-file.ts
git commit -m "Describe the change"
git push -u origin HEAD
```

Mở PR trên GitHub. Ghi cách tái hiện, API bị ảnh hưởng, môi trường và kết quả test. Đợi review và check xanh. Tính phụ trách triển khai lên staging từ `main` và phát hành lên production từ `master` sau khi nghiệm thu.

**Quyền GitHub hiện tại.** Cả năm có quyền trên backend và web. `phongcp` chưa xuất hiện trong danh sách cộng tác viên của infra. Phong có bản clone trong workspace để xem cấu hình. Khi cần PR trực tiếp ở repo infra, Tính xử lý quyền trên GitHub.

## Chạy test theo môi trường

- **VPS cá nhân** · Code, diff, commit, push. User developer chỉ có home riêng và quyền người dùng Linux thông thường.
- **Máy cá nhân** · Node.js 24, Docker Compose, cổng PostgreSQL/Redis cục bộ và `.env` riêng. Xem [M0](M0-PLATFORM.md) để khởi động.
- **CI** · Kiểm tra TypeScript, database riêng, queue, container build và browser test theo repo trên từng PR.
- **Staging** · Kiểm thử nghiệp vụ có dữ liệu thật bằng tài khoản theo vai trò. Ca cần `ADMIN` dùng tài khoản staging riêng do người vận hành cấp.
- **Production** · Smoke đọc bài, nghe audio và readiness. Quyền Docker, deploy, database, media storage và thư mục cấu hình thuộc tài khoản vận hành.

| Triệu chứng | Cách kiểm tra |
| --- | --- |
| `Permission denied (publickey)` | Kiểm tra tên user và file đi sau `-i`. Đối chiếu public key đã gửi với người quản lý VPS. |
| `Host key verification failed` | Đối chiếu lại vân tay host ở đầu trang với Tính. |
| GitHub xác thực được nhưng trả `Repository not found` | Kiểm tra URL trong `git remote -v` và quyền collaborator của đúng GitHub account. |
| Trình soạn thảo remote bị ngắt | Giảm extension hoặc dùng Nano/Vim qua SSH. Đưa build và test nặng về máy cá nhân hoặc CI. |
