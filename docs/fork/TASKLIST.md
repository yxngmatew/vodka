# Tasklist — vodka fork (`yxngmatew/vodka`)

Cập nhật lần cuối: 2026-12-16. Ký hiệu: `[x]` xong, `[-]` đang làm, `[ ]` chưa làm, `[~]` không port (có lý do).

## 0. Trạng thái nền

| Hạng mục | Giá trị | Ghi chú |
| :--- | :--- | :--- |
| Upstream | `skuza-oss/vodka` `main` `0f331e0` (v0.7.6) | `git rev-list --left-right --count main...upstream/main` = `0 0` lúc clone |
| Fork | `yxngmatew/vodka` | clone về `E:\GTA6\vodka-fork`, remote `upstream` đã thêm |
| Nguồn tham chiếu larp-more-better | https://github.com/larp-more-better/larp-more-better tag `v0.6.0` | repo chỉ chứa package (`bin/`, launcher, ps1); **source engine** nằm trong asset release `larp-more-better-v0.6.0-source-58cf4da.zip` (GPL-3.0), đã tải về `E:\GTA6\larp-more-better-source\src\larp-more-better-v0.6.0-source-58cf4da` |
| Quan hệ hai mã nguồn | cùng gốc `larp` nhưng đã tách nhánh mạnh | vodka 0.7.6 có `fast_bcpack` crate thay decoder BCPack cũ; larp-more-better vẫn dùng decoder cũ + `bcpack/avx2.rs`, `bc7_fast.rs`. Crate `larp-shader` của larp-more-better có ~195 file, vodka ~78 file |

## 1. Hạ tầng fork, build, release

- [x] **F-01** Clone fork, thêm remote `upstream`, xác nhận fork trùng khít upstream tại thời điểm clone.
- [x] **F-02** `FORK.md` + `docs/fork/TASKLIST.md` (quy ước nhánh, sync, release, tiến độ).
- [x] **F-03** `.github/workflows/release-build.yml`: build Windows release bằng runner `windows-2025` qua `scripts\build-release.ps1`, upload artifact (`vodka-win64.zip`, `VODKA-Setup.exe`, `SHA256SUMS.txt`, zip source GPL-3.0), tạo GitHub Release khi push tag `v*` hoặc `workflow_dispatch` có `publish=true`.
- [x] **F-04** Chạy thử workflow trên GitHub, xác nhận artifact và Release `v0.7.6`:
  - Run #1 (artifact, `head=71e5866`): success, 13:42:40Z → 14:00:57Z (18m17s, cache Cargo trống), artifact `vodka-release-71e5866...` 49.957.220 byte.
  - Run #2 (`publish=true`, `tag=v0.7.6`, `head=81710c4`): success, 14:03:23Z → 14:14:03Z (10m40s, có cache). Release `v0.7.6` đã tạo trên fork: `VODKA-Setup.exe` 15.140.208 byte, `vodka-win64.zip` 21.029.844 byte, `SHA256SUMS.txt` 270 byte, `vodka-fork-v0.7.6-source-81710c4.zip` 14.148.044 byte. Link: https://github.com/yxngmatew/vodka/releases/tag/v0.7.6
  - Lưu ý: các bản Release sau nên dùng tag khác (tăng version bằng `scripts/bump-version.ps1`) để không ghi đè release `v0.7.6` này.
- [x] **F-05** Script `scripts/bump-version.ps1`: sửa 6 chỗ version (`apps/larp/Cargo.toml`, `Cargo.lock`, `launcher/src-tauri/Cargo.toml`, `launcher/src-tauri/Cargo.lock`, `launcher/src-tauri/tauri.conf.json`, `launcher/package.json`) + mở mục `CHANGELOG.md` nếu cần; `-Check` để đối chiếu; đã thử bump `0.7.6` → `0.7.7-rc.1` → `0.7.7` trên bản sao tạm.
- [ ] **F-06** Workflow `upstream-check.yml` (chạy tuần): báo hoặc mở PR khi `upstream/main` có commit mới; để trống nếu chưa muốn tự động hoá.
- [x] **F-07** Trỏ launcher về release của fork để tự cập nhật không bị kéo về bản upstream:
  - `launcher/src-tauri/src/updater.rs`: `REPO = "yxngmatew/vodka"`; `Source` chỉ còn `GitHub` (bỏ nhánh Mirror `git.gtahub.st` ở `api()`, `page()`, `allowed_update_url`, `check()`, `install_and_restart`; fallback tải lại từ mirror đã xoá). Giữ tên asset `vodka-win64.zip` và `SHA256SUMS.txt` (workflow xuất đúng tên này).
  - `launcher/src-tauri/src/updater/history.rs`: `fetch`/`list`/`previous_releases`/`rollback` chỉ gọi GitHub của fork; `info()` chỉ nhận release có đúng một asset `vodka-fork-v<version>-source-<commit>.zip` khớp URL tải chuẩn của fork (asset này do workflow fork tạo từ chính commit build bằng `git archive`). Release không có source archive của fork, hoặc có archive của version khác, bị từ chối ở cả lúc kiểm tra lẫn lúc cài/rollback. Thêm test `release_without_fork_source_archive_is_not_an_update`, đổi fixture có asset source; test mạng `#[ignore]` đổi thành `fork_release_is_usable`.
  - `main.rs` `COMMUNITY_LINKS["releases"]`, `diagnostics.rs` `ISSUE_URL`, test `diagnostics/tests.rs` trỏ `github.com/yxngmatew/vodka`.
  - Ý nghĩa "chỉ update version source từ dự án gốc": cùng version với upstream (`v0.7.6` hiện tại) được workflow fork rebase lên `skuza-oss/vodka` rồi build lại; updater chỉ nâng khi fork phát release có source archive, không bao giờ lấy asset của upstream; `CURRENT_VERSION` vẫn là version source.
- [ ] **F-08** (Đề xuất) Quy ước tag: dùng `vX.Y.Z` khi đã có kiểm chứng, `vX.Y.Z-rc.N` cho bản thử nghiệm (build-release chấp nhận `-rc.N`, tag phải khớp version trong repo).

## 2. Port tối ưu từ larp-more-better (source `58cf4da`)

Nguyên tắc: chỉ port từng đơn vị độc lập, mỗi đơn vị phải qua `cargo test -p <crate>` và chạy được ít nhất một lần với game thật trước khi sang đơn vị kế. Không copy nguyên file của larp-more-better sang vodka; vodka 0.7.6 có nền `larp-gpu`/`rt.rs`/`pipeline` viết lại khác hẳn.

### 2.1 Shader compiler (`crates/larp-shader`)

| ID | Việc | Nguồn larp-more-better | Trạng thái | Ghi chú |
| :--- | :--- | :--- | :--- | :--- |
| S-01 | Rà từng pass tối ưu mới: `uniform_analysis.rs` (76K), `guarded_facts.rs` (16K), `cbv_remat.rs` (17K), `half_lanes.rs` (14K), `bounded_loops.rs` (63K), `finite_legacy_mul.rs` (96K), `flm_bounds.rs` (28K), `gfx_flow.rs` (15K), `bitcode_passes.rs` (41K), `pressure.rs` (12K), `trial.rs` (3K) | `crates/larp-shader/src/emit/bitcode/opt/*` | `[ ]` TODO | `opt.rs` của vodka là một file 812K; lmb đã tách thành `opt.rs` + `opt/*`. Cần xác định pass nào độc lập, pass nào phụ thuộc `guarded_facts`/`known` dùng chung, rồi port từng pass. |
| S-02 | `fuse_fmad` / FLM3 | `crates/larp-shader/src/emit/bitcode/opt/flm3.rs`, `build.rs` | `[ ]` TODO (P3) | 112K, gắn với bảng tham số build; rủi ro sai số thấp nhưng khó rà, chỉ làm sau khi S-01 ổn định |
| S-03 | `shader_tune_table.json` (bảng tune theo hash shader) | `crates/larp-game/src/seed_pipelines*`, `shader_tune_table.json` (package) | `[ ]` TODO (P3) | Hash gắn với bản dịch của larp-more-better; không copy mù. Nếu muốn dùng phải sinh lại hash từ chính vodka. |
| S-04 | Bằng chứng kiểm thử: `opt.rs` có `mod ..._tests`, `by_hash` có test riêng | `crates/larp-shader/src/emit/...` | `[ ]` TODO | Chạy `cargo test -p larp-shader` sau từng pass |

### 2.2 GPU / bộ nhớ / CPU

| ID | Việc | Nguồn larp-more-better | Trạng thái | Ghi chú |
| :--- | :--- | :--- | :--- | :--- |
| G-01 | 2 MiB large pages (`LARP_LARGE_PAGES=0|auto|1`, `MEM_LARGE_PAGES`, `SeLockMemoryPrivilege`) cho arena mimalloc và buffer lớn | `crates/larp-core/src/large_pages.rs` | `[ ]` TODO (P2) | vodka dùng `mimalloc` 0.1.52 (`Cargo.toml`); cần nối vào chỗ cấp arena/buffer của vodka, opt-in mặc định tắt |
| G-02 | Hook thu hồi bộ nhớ một lần sau warmup (`mi_collect(true)`) | `crates/larp-core/src/ram_hooks.rs` | `[ ]` TODO (P2) | Nhỏ, độc lập; tìm điểm kết thúc warmup trong `larp-gpu` của vodka để gọi |
| G-03 | `thread_policy.rs`: chính sách SMT (`LARP_SMT_POLICY`, ưu tiên core vật lý, hybrid-auto) | `crates/larp-core/src/thread_policy.rs` | `[ ]` TODO (P2) | vodka đã có `LARP_CORES=fast|primary|title|free` trong `placement.rs` (bám core vật lý) — không trùng hẳn; chỉ port phần `LARP_SMT_POLICY`/hybrid nếu gặp vấn đề trên CPU Intel hybrid |
| G-04 | Giới hạn stream memory 2880 MiB → 4000 MiB cho card 8/10 GiB | `crates/larp-gpu/src/pager.rs`, `hooks.rs` | `[~]` | vodka 0.7.6 không còn hằng `2880` trong `pager.rs`; nó dùng `xmem_set_stream_budgets` + `stream_budget`/`card_budget` khác kiến trúc. Bỏ qua. |
| G-05 | Memory mode "Low RAM" + preset trong launcher/F10 | `crates/larp-hle/src/settings/extra.rs`, `settings/look.rs`, `settings/overlay.rs`, launcher | `[ ]` TODO (P3) | Cần map sang schema settings của vodka, giữ tương thích `settings.ini` |
| G-06 | `LARP_PIPELINE_CACHE_DIR` (đặt thư mục cache pipeline riêng) | `crates/larp-core/src/config.rs`, `crates/larp-hle/...` | `[ ]` TODO (P3) | vodka hiện cố định cache cạnh package; tiện cho nhiều máy nhưng không phải ưu tiên |
| G-07 | Port `rt/opt.rs`: memo prebuild, kept place, live lean, no positions, one read | `crates/larp-gpu/src/rt/opt.rs` | `[ ]` TODO (P3) | Không drop-in: `rt.rs` vodka (372K) đã viết lại khác nền lmb (470K). Chỉ nên xem ý tưởng từng mục và tự cài trong `rt.rs` vodka. |
| G-08 | Parallel shader precompilation kiểu lmb | `crates/larp-gpu/src/pipeline/make.rs` | `[~]` | vodka 0.7.6 đã có worker shard ghi pipeline blob (`pipeline/blobs.rs`); đánh giá lại sau khi đo thực tế |
| G-09 | Cache 4 packfile `cache-v06` | `crates/larp-gpu/src/shader_cache.rs` | `[~]` | Định dạng cache riêng của larp-more-better, xung đột trực tiếp với cơ chế tương thích cache v0.7.2 của vodka (`tests/v072_cache_compat.rs`). Không port. |
| G-10 | BCPack AVX2 / BC7 fast (`bcpack/avx2.rs`, `bc7_fast.rs`) | `crates/larp-formats/src/bcpack/*` | `[~]` | vodka 0.7.6 đã dùng crate `fast_bcpack` (nhanh hơn decoder cũ); không cần port. |
| G-11 | `seed_pipelines` (danh sách key pipeline có sẵn) | `crates/larp-game/src/seed_pipelines*` | `[ ]` TODO (P3) | Danh sách gắn với bản build cụ thể; chỉ dùng nếu sinh lại từ vodka |

### 2.3 HLE / input / launcher (không phải tối ưu hiệu năng, cân nhắc sau)

| ID | Việc | Nguồn larp-more-better | Trạng thái | Ghi chú |
| :--- | :--- | :--- | :--- | :--- |
| H-01 | `LARP_RAWINPUT_THREAD` (đọc raw input chuột ở thread riêng) | `crates/larp-hle/src/modules/gameinput/mouse.rs` | `[ ]` TODO (P3) | vodka có `modules/gameinput/mnk.rs` + `mouselook.rs`; kiểm tra xem đã có cơ chế tương đương chưa |
| H-02 | `crashguard.rs`, `recguard.rs`, `spin_floor.rs`, `joinwake.rs` | `crates/larp-hle/src/` | `[ ]` TODO (P3) | Từng file nhỏ, độc lập; xem có cần cho ổn định không |
| H-03 | Audio scheduling/telemetry, DStorage destinations, Bink, theme | `crates/larp-hle/src/modules/*` | `[ ]` TODO (P3) | Không bắt buộc cho "tối ưu" |
| H-04 | Cập nhật `launcher/` (UI, kiểm tra VRAM, HDR, bug bundle) | `larp-more-better/larp-more-better` | `[ ]` | Launcher vodka là Tauri; chỉ lấy ý tưởng, không merge UI |

## 3. Đề xuất

- **Tách bạch upstream / fork**: giữ `main` bám sát `upstream/main`, mọi thay đổi nằm trong commit nhỏ, chạm ít file; không format lại file upstream. Kiểm tra `git diff --stat upstream/main` trước mỗi lần sync.
- **Đừng để launcher tự kéo bản upstream**: hiện `updater.rs` trỏ `skuza-oss/vodka`, nếu không sửa (F-07) người dùng bấm Check for updates sẽ quay về bản gốc, mất bản vá. Nên sửa trước khi phát release công khai.
- **Tên asset giữ chuẩn upstream** (`vodka-win64.zip`, `VODKA-Setup.exe`, `SHA256SUMS.txt`): launcher và updater tự cập nhật dựa vào tên này; workflow đã xuất đúng.
- **Tag/version thật**: `scripts/build-release.ps1` từ chối version lệch giữa 5 file và CHANGELOG. Với bản riêng, nên tăng patch (0.7.7) hoặc `-rc.N` chứ đừng đặt tag `v0.7.6` trùng upstream nếu muốn bản gốc vẫn phân biệt được (hoặc dùng đúng `v0.7.6` nếu chủ fork muốn thay thế bản gốc).
- **Source GPL**: khi phát Release kèm zip, luôn upload zip source (workflow đã làm) — GPL-3.0 và phía người dùng có thể đối chiếu.
- **Kiểm thử bắt buộc trước khi gộp**: `cargo test -p larp-shader`, `cargo test -p larp-gpu`, `cargo test -p larp-hle`, `scripts\check.ps1 -Scope Runtime`; chạy một bản build local với game 1.0.2.1 trước khi tag.
- **Không port `cache-v06` / `seed_pipelines` / hash tune table** trừ khi sinh lại theo vodka; đó là dữ liệu gắn với bản dịch shader của larp-more-better, rủi ro crash pipeline nếu lệch.
- **Thêm nhãn log phiên bản khi báo lỗi**: nếu sửa giao diện bug-report, hiển thị commit + version của fork để phân biệt với báo lỗi upstream.

## 4. Nhật ký tiến độ

- **2026-12-16 (đợt 2)**: F-07 xong — updater/link chỉ trỏ fork `yxngmatew/vodka`, bỏ mirror `git.gtahub.st`, chỉ nhận release có source archive của fork ở cả check/cài/rollback. `cargo test --locked` trong `launcher/src-tauri`: 309 passed, 5 failed, 8 ignored — cả 5 fail đều là `shortcut::tests::*` do môi trường (tạo/đọc `.lnk` trên máy này), không dính updater/diagnostics; các test updater/diagnostics pass hết. Riêng 2 test mạng `#[ignore]` (`fork_release_is_usable`, `official_history_tags_are_usable`) pass khi chạy `cargo test --locked -- --ignored ...`: fork trả `v0.7.6`, `vodka-win64.zip`, `GitHub: 0 eligible older releases`. (Lúc test phải tạo tạm `launcher/dist/index.html` vì `generate_context!` đòi `frontendDist`; đã xoá sau khi test.)
- **2026-12-16**: clone `yxngmatew/vodka` (trùng `skuza-oss/vodka` `0f331e0`), thêm remote `upstream`; clone package larp-more-better `v0.6.0`; tải source `58cf4da`; rà soát sự khác biệt hai mã nguồn; thêm `FORK.md`, `docs/fork/TASKLIST.md`, `.github/workflows/release-build.yml`, `scripts/bump-version.ps1`; tạo nhánh `custom`; chạy `scripts\tests\build-release.ps1` pass tại máy; đẩy `main` + `custom` lên `origin`; dispatch workflow hai lần bằng API GitHub (token lấy từ credential manager của máy) — run #1 artifact success, run #2 tạo Release `v0.7.6` với `VODKA-Setup.exe` + `vodka-win64.zip` + source zip. Chưa port tính năng tối ưu nào ngoài hạ tầng build/release.
