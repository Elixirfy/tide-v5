# Tide Island v5

Dynamic Island kiểu Dynamite cho KineticWE/Noctalia trên Fedora. Một pill
animate từ đồng hồ sang overview, Control Center, workspace, launcher,
calculator, lịch, timer, theme, hình nền và menu nguồn. Preview thông báo
mới bằng icon ứng dụng, tiêu đề thật và phần nội dung ngắn khi gate
Noctalia xác minh an toàn. Cả tiêu đề và nội dung dùng font, cỡ 15 logical px,
độ đậm DemiBold và khoảng chữ như đồng hồ idle; giữ title một dòng, body
tối đa hai dòng và elide.

Giao diện theo locale hệ thống (en_US/vi_VN), màu tự cập nhật từ palette
Noctalia, vùng reserve cố định 42 logical px mặc định (pill thu gọn kết
thúc ở y=40, thêm 2px qua Config.windowGap). Không thay gap của KineticWE.
Theme/hình nền: di chuyển
bằng phím hoặc scroll để preview, Enter/Áp dụng để đổi thật, Esc/hủy để
quay về palette hiện tại. Carousel trượt và biến hình liên tục, chuyển hướng ngay khi nhận phím/scroll
mới. Gradient sương cố định ở hai mép, giữ rõ mục được chọn ở giữa.
Noctalia vẫn là nguồn thiết lập thật. Picker hình nền dùng thư mục cấu hình
Noctalia; khi để trống, dùng XDG Pictures mặc định của Noctalia, chỉ quét ảnh
trực tiếp, tối đa 40 mục, không quét theo thư mục cha của ảnh hiện tại. Launcher prewarm để tránh hitch lần
mở đầu. Tối ưu tìm app/lịch/scanning hình nền và cleanup cue, giữ nguyên
chất lượng ảnh, chuyển động và hành vi; chưa có số đo giảm RAM.
Không cần cài bộ font hay runtime bổ sung.

### Báo tài nguyên đang được sử dụng

Pill chỉ rộng thêm khi PipeWire có kết nối capture phù hợp: chấm xanh
microphone, đỏ camera, vàng chia sẻ màn hình (tự điều chỉnh tương phản
với theme). Hover pill để mở overview, xem loại tài nguyên và tên ứng dụng
nếu trạng thái unlock vừa được Noctalia xác nhận. Rời hover, khóa máy,
mất kết nối hoặc không xác minh được unlock sẽ ẩn tên ứng dụng. Không có
capture thì không chừa khoảng trống; reserve vẫn 42px. Độc lập với DND
và thiết lập preview thông báo.

Dựa trên liên kết capture thực tế, không phải app đang mở; stream còn liên
kết dù tạm dừng/mute vẫn có thể được báo. Không đọc audio/video, tiêu đề,
người tham gia, nội dung hay thời lượng cuộc gọi. Không thu thập tên ngoài
hover, lịch sử hoặc log app. Chỉ nhận diện metadata PipeWire; chưa bao phủ
camera V4L2 truy cập trực tiếp, mọi backend chia sẻ màn hình hoặc regex
lọc riêng của Noctalia. Nếu PipeWire/backend unavailable, không bịa trạng thái.

## Phát triển và tài liệu

Mỗi thay đổi chức năng, sửa lỗi hoặc quyết định kiến trúc phải cập nhật
README, AGENTS, VERIFICATION và skill/context liên quan trước khi commit/push;
ghi đúng cách sử dụng, kiểm thử, giới hạn và trạng thái hiện tại. Quy trình:
[documentation discipline](.agents/skills/documentation-discipline/SKILL.md),
[instructions](AGENTS.md) và [kết quả kiểm thử](VERIFICATION.md).
Đưa giải thích và ghi chú vào Markdown, chỉ giữ comment code tối thiểu
cần thiết cho an toàn và các hành vi khó hiểu.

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
nguồn và màn hình trước Apply; khi danh sách sắp xếp lại sau readback, giữ
ảnh đang chọn ở giữa theo path, không theo index cũ. Danh sách cùng thư mục
luôn giữ thứ tự path ổn định khi đổi hình nền; chỉ thay đổi do ảnh thêm/xóa
hoặc nguồn thư mục thật đổi. Theme lấy readback thực, preview lỗi có thể
thử lại khi mở. Start bị hủy hoặc mất kiểm tra an toàn sẽ rollback, không
báo active chỉ vì IPC trả exit 0.

Xem [VERIFICATION.md](VERIFICATION.md) về kết quả và giới hạn cloud;
coder đọc [AGENTS.md](AGENTS.md) và hướng dẫn module tương ứng.

### Điều hướng và phím tắt mở trang Island

Từ overview, các nút **Search / Wallpaper / Theme / Timer / Controls** mở
thành phần nội bộ ngay trong Island. Search mở trình tìm ứng dụng hoặc
máy tính (`=...`), Tab chọn nhóm công cụ, Space/Enter mở mục được chọn.
Wallpaper và Theme trở về trang đã mở chúng (overview hoặc launcher);
mở trực tiếp từ phím tắt ngoài desktop thì Escape thu nhỏ Island.
Những nút có ↗ (Wallhaven, Clipboard, Noctalia history/settings) là
handoff rõ ràng tới Noctalia: Island thu nhỏ trước khi panel native mở.
Trong mode thông báo độc lập, history vẫn ở Control Center của Island.

Trong KineticWE Settings → Keybinds → Custom Commands, thêm lệnh theo
đường dẫn **tuyệt đối** của checkout đang chạy qua controller. Ví dụ
`/home/<user>/Projects/tide-v5/scripts/tide-island open-page search`:

| Phím | Đối số `open-page` | Trang nội bộ |
| --- | --- | --- |
| Super+Alt+Space | search | Tìm ứng dụng, tính toán |
| Super+Alt+W | wallpaper | Chọn hình nền |
| Super+Alt+T | theme | Chọn theme |
| Super+Alt+C | control | Control Center |

Giữ nguyên Super+Space của Noctalia; kiểm tra xung đột trước khi gán.
Phím tắt chỉ mở trang của Island đang hoạt động, không tự start,
không mở panel Noctalia nếu thất bại và không áp dụng theme/hình nền.
Nhấn lại vẫn ở trang đó; Esc đóng/quay lại. Không trỏ vào cấu hình
Island legacy. Gỡ các Custom Commands vừa thêm để hoàn tác phím tắt.
Tùy chọn KDE service entry ẩn khỏi app launcher (không autostart):
[`scripts/tide-shortcuts` và hướng dẫn](scripts/SHORTCUTS.md) chỉ render
template, có preflight xung đột + readback/rollback. Hai cách không dùng
đồng thời cho cùng phím. Khi dùng KDE entry, refresh đúng cache và locale
của KineticWE đang chạy, không phải cache mặc định của terminal.
Đăng ký live trên Fedora/KineticWE đã được xác nhận 4/4, giữ nguyên owner;
phím vật lý/UX vẫn cần nghiệm thu. Không tự cài trên máy khác.

### Chế độ thông báo độc lập (opt-in, D-Bus cô lập đã kiểm thử; Wayland chưa nghiệm thu)

Chế độ mặc định vẫn chỉ đọc Noctalia như mô tả phía trên. Chế độ độc lập có receiver FDO riêng dùng Python/Gio, preview và lịch sử tối đa 30 mục trong RAM tại Control Center, action/close theo đúng sender, DND riêng của Island và gate màn hình khóa. Nếu ứng dụng gửi rồi thoát (ví dụ notify-send), preview vẫn theo timeout gốc; nút action bị vô hiệu, mục được giữ theo chính sách lịch sử, và thông báo thường trực không còn sender được giới hạn 6 giây. Khi lịch sử đang mở, mục mới, thay đổi hoặc hết hạn tự làm mới danh sách kể cả khi preview tắt; đóng lịch sử thì dừng truy vấn. Đổi DND chặn hiển thị ngay và chỉ mở lại sau khi receiver xác nhận trạng thái mới. Không lưu lịch sử ra đĩa, không giải mã dữ liệu ảnh hay tự mở đường dẫn, không chuyển lịch sử cũ Noctalia; hiện chưa hỗ trợ âm thanh, inline reply hoặc activation token. Các bộ lọc/monitor route native tùy chỉnh không được tự diễn giải; mode từ chối nếu chưa hỗ trợ. Chỉ chế độ riêng thay thế việc nhận thông báo FDO từ app bên ngoài, không thay toàn bộ Noctalia: thông báo nội bộ native vẫn có thể đi qua toast (kể cả bypass DND).

Chế độ độc lập chỉ khởi động khi người dùng chủ động tắt riêng daemon thông báo Noctalia, xác nhận tên D-Bus `org.freedesktop.Notifications` không có chủ, rồi chạy `./scripts/tide-island check --independent-notifications` và `./scripts/tide-island start --independent-notifications`. Một lần chuyển chế độ thủ công (giữ DND như hiện tại):

```bash
./scripts/tide-island --rollback
noctalia-kwe msg config-get notification.enable_daemon
noctalia-kwe msg config-set notification.enable_daemon false
noctalia-kwe msg config-get notification.enable_daemon
busctl --user --auto-start=no call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus NameHasOwner s org.freedesktop.Notifications
```

Chỉ tiếp tục khi cấu hình trả về `false` và bus trả `b false`. Dừng nếu không đúng; không chạy đồng thời daemon khác. Không sửa cấu hình Noctalia tự động, không đổi DND native; chỉ receiver đúng tiến trình con của Island được chấp nhận làm chủ tên D-Bus.

Dừng/rollback khôi phục bar Noctalia, dừng Tide và receiver, nhưng **không tự bật lại daemon thông báo Noctalia**: tùy chọn native tồn tại qua đăng xuất, và native có thể thay chủ tên D-Bus. Chỉ sau khi Tide đã dừng, xác nhận không còn receiver hoặc bên thứ ba sở hữu tên D-Bus rồi mới chủ động bật lại daemon Noctalia. `noctalia-kwe msg config-set notification.enable_daemon true` là thao tác thủ công, không chạy khi có daemon khác đang giữ tên; giữ DND hiện tại nếu cần tránh crash toast native. Nếu còn lỗi/race báo trạng thái và không cố bật. Launcher mặc định không tự kích hoạt chế độ độc lập; start mặc định từ chối nếu native daemon đang tắt. Từ phiên bản launcher hỗ trợ mode riêng, dùng một lệnh **`~/.local/bin/tide-launch --independent-notifications`** để cập nhật và khởi động Tide ở mode riêng. Flag là lựa chọn tường minh cho từng lần chạy, không lưu chế độ tự động. Khi không có bản mới, receiver đang chạy đúng quyền giữ nguyên; khi có bản mới, updater xác minh receiver/guard trước khi dừng, phục hồi bar, xác nhận tên D-Bus trống, mới fast-forward và check lại mode riêng từ controller mới. Nếu bất kỳ bước nào lỗi, không khởi động bản mới và không tự bật daemon native. Launcher cũ không có flag vẫn từ chối an toàn khi mode riêng đang chạy. Nếu đã cài launcher cũ, một lần dừng Tide rõ ràng, chạy `./scripts/tide-island update`, rồi cài lại bằng `install -m 755 scripts/tide-launch ~/.local/bin/tide-launch`; sau đó dùng flag mode riêng.

Island dùng font chữ mặc định của Qt/hệ thống (cả body và display), giữ kích thước, độ đậm và icon vector riêng. Không bundle font; nếu đổi font hệ thống, mở lại Island khi cần.

### Tự khởi động Tide khi đăng nhập KineticWE (opt-in)

Chỉ dùng sau khi mode thông báo độc lập đã được cấu hình (native daemon false), clone ở `~/Projects/tide-v5`. Fedora/KineticWE 0.2.3 khởi tạo `kineticwe-session.target` rồi mới khởi động Noctalia; unit Tide chỉ chờ bất đồng bộ tối đa 60 giây, xác minh đúng compositor, socket và native shell hiện tại, màn hình mở khóa, tên thông báo D-Bus trống, rồi gọi guard `start --independent-notifications` đúng một lần. Không fetch Git, không cập nhật tự động, không sửa cấu hình native, không tự restart khi lỗi. Nếu user đã mở Tide thủ công hoặc có daemon khác, bỏ qua/từ chối thay vì tranh quyền. Nếu journal phục hồi có dấu socket khác phiên hiện tại nhưng guard/sentinel cũ chưa kết thúc, unit chờ trong cùng giới hạn 60 giây, không can thiệp tiến trình phiên trước; khi chúng đã dừng và không còn pending, guard xử lý journal cũ như khi khởi động thủ công. Journal của phiên hiện tại hoặc không rõ nguồn gốc phải được giữ nguyên và không được nhận quyền sở hữu. Nếu vẫn khóa hoặc shell chưa sẵn sàng sau 60 giây, mở khóa rồi chạy `./scripts/tide-island start --independent-notifications` thủ công.

Cài một lần (không dùng `--now`, không buộc đăng xuất/restart):

```bash
mkdir -p ~/.config/systemd/user
install -m 644 scripts/systemd/tide-island-autostart.service ~/.config/systemd/user/
systemctl --user daemon-reload
systemctl --user enable tide-island-autostart.service
```

Tắt cơ chế tự khởi động ở lần đăng nhập sau: `systemctl --user disable tide-island-autostart.service` (không cần dừng Tide hiện tại). Dừng Tide đang chạy dùng controller `./scripts/tide-island --rollback`. Native daemon vẫn do người dùng bật/tắt thủ công; khi Tide không khởi động được, bar Noctalia giữ nguyên, nhưng thông báo native vẫn tắt. Xem lỗi khởi động qua `systemctl --user status tide-island-autostart.service` (chỉ log trạng thái, không log nội dung thông báo). Nếu cả guard và sentinel bị kill cưỡng bức cùng lúc, hoặc Noctalia không thể phản hồi, giới hạn fallback cũ vẫn áp dụng. Unit bị stop cưỡng bức sau timeout 45 giây không thể bảo đảm phục hồi native trong trường hợp đó. Không thử logout thật chỉ để kiểm thử source.
