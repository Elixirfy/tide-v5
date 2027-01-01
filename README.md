# Tide Island v5

Dynamic Island kiểu Dynamite cho KineticWE/Noctalia trên Fedora. Một pill
animate từ đồng hồ sang overview, Control Center, workspace, launcher,
calculator, lịch, timer, theme, hình nền và menu nguồn. Preview thông báo
mới bằng icon ứng dụng, tiêu đề thật và phần nội dung ngắn khi gate
Noctalia xác minh an toàn.

Giao diện theo locale hệ thống (en_US/vi_VN), màu tự cập nhật từ palette
Noctalia, vùng reserve cố định 52 px mặc định. Theme/hình nền: di chuyển
bằng phím hoặc scroll để preview, Enter/Áp dụng để đổi thật, Esc/hủy để
quay về palette hiện tại. Carousel trượt và biến hình liên tục, chuyển hướng ngay khi nhận phím/scroll
mới. Gradient sương cố định ở hai mép, giữ rõ mục được chọn ở giữa.
Noctalia vẫn là nguồn thiết lập thật. Launcher prewarm để tránh hitch lần
mở đầu. Tối ưu tìm app/lịch/scanning hình nền và cleanup cue, giữ nguyên
chất lượng ảnh, chuyển động và hành vi; chưa có số đo giảm RAM.
Không cần cài bộ font hay runtime bổ sung.

## Chạy thử hoặc chuyển bar an toàn

Trong phiên Wayland/KineticWE, giải nén hoặc clone vào thư mục riêng.
Preview trực tiếp (không ẩn Tide, không bật supervisor hoặc autostart):

```bash
P="$HOME/Downloads/tide-island-v5" # sửa theo thư mục thực tế
qs --no-duplicate -p "$P"
```

Terminal khác: `qs -p "$P" ipc call island ready`, `status`,
`toggleControlCenter`. Thử hover, workspace, keyboard/ESC, click-through,
workarea và Floating Wallhaven. Dừng preview bằng Ctrl+C; nếu hai bar
chồng nhau, chỉ trong bản thử có thể đặt `reserveSpace: false`.

Sau khi preview đạt, dùng controller từ chính thư mục project:

```bash
./scripts/tide-island check   # preflight chỉ đọc, không đổi bar
./scripts/tide-island start   # chỉ ẩn Noctalia sau handshake của Island
./scripts/tide-island status
./scripts/tide-island stop    # xác nhận bar Noctalia hiện trước khi dừng
./scripts/tide-island --rollback  # phục hồi bar, kể cả state cũ
```

Không tham số là toggle; `--config /đường/dẫn/project` chọn config riêng.
Không chạy cùng script toggle cũ hoặc instance Quickshell thủ công.
Controller chấp nhận Quickshell ≥0.3.2 (Qt tương thích), Noctalia-kwe
5.8+ trong major 5, Linux pidfd/Python ≥3.11 và KWin D-Bus đúng schema.
Để tránh ảnh hưởng bar khác: một output, một bar Noctalia enabled, đang
hiện và desktop đã unlock; không auto-hide/smart auto-hide hoặc override
màn hình làm thay đổi visibility/reserve. Nếu không xác minh được, giữ
bar gốc và có thể dùng preview trực tiếp.

Island crash làm supervisor khôi phục Noctalia; standby sentinel phục hồi
nếu supervisor bị kill. Kiểm tra IPC mỗi 8 giây, config mỗi 60 giây;
khi binary phụ thuộc thay đổi hoặc KWin đổi owner, phục hồi bar rồi kiểm
tra compatibility lại. Không tự chạy lại Island: cần `start` trực tiếp.
Nếu chưa xác nhận Noctalia hiện, giữ Island nếu còn sống và thử lại với
backoff; không restart Noctalia/KWin, không sửa TOML, theme, Accordion hay
Wallhaven. Không đăng ký service/autostart.

Cập nhật an toàn (nếu dùng Git), từ thư mục clone:

```bash
./scripts/tide-island update
```

Chỉ fetch nhánh main từ origin HTTPS chính thức
(`https://github.com/Elixirfy/tide-v5.git`), chỉ fast-forward checkout main
sạch, không reset/force/stash. Không có bản mới thì không dừng Island.
Có bản mới thì phục hồi Noctalia và xác nhận Island đã dừng trước khi
merge; chạy `check` bằng controller mới. Giữ Noctalia sau cập nhật,
kể cả khi check lỗi; chạy `./scripts/tide-island start` khi sẵn sàng.

Để **một lệnh vừa cập nhật vừa khởi động**, cài launcher cố định bên
ngoài checkout **một lần** (giả sử clone ở `~/Projects/tide-v5`):

```bash
mkdir -p ~/.local/bin
install -m 755 ~/Projects/tide-v5/scripts/tide-launch ~/.local/bin/tide-launch
~/.local/bin/tide-launch
```

Nếu clone ở vị trí khác, truyền đường dẫn tuyệt đối, ví dụ
`TIDE_ISLAND_DIR="$HOME/tide-v5" ~/.local/bin/tide-launch`.
Launcher gọi `scripts/tide-island update`; chỉ sau khi thành công mới
chạy lại đúng đường dẫn `scripts/tide-island start` (file mới nếu vừa
update). Nếu không có bản mới và Island đã active thì start là no-op.
Nếu update thất bại thì không thử start; Noctalia/Island hiện có được
giữ theo cơ chế rollback. Launcher nằm ngoài Git, không bị thay thế
giữa chừng. Không cần cài lại launcher mỗi lần có bản mới: tên file
`scripts/tide-island` và giao diện `update`/`start` là hợp đồng ổn định.

Dừng helper Island cũ trước khi dùng launcher mới; nếu vẫn có marker
legacy trong runtime, launcher từ chối để tránh hai cơ chế tranh bar.
Không chạy Git thủ công hoặc start từ phiên khác trong lúc update.
Cần Git, Python và phiên Wayland hiện tại; không cập nhật bản preview
đang chạy. Bản cũ chưa có lệnh update: thực hiện `--rollback`, xác nhận
Noctalia hiện và dùng `git pull --ff-only` một lần. Với gói tải về,
giải nén vào thư mục riêng. Đừng tự bật autostart.

Khi cả hai watchdog chết, session đóng hoặc Noctalia không còn phản hồi,
không thể đảm bảo fallback. Khẩn cấp khi native IPC trở lại:
`noctalia-kwe msg bar-show`; kiểm tra `noctalia-kwe msg status` có
`barVisible: true` rồi mới Ctrl+C/dừng **đúng config** Island thủ công
(`qs kill -p "$P"`). Journal hỏng/lost không cho phép kill PID không xác
minh. Trạng thái `barVisible` là xác nhận IPC, không chứng minh pixel render
hay exclusive zone; cần nghiệm thu trên KineticWE thật.

Thông báo dùng icon ứng dụng đã cài (không lấy ảnh/icon từ payload),
summary thật và tối đa hai dòng body. Không thêm nhãn tên app hoặc tự
đoán người gửi/ảnh đính kèm; dùng đúng text Noctalia cung cấp. Pill cao
78 px, chiều rộng theo text 248–560 px (giới hạn thêm theo màn hình).
Cue app-only hoặc icon chuông nếu thiếu dữ liệu/icon; title-only hợp lệ.

Noctalia đã xử lý text trước khi API trả về; Island không phân loại
lại tin nhắn/ảnh hoặc giải nghĩa HTML lần hai. API không trả imageData,
preview, sender hay quyết định toast nội bộ, nên chỉ dùng text đã cung
cấp (kể cả mô tả ảnh thật), không tự tạo mô tả.

Không đọc lịch sử, không lưu hoặc log nội dung. Chỉ preview ID mới còn
active khi gate lock/DND/filter/API an toàn; giữ nguyên Noctalia và toast
native. Loại nội dung xác thực rõ ràng. Khi mất gate/lease, đóng hoặc
thay notification (cùng ID), hết hạn hay dismiss, xóa preview; helper cũ
không được phát lại, kiểm tra lại ID sau fresh gate. Snapshot
1 giây có thể bỏ qua thông báo rất ngắn và đóng native được nhận ra
ở snapshot kế tiếp, không replay. Click mở history Noctalia, không tự
chạy action/URL. Tắt/bật riêng trong Control Center bằng công tắc **Island notification previews**
(Chỉ trên Island), không đổi DND, lịch sử hoặc toast Noctalia. Tắt xóa
preview và dừng helper, bật lại lấy baseline mới (không phát lại thông báo cũ).
Tùy chọn chỉ lưu một boolean ở thư mục state per-shell của Quickshell
`notification-preview`; file thiếu dùng mặc định Config, sai định dạng/lỗi
đọc thì tắt. Nếu ghi lỗi, trạng thái phiên vẫn có hiệu lực và hiển thị
chưa lưu. `enableNotificationIsland: false` trong Config luôn là khóa tắt
cứng, công tắc không được vượt qua.

Workspace giữ UUID và launcher giữ app ID khi danh sách thay đổi; phím
Escape hủy được ngay khi Island đang morph. Picker wallpaper kiểm tra lại
nguồn và màn hình trước Apply; theme lấy readback thực, preview lỗi có thể
thử lại khi mở. Start bị hủy hoặc mất kiểm tra an toàn sẽ rollback, không
báo active chỉ vì IPC trả exit 0.

Xem [VERIFICATION.md](VERIFICATION.md) về kết quả và giới hạn cloud;
coder đọc [AGENTS.md](AGENTS.md) và hướng dẫn module tương ứng.
