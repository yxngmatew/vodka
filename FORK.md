# Fork của vodka (`yxngmatew/vodka`)

Repo này là bản fork của [skuza-oss/vodka](https://github.com/skuza-oss/vodka), dùng cho bản build riêng của chủ fork. Mục tiêu là giữ cấu trúc thư mục, tên crate, quy ước build và version của upstream để mỗi lần upstream ra bản mới chỉ cần rebase/merge, không phải viết lại.

## Remote và nhánh

| Remote | URL | Vai trò |
| :--- | :--- | :--- |
| `origin` | https://github.com/yxngmatew/vodka | fork, nơi đẩy code và chạy GitHub Actions |
| `upstream` | https://github.com/skuza-oss/vodka | nguồn gốc, chỉ đọc |

- `main` = `upstream/main` + các commit riêng của fork (workflow, tài liệu, bản vá). Có thể đẩy lên `main` để GitHub hiện nút **Run workflow** cho file trong `.github/workflows/`.
- `custom` = nhánh làm việc cho các thay đổi code lớn (port từ larp-more-better). Khi ổn định thì merge/rebase vào `main` rồi cắt release.

Cập nhật theo upstream:

```powershell
git fetch upstream main
git switch main
git pull --rebase upstream main
git push origin main
```

Vì các commit riêng chỉ nằm ở file mới (`FORK.md`, `docs/fork/`, `.github/workflows/release-build.yml`) và các điểm sửa nhỏ có chủ đích, `rebase` hằng tuần gần như không xung đột. Không sửa lịch sử của `upstream/main`, không force-push `main` sau khi đã đẩy.

## Build và release

- Quy ước version lấy từ `launcher/src-tauri/tauri.conf.json`; `scripts/build-release.ps1` bắt buộc 5 chỗ khớp nhau (`launcher/src-tauri/Cargo.toml`, `launcher/src-tauri/Cargo.lock`, `launcher/src-tauri/tauri.conf.json`, `launcher/package.json`, mục đầu tiên trong `CHANGELOG.md`) và chỉ nhận dạng `X.Y.Z`, `X.Y.Z-beta.N`, `X.Y.Z-rc.N`.
- Build trên GitHub: thả tag `vX.Y.Z` (khớp version trong repo) hoặc chạy workflow **Release build (Windows)** bằng `workflow_dispatch`. Workflow gọi `scripts\build-release.ps1` (Rust 1.98.1 theo `rust-toolchain.toml`, Node 24 + pnpm 11.21.0, NSIS, DXC của Windows SDK), rồi upload artifact `dist/vodka-win64.zip`, `dist/VODKA-Setup.exe`, `dist/SHA256SUMS.txt`, thêm gói source `vodka-fork-vX.Y.Z-source-<commit>.zip` (GPL-3.0) và tạo GitHub Release khi có tag hoặc khi tick `publish`.
- Chạy tay bằng GitHub CLI (sau khi đã cài `gh` và `gh auth login`):

```powershell
gh workflow run release-build.yml --ref main -f publish=true -f tag=v0.7.6
gh run watch
```

- Build tại máy (cần Rust 1.98.1, Node 24 + pnpm 11.21.0, NSIS, DXC):

```powershell
.\scripts\build-release.ps1
```

- Release đầu tiên của fork: https://github.com/yxngmatew/vodka/releases/tag/v0.7.6 (`VODKA-Setup.exe`, `vodka-win64.zip`, `SHA256SUMS.txt`, zip source), dựng bởi workflow trên runner `windows-2025` (run #2, 10m40s). Trước khi cắt bản kế tiếp, chạy `.\scripts\bump-version.ps1 -Version 0.7.7 -Title "..."` rồi đẩy tag `v0.7.7` (hoặc dispatch với `publish=true`, `tag=v0.7.7`).

- Kiểm tra đóng gói không cần build đầy đủ: `.\scripts\tests\build-release.ps1` (workflow `check.yml` của upstream chạy sẵn).

## 3. Updater

- `launcher/src-tauri/src/updater.rs` chỉ trỏ GitHub của fork (`REPO = "yxngmatew/vodka"`), bỏ hẳn mirror `git.gtahub.st`; link Releases/báo lỗi cũng trỏ fork.
- Một release chỉ được coi là bản cập nhật (lúc Check, khi liệt kê Previous versions và lúc cài/rollback) khi có đúng một asset `vodka-fork-v<version>-source-<commit>.zip` khớp URL tải chuẩn của fork — archive do workflow fork tạo từ commit build. Release thiếu archive này hoặc archive của version khác bị từ chối.
- Bản `v0.7.6` đầu tiên của fork vẫn là version hiện tại nên `Previous versions` chưa có mục cũ nào; khi phát release mới (sau khi rebase lên upstream mới và tăng version bằng `scripts/bump-version.ps1`), máy đã cài sẽ thấy bản mới.

## 4. Danh sách việc và tiến độ

Xem [`docs/fork/TASKLIST.md`](docs/fork/TASKLIST.md). Nguồn tham chiếu để port tối ưu: `E:\GTA6\larp-more-better-source\src\larp-more-better-v0.6.0-source-58cf4da` (zip source GPL-3.0 của larp-more-better v0.6.0, engine commit `58cf4da`).
