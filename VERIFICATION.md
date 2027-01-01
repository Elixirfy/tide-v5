# Báo cáo kiểm thử Tide Island v5 — motion, guard, tối ưu, notification

**Phạm vi:** mã nguồn phát triển và thử trên máy cloud độc lập; chưa cài
lên Fedora/KineticWE, chưa ẩn Tide/Accordion, chưa bật autostart. Bản này
thêm picker theme/hình nền điều khiển bằng phím hoặc scroll, preview cục
bộ trước khi xác nhận, gradient sương mờ ở mép, đồng bộ nguồn theme
Noctalia khi panel mở, và kỹ năng coder dùng lại trong project. Các
kết quả lịch sử bên dưới giữ nguyên bối cảnh từng revision; kết quả
bản hợp nhất guard + tối ưu và revision preview thông báo mới ở cuối tài liệu.

## Motion edition — thay đổi chỉ trong picker

So với bản picker trước, sửa/thêm đúng năm file `components/CarouselMotion.qml`,
`ThemeHero.qml`, `ThemeNeighbor.qml`, `ThemeView.qml`, `WallpaperView.qml`;
45 file production còn lại có SHA-256 giống hệt, bao gồm root shell,
state, palette/backend và launcher prewarm. Không tăng reserve.

- Một cursor số thực điều khiển vị trí/scale/size liên tục. Virtual pool
  tối đa 7 slot, tái sử dụng slot ngoài màn hình; giữ identity khi đang
  di chuyển. List nhỏ hiển thị track hữu hạn nhưng phím wrap vẫn đúng.
- Preview tiến ngay với input, còn hình đi từ pose hiện tại đến đích,
  không xếp hàng transition cũ; khi đổi hướng trong 120 ms, retarget từ
  cursor hiện tại. Duration 275–375 ms, OutCubic. Title theme duy trì
  một nhãn chuyển động xuyên suốt lúc card lớn/nhỏ. Fog ở hai mép vẫn
  cố định; center không bị giảm opacity cả item.
- Kiểm tra cadence native không capture trên bản animation-polish:
  554 khoảng callback; median 16 ms, p90 17 ms, p99 20 ms; max 54 ms
  ở lần đảo hướng hình nền hiếm (không phải FPS compositor). Tất cả
  burst logical-target checks và 0 nguồn ảnh khi ẩn đều PASS.
- Cardinality 0–60 trên bản cuối PASS bằng test fixture SVG tái tạo,
  giữ tối đa 7 slot. Geometry bản cuối 406 mẫu PASS; thứ tự card gần
  giữa ổn định, 0 duplicate identity, 0 crossover, 0 overlap samples ở
  cả hai picker, retarget về đúng đích. Pixel fog 2/2, QtTest broad
  145/145 mỗi locale và keyboard picker 143/143 mỗi locale PASS.
  Sáu ảnh picker compact bản cuối render thành công.
- Video motion bản cuối 960×540, 611 frame QML thật / 611 frame mã hóa,
  8,989 giây, không nội suy; timestamp khớp tuyệt đối (sai số 0 ms).
  Capture trung bình 67,87 frame/s, median 14 ms, p95 22 ms, max 54 ms.
  Đo trong đoạn thực sự đổi pixel: theme bình thường khoảng 49–57/s,
  theme scroll/đảo chiều nhanh 40–59/s, wallpaper 54–61/s bình thường
  và 59–63/s trong chuỗi nhanh. Đây chỉ là render software offscreen,
  không phải GPU/compositor FPS thật.

## Kết quả kỹ thuật

Các suite tương ứng code không đổi giữ kết quả bản picker trước. State,
shell adapter và QtTest trên bản motion được chạy lại như ghi dưới đây.

| Bộ kiểm thử | Kết quả |
|---|---:|
| State / timer / hover / panel entry / notification / OSD (Quickshell native) | 84/84 |
| Shell adapter / các hàm IPC / geometry / handoff | 109/109 |
| Backend D-Bus / Noctalia qua fixture | 19/19 |
| Appearance / nguồn / theme / wallpaper qua fixture (rerun) | 10/10 |
| Calculator parser | 34/34 |
| Live palette roles và đổi file màu | 4/4 |
| Chọn scheme, nguồn live và favorite override qua fixture | 15/15 |
| Notification probe Python (distro Python + GIO synthetic) | 9/9 |
| QML notification service với packet synthetic | 6/6 |
| QtTest mouse/keyboard tổng hợp, en_US | 145/145 |
| QtTest mouse/keyboard tổng hợp, vi_VN | 145/145 |
| Picker keyboard/wheel/commit/cancel, en_US | 143/143 |
| Picker keyboard/wheel/commit/cancel, vi_VN | 143/143 |
| Kiểm tra gradient pixel thật từ QML | 2/2 |
| Screenshot picker ở bản trước motion, 1080p & compact | 12/12 |

Shell adapter bản motion cuối exit 0; 438 mẫu trong chuyển động giữ reserve **52
logical px**, surface 1280×673, pill căn giữa, binding mask bám mỗi frame.
Handoff Wallhaven gửi đúng `noctalia/wallhaven:browser`; các test không
gọi lệnh session/theme/wallpaper/screenshot thật.

AppImage Quickshell cảnh báo build với Qt 6.12.0 nhưng runtime Qt 6.12.1.
Lượt appearance đầu có segmentation fault, lượt chạy lại exit 0 đủ 10
assertions. Bộ shell adapter trước đó phải sửa test-only pattern để giữ
binding `schemeVisible` mới. Lượt adapter đã sửa fixture bị native segmentation fault exit 139 sau
58 assertions thành công khi mở theme; lượt tuần tự cuối exit 0, đủ
109 assertions. Nguyên nhân crash chưa xác định chắc chắn. Lượt state/adapter/interaction
EN+VI motion cuối đều exit 0 lần đầu, không ghi nhận crash mới.
Không suy ra mức độ ổn định Wayland thật từ AppImage này; dùng binary
phù hợp Qt của Fedora.

## Picker, fog gradient và bảo trì mã nguồn

- Theme và hình nền có thể di chuyển theo phím/scroll, chọn preview
  cục bộ (không ghi cấu hình thật khi hover/scroll), Enter hoặc nút
  Áp dụng mới ghi, Esc/back hủy. Keyboard panel không biến mất chỉ vì
  trỏ chuột rời khỏi vùng. Hover chỉ highlight. Theme nguồn cấu hình
  và màu thực đang hiệu lực có thể khác vì favorite override Noctalia;
  lựa chọn cập nhật từ backend khi mở và mỗi 4 giây khi picker hiển thị.
  Không polling scheme khi collapsed; nếu nguồn Wallpaper đang được
  chọn thì giữ generator được Noctalia cấu hình, không tự ghi preset.
- Mốc kiểm tra pixel QML bằng màu đồng nhất ở bản picker trước: mép trái carousel hình nền
  effective alpha `.234, .331, .421, .515, .596, .661`, mép phải ngược
  chiều `.660, .591, .500, .409, .323, .234`; tâm `1.0` ở cả 6 mẫu.
  Theme các chấm ngoài cùng có ramp `.323 → .371` ở phía trên và
  `.379 → .290` phía dưới; chấm chính `1.0`. Opacity từng item là 1.0:
  gradient phủ không tương tác, không phải giảm opacity toàn item.
  Bản motion cuối kiểm lại pixel: wallpaper trái `.202→.685`, phải
  `.682→.196`, center tất cả `1.0`; theme giữ ramp đối xứng và selected
  dot `1.0`. Cả hai PASS.
- Rút gọn 92 dòng chú thích standalone (7.051 ký tự) trong 23 QML;
  diff đối chiếu toàn bộ dòng không phải chú thích ở 48 file production,
  giữ nguyên pragma, notice/attribution, mode của file và hành vi.
  Có một AGENTS.md, README ngắn, và 4 skill project-local hợp lệ về
  kiến trúc, tương tác, backend an toàn và kiểm thử/phát hành; không thay
  hướng dẫn hoặc skill toàn cục của người dùng.

Kết quả locale formatting 7/7 mỗi en_US và vi_VN, 57/57 screenshot toàn
bộ chế độ trên source trước picker là mốc xác minh lịch sử, không tính
là lượt capture đầy đủ mới. Video bản picker trước (960×540): 477 frame QML thật trong 7,288 giây,
mỗi frame mã hóa đúng timestamp gốc (sai số 0 ms), không nội suy frame.
Nhịp capture trung bình 65,31 frame/s, median 15 ms, p95 22 ms, max 37 ms.
Tốc độ các frame thay đổi pixel trong cửa sổ đo 350 ms khác với cadence
capture: theme key/wheel khoảng 26–31/s, hình nền khoảng 49–60/s;
đây không phải FPS compositor thật hay phép đo GPU.

## Locale, màu, thông báo, hiệu năng

- UI theo locale của phiên (en_US tiếng Anh, vi_VN tiếng Việt), có locale
  vùng cho định dạng ngày/số, lịch lấy ngày đầu tuần đúng; giữ đồng hồ
  24 giờ. Bài test độc lập đối chiếu nhãn, accessibility, calendar và
  hình ảnh, không chỉ kiểm tra một biến ngôn ngữ.
- Palette lấy role từ file màu Noctalia sinh ra và thay đổi khi file
  thay đổi. Test fixture role màu tổng hợp và kiểm tra atomic
  dark/light; built-in dots là dữ liệu màu thật của Noctalia v5.8.
  Wallpaper preview đọc JSON thật từ công cụ palette local; không
  dữ liệu giả trong production. Test chọn scheme dùng fixture, không
  đổi scheme máy người dùng.
- Ở revision cue-only trước preview nội dung, NotificationService dùng read-only active snapshot
  `GetNotifications` phiên bản Noctalia 5.8, kiểm tra lock/DND/filter
  policy rồi mới tạo cue chung, baseline không replay. Có thể không
  thấy toast rất ngắn hoặc replacement cùng ID. Chỉ giữ tên app chung
  nếu chính sách cho phép, không title/body/history/log content, không
  daemon mới. Chưa quan sát notification thật trên Wayland của bạn.
- Instrumentation hình ảnh: trước tối ưu có 7 nguồn ảnh vẫn nạp khi
  trang ẩn, sau tối ưu 0 khi collapsed trong fixture. Countdown 4 giây:
  callback từ 20 còn 4 (giảm 80% số callback; không phải đo CPU). Không
  yêu cầu cài font/runtime lớn trên Fedora.

## Độ mượt và hitch khi mở Launcher

Đo không capture hình, trên scene QML native cloud offscreen có đợt
59 DesktopEntry được chèn: bản ban đầu khởi tạo model lúc mở trang và
tái lọc/sắp xếp nhiều lần, callback animation đầu khoảng **320 ms**,
không có callback trong 300 ms đầu. Bản smooth prewarm index ở
Component.onCompleted, gộp sự kiện valuesChanged qua Qt.callLater và
lọc snapshot khi trang active. Kết quả lần mở bình thường: callback
đầu **18 ms**, tối đa 18 ms trong morph đầu, 18 callback/300 ms; lần
mở lại tối đa 18 ms, idle warmup tối đa 16 ms. Thử mở launcher rất
sớm ở frame khởi động thứ hai: callback đầu 17 ms, 17 callback/300 ms,
một khoảng cách 42 ms. Những morph khác trong phép đo khoảng
16–20 ms tối đa.

Đây là cadence của callback/animation clock trong fixture có kiểm soát,
**không** phải FPS do compositor thật trình chiếu, thời gian GPU, hoặc
bảo đảm 60 FPS trên máy người dùng. Video/GIF ghi bằng capture cũng có
thể tự sụt frame; không suy kết luận độ mượt máy thật chỉ từ bản ghi.
Không đổi easing, duration, reserve, bố cục, ngôn ngữ hay palette trong
patch này. SHA-256 patch launcher ban đầu `77ac06126be229db4e3263ed4240cf56b73b27db3f9ad611f6d5d041f8eab275`; bản picker chỉ rút gọn comment ở file này,
SHA-256 tại bản picker `6799ec2aa7ec746b63ec989369966b7b4ad5233ecf732f56e0af06dde08cef9f`.

## Đối chiếu thiết kế

Đối chiếu độc lập với video Dynamite v5: 4 kích thước mục tiêu được so
sánh có sai lệch trong 15%; 11/14 nhóm tính năng xuất hiện native trong
Island ở bản đánh giá trước chỉnh locale/theme/notification. Điểm nhận
xét độc lập **8,4/10** ở bản đánh giá cũ và **9/10** với thiết kế
picker/fog trước motion là nhận định định tính, không phải điểm của người dùng
hoặc tuyên bố clone hoàn chỉnh. Thêm native
notification cue và palette selector ở bản sau, nhưng các backend còn
phải nghiệm thu trên compositor thật.

Notification history thật, polkit và một số tác vụ tiếp tục do
Noctalia/KineticWE đảm nhiệm; toast Noctalia có thể hiện cùng cue Island
và chưa bị tắt.

## Giới hạn và bước tiếp theo

- Cloud không cho mở/bind AF_UNIX nên không có compositor Wayland,
  socket IPC Quickshell hoặc D-Bus session thật. Native entry
  PanelWindow không chạy trên platform offscreen; adapter dùng
  FloatingWindow để kiểm tra logic và thành phần QML.
- Ảnh preview từ QML native dùng Qt software offscreen; thay thế
  ClippingRectangle bằng clip hình chữ nhật **chỉ trong bản thử
  render**, không thay mã production. Chưa xác minh rounded shader
  clipping hay input mask native được compositor áp dụng.
- Các giá trị phần cứng/ảnh/media trong preview là fixture minh họa
  hoặc unavailable thực trên cloud. QtTest không phải điều khiển
  desktop vật lý. Xác minh byte manifest production trước/sau lượt
  capture bằng hash, không sửa source để chụp ảnh.
- Trước khi thay Tide phải chạy thử foreground trên Fedora, kiểm chứng
  click-through, workarea, ESC/focus, workspace trống và các service
  thật (bao gồm availability/safety của notification). Xem README.md.

Gói này chỉ gồm mã nguồn, tài liệu, skill project-local, fixtures màu tổng hợp và bộ kiểm
thử nhỏ, không kèm AppImage, Qt runtime, font pack, dữ liệu thông báo
riêng, hình nền của người dùng hoặc log/cache từ máy thử.

## Public source fixtures

Commit repository ban đầu giữ nguyên 50 file production từ motion preview;
fixture palette mặc định được thay bằng màu navy tổng hợp độc lập và
các assertion tương ứng, không kèm màu hay wallpaper cá nhân. Các kết
quả số đo trước đó là lịch sử source; kiểm thử với fixture công khai:
palette 4/4, scheme 15/15, broad QtTest 145/145 mỗi en_US và vi_VN,
2/2 pixel fog (selected tâm 1,0). Tất cả exit 0.

## Managed failover revision

Thêm `scripts/tide-island` (Python stdlib, Linux pidfd) và ba field health
IPC trong shell. Không đổi UI, animation hoặc lệnh thao tác thiết bị trong patch guard. Preflight: Quickshell ≥0.3.2, Noctalia-kwe ≥5.8 và major 5, validation
config, native trạng thái hiện/unlocked, một static bar/một output, không
instance trùng, KWin owner/GetAll đúng schema. Tất cả query chỉ đọc;
transfer chỉ dùng `bar-hide/show` runtime, không sửa config hoặc restart core.

Guard cuối SHA-256
`592c6f822de321a3d619edf983fcaf9115ee61354de03f2229696755d9546685`.
Bộ test của patch guard 39/39; bản trước retry được QA độc lập 39/39
+ 2/2 stress case, performance review 6/6. Một lần chạy đồng thời
trước retry gặp 38/39 do /proc identity chưa sẵn sàng; native bar
vẫn nguyên. Retry bounded 1,5s trước khi mở gate, rerun 39/39.
Fixture sử dụng entrypoint, PID/lock/signal thật; CLI Noctalia/KWin/QS giả lập.
Native QML adapter xác minh IPC protocol/geometry trên offscreen;
không kiểm chứng compositor reserve/click-through thật. Đối chiếu read-only
Fedora riêng đã thấy Noctalia-kwe 5.8, QS 0.3.2, status bool, config validate
exit0, effective bar TOML và KWin desktop tuple phù hợp; chưa chạy controller
`check/start` trên Fedora, chưa đổi bar thật. Guard kiểm tra 8s, validate
60s, sentinel chờ pipe không tick. Nếu Noctalia outage giữ Island còn sống
và retry bounded/backoff, không tự restart. Bar bị ẩn cuối cùng có thể xảy ra
nếu toàn bộ watchdog cùng chết, cả hai shell mất, session đóng hoặc server
chậm áp dụng hành động vượt quá cửa sổ IPC; dùng manual rollback khi IPC
phục hồi. Không autostart.


## Code efficiency và bản hợp nhất

Base Git SHA-256: `b5fb08ca27b92f04a1f1d5026d542db1b7c53606d5261348bc179f2523d28808`.
Bốn file tối ưu: LauncherView, CalendarView, WallpaperService và
NotificationService. Giữ prewarm, thứ tự kết quả (kể cả tên trùng),
độ phân giải thumbnail, geometry/animation, locale/palette, backend command,
poll/gate notification và hành vi Apply.

Đo A/B native QML với fixture tổng hợp, 60 cập nhật query/catalog:

| Catalog app | Trước | Sau |
|---|---:|---:|
| 113 tên riêng | 272 ms | 193 ms |
| 250 tên riêng | 454 ms | 334 ms |
| 1.000 tên riêng | 1.867 ms | 906 ms |
| 1.000 tên trùng | 2.196 ms | 2.268 ms |
| 3.000 tên trùng | 5.214 ms | 5.092 ms |

Giữ đường sort cũ khi collation trùng để không đổi thứ tự. Instrumented
1.000 tên riêng: comparator 276.351 → 9.882, token splits 52.839 → 57.
120 cập nhật phút cùng ngày: binding ô lịch 5.040 → 0, vẫn 42 tại
midnight. 11 lần scan cùng 40 path: model update 11 → 1, đổi path vẫn
cập nhật. Fixture notification: 2 cue metadata giống cũ,
recentChanged 20 → 5, metadata hết hạn khoảng 12 giây.

**Không đo được giảm RAM ổn định.** PSS Island, cùng fixture 113 app và
40 JPEG 1920×1080: khoảng 104,55–114,51 MiB trước, 107,26–117,05 MiB sau
(collapsed → wallpaper). Bộ nhớ ảnh tăng khi mở khoảng 9,96 vs 9,79 MiB,
pool ảnh giữ nguyên và giải phóng source khi đóng. Đây là số đo cloud,
không phải RAM/FPS/latency của máy Fedora thật. Đo guard ở revision
trước retry nhận diện tiến trình startup: tổng PSS supervisor + sentinel
trung vị 13,56 MiB (đỉnh 17,83); CPU guard 0,2% một core/20s, CLI fixture
tạm khoảng 1,8%; chi phí IPC native chưa đo. Retry mới bounded 1,5s chỉ
trước mở gate, không thêm polling steady-state.

### Kiểm thử lại bản hợp nhất

51 file production: 5 file base thay đổi và 1 controller mới; manifest
SHA-256 của danh sách hash
`d43a90ce7a06d1d8aed9cfeb7755cdad1e20470db6d5b774cdddcb05a403f6a1`.
Byte file đối chiếu với hai patch độc lập; không thay code sau test.

| Entry point | Kết quả bản hợp nhất |
|---|---:|
| Supervisor process/IPC fixture | 39/39 |
| Native state | 84/84 |
| Native shell adapter, health protocol, reserve 52 px | 110/110 (433 mẫu) |
| Appearance / wallpaper / xác nhận nguồn | 10/10 |
| Notification probe Python + QML packet | 9/9 + 6/6 |
| Notification metadata expiry | PASS, 2 cue / 5 thay đổi |
| Calculator | 34/34 |
| Target optimizer, en_US và vi_VN | 78/78 mỗi locale |
| Broad QtTest, en_US và vi_VN | 145/145 mỗi locale |
| Picker keyboard/wheel/commit, en_US và vi_VN | 143/143 mỗi locale |

Các suite trên chạy tuần tự và exit 0. Direct native entry smoke trên
offscreen exit 255 (No PanelWindow backend loaded), như dự kiến; adapter
vượt qua 110 assertion. Không có QML ReferenceError/TypeError, binding
loop hay assertion fail trong lượt kết hợp này.

Các test chạy Quickshell 0.3.2/offscreen; AppDir cảnh báo build Qt 6.12.0
vs runtime 6.12.1. Test simulator/fixture không xác nhận GPU, Wayland IPC,
pixel/click-through/reserve thật hoặc failover vật lý. Không có cam kết
autostart, restart core, fallback khi mất Noctalia/both watchdog hoặc
hành động backend áp dụng sau bounded drain. Dùng rollback thủ công như
README khi IPC phục hồi. Không chỉnh Fedora; cần nghiệm thu thực tế.


## Notification preview revision

Base `b956a5fcac749d70884f78115d3cfa103ff9f51ee15e8a9bfc52ee1291c`.
Không có daemon/window mới, không thay reserve 52 px, guard, picker
theme/wallpaper hay hành vi Noctalia. Native icon/summary/body: không
hiện tên app, không tự đoán người gửi hoặc loại tệp. Icon chỉ qua
DesktopEntry local/theme hoặc PNG/SVG canonical trong icon roots,
regular/bounded/không tham chiếu ngoài; bell fallback. Ảnh raw notification
không đọc hoặc mở. Title 80 codepoint, body 180 codepoint, PlainText
tối đa hai dòng body; width đo bằng TextMetrics 248–560 px theo màn hình,
height 78 px. Summary-only hợp lệ.

Read-only active snapshot [Noctalia v5.8 source](https://github.com/noctalia-dev/noctalia/blob/v5.8.0/src/dbus/notification/notification_service.cpp).
Pin owner trước/sau gate; không history/bus monitor. ID mới nhất sau
gate an toàn mới lấy summary/body, loại app/category/desktop xác thực và
ngữ cảnh code xác thực rõ ràng (không lọc số hay codebase thông thường).
Không chấp nhận payload thiếu/sai type hoặc quá 4096 codepoint nguồn;
điều này giữ cue chung thay vì đoán nội dung. Chỉ giữ một preview; fingerprint bounded
để phát hiện cùng-ID đổi nội dung, clear ở snapshot 1s kế tiếp khi đóng;
lease 3,2s fail-closed nếu worker ngừng phản hồi. UI TTL độc lập, không
gia hạn bởi heartbeat. Không title/body/ảnh trong IPC status/log/cache; bỏ ring app-name và
timer metadata cũ vì không có consumer sản xuất.
Noctalia vẫn sở hữu toast/history; việc nhận notification rất ngắn có
thể bị bỏ lỡ. Chưa thử notification thật trên Fedora.

Đối chiếu chính xác KineticWE 0.2.3 vendored Noctalia VERSION 5.8.0
([COPR build 11605715](https://copr.fedorainfracloud.org/coprs/theblackdon/kwee/build/11605715/),
Source0 SHA-256 `226bb959a76a6ec303854d811e0c2fde1652f59a16dc4b9ef9a9e0afb5a3ad26`).
Native `notification_service.cpp` ingest lọc FDO body markup trước API;
`notification_manager.cpp` tự xử lý filter, duplicate, ID update/expiry;
`notification_toast.cpp` dùng summary/body trực tiếp và phần ảnh/preview
riêng. Group-by-app thuộc history Control Center, không phân loại toast
thành tin nhắn/ảnh. API active không xuất imageData/preview, origin,
sender, iconIsAppIcon hoặc dispatch showToast. Vì vậy chỉ dùng native
summary/body đã xử lý, không HTML/entity parse lần hai; giữ literal
angle text/link dưới PlainText, chỉ normalize controls/whitespace để
vừa pill, auth-context redaction và truncate. Không tự đoán sender,
attachment, grouping, avatar hay native action. Native filter có thể
giữ active dù tắt toast nên có custom filter thì fail closed; không
sao chép hoặc vô hiệu policy của daemon. Icon app an toàn từ local desktop
entry thay cho raw icon có thể chứa nội dung/URL. Native same-ID update
không replay trên Island; xóa preview cũ khi snapshot đổi, vì không có
event/visibility contract công khai. Click history dùng
`panel-open control-center notifications` (không toggle đóng khi đã mở).

### Kết quả correctness revision cuối

Production manifest 51 file, digest của danh sách SHA-256
`9038ee8524a0ccb5f88f40447f42ff1462f5747ef15cfd460b55041bac9db696`.
Chỉ tám file production về notification thay đổi, gồm handoff history;
guard, picker, palette và backend khác byte-identical với base. Root
ngoài wiring notification byte-identical; status chỉ flags/geometry,
không title/body/app/icon. Không benchmark hiệu năng mới.

| Kiểm thử exact source cuối | Kết quả |
|---|---:|
| Python worker, active API/gate/close/reconnect/native literal/Unicode/icon/auth | 20/20 |
| Python QA độc lập bổ sung (worker hash exact) | 14/14 |
| Native QML private synthetic packets/lease/clear | 16/16 |
| Display TTL không gia hạn bởi heartbeat, lease stale clear + bỏ ring | PASS (2 arrivals, 1 lease close) |
| Native state / priority / dismissal | 84/84 |
| Noctalia/KWin backend qua fixture, cả history panel-open | 19/19 |
| Native QtTest broad en_US và vi_VN | 145/145 mỗi locale |
| Native picker en_US và vi_VN | 143/143 mỗi locale |
| Software-offscreen QML preview (7 notification cases) | 25/25 |
| Root adapter *chỉ notification*, software clip | 30/30, 82 mẫu geometry/mask, reserve 52 px |

Adapter tập trung chạy actual shell/IPC/state/bridge với test-only
FloatingWindow + rectangular clip. Kiểm tra 248→560×78, căn giữa,
status không lộ text/identity, collapse xóa dữ liệu và exact
`msg panel-open control-center notifications`. Lần đầu test ngắn dùng
title sentinel dài nên đo 312px hợp lệ; sửa fixture thành title ngắn,
không sửa production, rerun 30/30.

**Giới hạn toàn bộ shell adapter:** revision trung gian trước semantic
cleanup đạt 118/118; exact revision cuối ba lượt full native adapter
và một lượt full software-clip adapter đều exit139 ở các phase khác
nhau trước test notification, với runtime cảnh báo ABI Qt build6.12.0/
runtime6.12.1. Giữ log lỗi, chưa xác định chắc nguyên nhân; không
tuyên bố full adapter cuối đã pass. Direct offscreen PanelWindow
exit255 vì không có native compositor backend. Root-focused 30/30
không thay thế full adapter hay Wayland test. Không có thay đổi Fedora,
không cài hay chạy native Island/Noctalia mới; cần binary Qt khớp và
nghiệm thu session thật trước kích hoạt. Chỉ synthetic content/icon trong
tests và screenshot, không log nội dung riêng của người dùng.

## Adversarial correctness revision

Base `43b1d606d1a1832992b9619bc7983ca7ddc6574b4326dcdc5c75eb4ae057e485`.
Năm nhóm độc lập thử làm hỏng Island bằng dữ liệu giả lập, sau đó chạy
lại bản vá hẹp. Không benchmark hiệu năng mới, không sửa Fedora hoặc
core Noctalia/KWin, không thêm PanelWindow/daemon.

- **Guard:** hủy start bằng Ctrl+C/SIGTERM phải hủy đúng supervisor đang
  khởi động; kiểm tra lại session, native unlocked/bar và dependency
  owner sau hide trước khi báo active. Journal/marker FIFO, symlink,
  corrupt không được treo rollback; marker đúng generation cho phép
  fallback hợp tác nếu pidfd signal bị từ chối. Native show phải được
  xác nhận trước khi dừng Island; giữ giới hạn hồi phục trên IPC.
- **Notification:** re-sample active ID cùng owner sau fresh gate,
  không hiển thị text cũ nếu đã đóng/cập nhật trong lúc kiểm tra;
  ghép ngữ cảnh xác thực title/body để redact explicit credential
  context, Unicode chuẩn hóa chỉ cho kiểm tra (không sửa text hiển thị).
  Generation + sequence + fresh baseline chặn packet của worker đã
  dừng, replay/out-of-order, và duplicate ID kể cả sau local lease.
  Giữ display TTL/lease độc lập một preview; không lịch sử, log hay IPC
  nội dung. Không thể quan sát chuyển lock/DND/filter xảy ra hoàn toàn
  giữa các lần lấy mẫu. Noctalia giữ nguyên native toast/history.
- **Backend:** wallpaper dùng resolved dark/light và precedence đúng
  monitor-mode > monitor-base > global-mode > global-base; refresh khi
  picker visible, revalidate source/output/path trước Apply, `ok` +
  readback, không áp dụng path cũ hoặc tên nhiều space bị IPC normalize.
  Native theme preview lấy artwork khớp nguồn, retry lỗi khi reopen,
  readback configured mode sau setter kể cả lúc reader đang chạy.
  Empty EOF/exit 0 không phải xác nhận `ok`; phần cứng thiếu vẫn cho
  mở settings khả dụng, nhưng toggle bị khóa.
- **Input:** workspace focus UUID, launcher focus DesktopEntry ID.
  Reorder không đổi mục chọn; target mất thì Enter không thực thi mục
  khác, chọn lại rõ ràng. Workspace keyboard activity gia hạn entry grace
  khi ngoài pill, idle vẫn collapse. Escape trong khoảng reveal/morph
  hủy ngay, tránh callback focus khi page đã ẩn.

| Kiểm thử độc lập, bản vá tương ứng | Kết quả |
|---|---:|
| Guard: suite cũ + chaos process/controller | 39/39 + 26/26 |
| Worker Python/GIO mới | 23/23 |
| Notification QA độc lập (14 policy/routing/grapheme ngoài suite) | 37/37 |
| Actual Quickshell fake worker SIGTERM ghi stale stdout, generation/duplicate/lease | 8/8 |
| Wallpaper mode/precedence/external update/stale commit/readback | 15/15 |
| Workspace malformed/duplicate/removed topology | 6/6 |
| Actual backend UI keyboard + device settings, en_US/vi_VN, scale 1.25 | 13/13 mỗi locale |
| Palette preview retry + native scheme fixtures | 8/8 + 15/15 |
| Combined wallpaper/palette, empty model, notification interleaving, calculator | 20/20 |
| Launcher catalog stable ID (synthetic activation handlers) | 8/8 |
| Actual QtTest 9 tình huống mô phỏng người dùng | 163/163 |

QtTest gồm workspace active 9, idle 4, UUID topology 10, click→Esc
19, hover/pin 21, keyboard 27×2, notification 23×2 (Việt 420×690).
Trước bản vá có tái hiện thực tế ở fixture: workspace tự đóng khi vẫn
ấn phím, Enter chọn nhầm desktop/app khi model đổi, Escape mất trong
reveal, wallpaper cũ còn Apply được, preview lỗi không retry, native
IPC empty-ack báo mở thành công, theme configured readback cũ. Guard
start bị hủy vẫn hide hoặc báo active khi core đổi, journal FIFO treo.
Các lỗi này được sửa và giữ bản kiểm thử hồi quy.

Mọi kết quả trên là Quickshell offscreen, QtTest và fake CLI/DBus
cô lập. Không truy cập notification thật, không chạy app/action thật,
không khẳng định native Wayland/GPU/multi-output. Test socket replacement
guard mô phỏng socket-kind bằng test-local predicate (inode thực đổi);
pidfd denial cũng chỉ test shim. Không có thay đổi giao diện notification
card hay reserve so với revision trước.

### Kiểm thử tích hợp cuối (exact merged production)

Manifest 51 file production, 16 thay đổi so với base trên. SHA-256 của
danh sách manifest: `dbbf6fa381852f6177bb3bb4ee8a0b6cf95467b0641ebdc305dcab2e98073bcc`.
Guard: `f7de45a4c5ab71863ae74aa32d039d0651f8fe11eeb6fe6676af80101f6cb027`.

| Test | Kết quả |
|---|---:|
| Guard 39 cũ + 26 chaos, tích hợp lại | 65/65 |
| Python worker GIO + private QML fixture | 23/23 + 16/16 |
| TTL/lease độc lập, không replay | PASS |
| State | 87/87 |
| Backend thường + appearance | 19/19 + 10/10 |
| Launcher catalog | 8/8 |
| Backend adversary: wallpaper, workspace, handoff, theme race | 15/15 + 6/6 + 7/7 + 5/5 |
| Backend UI adversary en_US/vi_VN | 13/13 mỗi locale |
| Broad QtTest en_US/vi_VN | 145/145 mỗi locale |
| Picker QtTest en_US/vi_VN | 143/143 mỗi locale |
| Actual root, software clip, chỉ notification | 30/30, 83 mẫu |
| Actual root, full software-clip adapter | 120/120, 453 mẫu |

Theme race lần đầu: fixture tiêm **hai** read chậm 1,2s nhưng kiểm tra
ở 1,7s; log argv xác nhận fresh read đã thực thi. Sửa production bỏ
pre-commit result khi đang chờ repeat read, sửa fixture đợi readback
resolved/configured thực với deadline, kiểm tra không xuất lại dark cũ.
Rerun 5/5, `configured=light, actual=light, stale=false`.
Root-focused lần đầu dừng ở assertion adapter (fixture thiếu dòng
binding `wallpaperVisible` mới); cập nhật khớp source rồi pass.
Giữ log hai lần lỗi ban đầu.

Root software adapter cuối pass toàn bộ 120/120, compact reserve 52,
surface 1280×673 cố định, input mask/center binding ổn trong 453 mẫu,
xác nhận history `panel-open`, không action ngoài ý muốn. Focused
30/30 cũng pass. Không suy rộng thành native compositor: direct
PanelWindow exit255 vì thiếu backend; runtime vẫn cảnh báo Qt ABI
build6.12.0 / runtime6.12.1 và revision trước từng segfault full native.
Cần nghiệm thu thật bằng Quickshell/Qt khớp phiên bản, vẫn giữ native
bar rollback và không kích hoạt từ cloud. Không benchmark hiệu năng mới.

## Control Center: Island-only notification preview switch

Base `59af091b43d492f2c68b02d6c68264066f7b3df7d556f059e320fe9b7c662b5f`.
Công tắc dưới grid 2×2, riêng khỏi Noctalia DND; icon bell/bell-off,
label EN/VI và Switch focus/Tab/Space/Return. Rút card history trống
để không đổi panel envelope/reserve; history luôn mở Noctalia kể cả
preview off. Không thay đổi native toast/DND/filter, không surface mới.

Một effective bool `NotificationPreference.enabled` dùng chung bởi
UI, state, worker và status. Config false hard-off luôn ưu tiên; khi
state chưa đọc, malformed/unreadable thì off; file thiếu dùng Config
default. Tắt xóa app/title/body/icon/lease ngay và dừng worker/retry.
Bật lại generation/baseline mới, không replay cả khi worker cũ đang
dừng hoặc trả packet muộn. Trạng thái chỉ chứa flags, không nội dung.

State chỉ chứa `true\n` hoặc `false\n` tại
`Quickshell.statePath("notification-preview")`, bền qua restart cùng
shell/config path. Python đã có sẵn, đọc một lần lúc load và ghi khi
explicit toggle; không process lưu trữ chạy nền. Dirfd nofollow,
regular owner/single-link, chặn group/world writable, đọc tối đa 7 byte,
exclusive temp 0600 + fsync/atomic replace/readback. Ghi lỗi vẫn giữ
trạng thái runtime và báo chưa lưu, không sửa file khác. Rapid writes
serialized, giá trị cuối ưu tiên. Bản thử FileView atomic write từng
theo symlink trong fixture; bỏ API ghi này, helper cuối không theo
symlink/parent symlink, từ chối FIFO/hardlink/directory, target nguyên
vẹn. Không triển khai bản lỗi.

| Kiểm thử độc lập bản cuối | Kết quả |
|---|---:|
| Python helper strict bool, malformed/oversize, link/FIFO/directory/permission | 6/6 |
| Actual Quickshell fresh-process durability/security | 23/23 |
| Gated startup saved-off, malformed, hard Config-off | 3/3, synthetic worker log 0 byte |
| Actual QML service generation/late SIGTERM/re-enable | 16/16, 3 worker generation đều thoát |
| Actual QtTest EN 1280×720 | 132/132 |
| Actual QtTest VI 420×690 | 132/132 |
| Repeated Space/Return keyboard activity + idle | 20/20 |
| Guard health độc lập với preview bool | PASS |

UI thử đầu 132/132 mỗi locale nhưng case giữ pointer ngoài CC và bấm
Space/Return mỗi 650ms lộ auto-collapse giữa thao tác (13/20).
Dùng entry-grace đã có cho successful toggle keyboard activity,
không pin panel và không gia hạn notification TTL/lease. Rerun exact
20/20: tám lần bấm đúng một toggle, CC còn mở quá 5,2s đang dùng rồi
tự đóng khi idle 4,8s; hai locale rerun 132/132 mỗi locale.
Ảnh offscreen thật ON/OFF, focus và hard-disabled ở hai locale; nhãn
đọc rõ, không overlap ở VI compact. Không phải capture Fedora.

Manifest production 53 file, 9 file mới/thay đổi; SHA-256 danh sách
`e04a09d6d367ac46e140696fef7356061591305a5f4121f196e03404798631a9`.

| Integrated exact test | Kết quả |
|---|---:|
| Notification worker Python/GIO + QML synthetic | 23/23 + 16/16 |
| TTL/lease độc lập | PASS |
| State | 87/87 |
| Focused actual root adapter software clip (toggle/privacy/geometry) | 46/46, 113 mẫu, reserve 52 |
| Broad QtTest en_US và vi_VN | 145/145 mỗi locale |

Focused root test trực tiếp kiểm tra disable đang có preview, toàn bộ
ephemeral fields xóa, status notificationsEnabled false + không private
text, rapid enable không dựng lại banner cũ, bool cuối ghi thành công,
history native idempotent và reserve/mask không đổi. Không benchmark
hiệu năng mới, không Fedora chỉnh sửa, không kích hoạt/push.

Workspace active/idle regression rerun 9/9 + 4/4. Full root software
adapter lần đầu exit139 khi expanded→page (không QML error; runtime
cảnh báo Qt build6.12.0 / run6.12.1 như trước). Giữ log; exact source
retry **120/120**, reserve 52, surface 1280×673 cố định, 489 mẫu
geometry/mask, không fail. Direct PanelWindow vẫn exit255 vì cloud
thiếu native compositor backend. Không suy rộng thành thử nghiệm
Wayland/GPU thật; nghiệm thu Fedora với Quickshell/Qt tương thích
trước kích hoạt.

## Guarded Git update

`python3 tests/test_update.py` exercises the real controller CLI and real
local Git repositories with an isolated fetch transport and synthetic
desktop. The cases are active/no-op, active fast-forward with native
restoration, dirty/divergent refusal, failed new preflight retaining
Noctalia, manual-instance refusal, incomplete rollback refusal, hidden
index flag refusal, and fresh controller preflight. These are not a live
Fedora session or a network update trial. Normal updates leave Noctalia
visible; starting the updated Island is an explicit separate operation.

External launcher: `python3 tests/test_launch.py` covers ten synthetic
controller cases (same/new startup file, failed update, missing replacement,
symlink refusal, legacy marker before/after update, relative path, wrapper inside checkout,
default path). The update suite also covers external launcher start/no-op
and update/restart using real local Git and a synthetic desktop.

### Independent notification receiver candidate

Core policy tests 10/10 and GLib Variant/private-protocol tests 10/10:
sender-isolated replacement and close, explicit action revision fence,
resident/expiry/duplicate handling, bounded history, one-pass native-style
markup, auth redaction, DND/lock and stale generation/epoch rejection,
native policy fail-closed, preview off/no replay, mutation pulse batching
and exact DND epoch acknowledgment. No real user content.
Cloud blocks AF_UNIX bind. On Fedora 45 the isolated private D-Bus integration
suite ran **4/4** successfully on the final receiver (1.375s), including
DND enable/disable epoch acknowledgment and stale command refusal:
native-enabled refusal, exact child PID,
sender ownership and targeted action/close, lock/history/EOF release, and race
where a competitor acquires after the preflight check but before atomic
RequestName. After the competitor releases, the test verifies the name remains
unowned (no late claim). Official Fedora-signed dbus-daemon RPM was verified,
only two executables extracted into a temporary directory, not installed;
no desktop D-Bus connection, native config change, or real content. Actual
Wayland activation and handback remain unverified.

- Independent guard CLI fixture: 8/8 passed (native config true, existing/malformed owner, environment spoof, valid manual transfer/rollback, owner race after hide, hard-kill receiver parent and supervisor, default native-disabled refusal, updater mode transition refusal). Synthetic D-Bus/Wayland; native mode not activated. No durable Noctalia daemon configuration writes.

- Independent QML client 32/32 with exactly two actual history requests
  for initial open + burst (close cancels another), root offscreen 16/16 (including system font
  selection, responsive preview, DND, in-Island history/actions, stale epochs
  and no native history action). Default focused root 46/46, full integrated
  root pre-font change 120/120 on retry. Final independent A/B tester ran
  baseline 120/120 twice and current 120/120 twice with the same cloud runtime.
  After the DND/history fix, independent tester reran client 32/32 plus an
  additional adversarial stale-history case 33/33, root 16/16, focused 46/46,
  and final full root 120/120 on retry (471 stable sampled frames, reserve 52).
  Broad EN/VI input each 145/145 before the DND-only fix. Earlier root attempts
  exited139 at varying positions amid
  Qt 6.12.0 build vs 6.12.1 runtime warning. Logs retained; no claim of native
  compositor proof, direct PanelWindow exit255 without compositor.
- Integrated legacy guard 39/39 plus chaos 26/26; isolated launcher 10/10 and updater 9/9.

## Internal navigation, legible typography and guarded shortcuts

Base published `5f61a90204aefd298f1048d45a3cb013c303cd55c4af30c5338daa1c082e2344`.
Overview vẫn 612×134 logical px; clock/date, workspace, media và một
hàng nút **Search / Wallpaper / Theme / Timer / Controls** nội bộ.
Ở compact, nhãn xếp dưới icon, workspace có mini target. Không tăng
compact reserve (52), không thêm window, giữ fog/morph/picker authority.
Text nhỏ có ý nghĩa dùng 12px, label13, body14; artist/description,
battery, slider, CC history header và picker hints đọc rõ hơn. Font
vẫn lấy platform font Qt (không bundle SF Pro hoặc hardcode máy user).
Theme/Wallpaper Back/Esc trở đúng về launcher/overview; mở shortcut
từ desktop thì Esc thu nhỏ, overview-return ngoài pointer dùng bounded
entry grace; Esc trong morph vẫn hủy. Launcher Tab/Space/Enter mở
công cụ, không lấy focus từ hover-only overview. Native links đánh dấu
↗: Wallhaven, clipboard, native launcher, settings/power fallback,
device secondary links và native history. Internal route không phát
native handoff; device icon toggle vẫn khác secondary settings.
Independent notification mode history/DND vẫn nội bộ kể cả đang load.

Controller `open-page search|wallpaper|theme|control|overview` gọi đúng
owned PID, typed showMode, idempotent, control lock + identity/session/
unlocked/ready checks; không start, restart, update hay native fallback.
Optional render-only hidden KDE desktop entry `scripts/tide-shortcuts`,
3/3 test. Super+Alt+Space/W/T/C đã kiểm tra live availability read-only
trong giai đoạn QA ban đầu. Test KGlobalAccelD 6.8.4/Qt6.12.1 thực trong private
Fedora bwrap: visible entry 11/11 + NoDisplay=true 8/8 registration,
four exact synthetic Exec dispatches, cache rebuild idempotent,
unchanged daemon owner, removal. Standalone harness initial auto-quit
exit0 corrected, no host registration/global physical keypress.
Xem scripts/SHORTCUTS.md cho preflight, readback và rollback.

| Functional correctness | Kết quả |
|---|---:|
| Merged guarded open-page CLI | 6/6 |
| Controller existing regression selection (independent agent) | 6/6 |
| Render-only shortcut desktop generator | 3/3 |
| Independent notification handoff + core/protocol | 8/8 + 10/10 + 10/10 |
| Independent owned receiver open-page | 6 dispatches, same receiver |
| State sau sửa fixture origin | 91/91 |
| Final EN native QtTest direct navigation/markers/keyboard/layout | 73/73 |
| Final VI compact 420px, Qt scale1.5, battery100, labels unclipped | 73/73 |
| Ordinary broad EN/VI, direct Wallpaper + native Wallhaven separated | 147/147 mỗi locale |
| Picker keyboard/scroll/readback EN/VI | 143/143 mỗi locale |
| Backend UI device toggle vs secondary native settings EN/VI | 13/13 mỗi locale |
| Launcher stable catalog | PASS |
| Synthetic visual preview EN + VI compact | 25/25 mỗi locale |
| Exact final root notification/privacy/geometry | 46/46, 111 mẫu, reserve52 |
| Exact final independent root | 16/16 |

State fixture cũ từng mở Theme từ power rồi kỳ vọng Back về overview;
fixture cập nhật để thực sự vào từ overview, thêm direct desktop
Theme/Wallpaper Escape và bounded overview-return; rerun 91/91.
Không thay sản phẩm để bỏ qua assertion. UI focused ban đầu 62/63 do
battery 11px; tăng 12px + gauge rộng hơn, retest no elision cả 100%.
Native device link ↗ được click thật QtTest, đúng native intent và không
toggle Wi-Fi. Tất cả data media/notification/device trong UI fixture
là synthetic, không capture nội dung riêng user.

### Full root adapter differential

Cloud Qt build6.12.0 / runtime6.12.1 cảnh báo ABI mismatch vẫn tồn tại.
Unchanged base cùng runtime pass 120/120 ba lượt; candidate full software
adapter exit139 nhiều lượt (sau power hoặc theme đã render), không QML
assertion/error mới. Giữ toàn bộ log. Không gán nguyên nhân chắc chắn cho
ABI chỉ từ cảnh báo. Ablation chỉ trong bản copy thử: revert theme/wallpaper
visual group vẫn crash; revert button/launcher/power group một lượt pass.
Revert riêng launcher, power, disable new focus, hoặc giản hóa ActionButton
layout đều 1 pass + 1 crash ở các phase khác nhau. Không tìm được một
source defect/fix reproducible từ các phép thử này; không bỏ accessibility
hoặc skip tests để che crash.

Exact frozen production được chuyển qua archive SHA256
`25d976a4567f4c5829acff84db67435aa00dc018227392b563ec85b104bfccc4`,
staged tree `497d5377bd657112420e635d9e8bfff95c2decf3dbd9cfde0609c825e84ed80f`.
Trên Fedora matching installed Quickshell/Qt, independent private bwrap
offscreen (isolated HOME/XDG, no host session bus/display, synthetic
fixtures) baseline và candidate **120/120** full root, candidate pass
ba lượt liên tiếp; reserve 52 và surface ổn định. Không cảnh báo ABI.
Đây là matching-runtime offscreen proof, không nghiệm thu input/output
Wayland compositor thật. Không thay đổi live desktop, config Noctalia,
global bindings hoặc activate candidate. Không performance benchmark.

Production manifest 60 file (29 mới/thay đổi), SHA256 danh sách
`8f041dac26d0af892b3a4bf9e335bf517469a907d030200504b8cc50a915bea4`.

Additional matching Fedora SF Pro Display test (installed font, synthetic
long Vietnamese song title/artist): **77/77** wide1280 + **77/77**
compact420 at 1.5× scale. Overview captions all untruncated, long media
title/artist elide inside bounds. Private test directories cleaned.

## Compact workarea clearance

Base published `766951b1c3f6a69bdbca154224ff84ffe47c9d8863c9a535f58469fa93b66d22`.
Read-only live Fedora 45/KineticWE 0.2.3, eDP-1 1920×1080 scale1:
Tide reservedTop=52, collapsed pill y=7, height=33, bottom=40.
XWayland _NET_WORKAREA=(0,52,1920,1028), active tiled frame top=62
(after subtracting 32px decoration from the client at y=94).
Gap thực đo từ pill thu gọn đến frame là 22px. KineticWE giữ outer
margin 10px; không sửa GapTop/GapBetween, tile padding, pill, surface,
mask hoặc motion. Chỉ đổi default Config.windowGap từ 12 xuống 2,
reserve cố định 42, dự kiến frame top=52 và clearance nhìn thấy 12px;
đây là dự kiến, chưa đọc live workarea sau activate. Guard protocol/range
validation giữ nguyên, không hardcode reserve theo release.

- Cloud focused root test 51/51, 112 mẫu geometry, reserve42/surface
  1280×673 ổn định qua morph. Thêm assertion default clearance2,
  legacy zoneFor cùng giá trị, gap âm clamp về 0, reserve opt-out và
  restore. Full root cloud exit139 sau power, đã có cùng hiện tượng
  ở base 766951b dưới Qt build6.12.0/runtime6.12.1; lưu log, không
  khẳng định nguyên nhân chắc chắn từ cảnh báo.
- Controller fixture reserve42/real collapsed geometry: targeted 9/9
  start/stop/rollback, child/guard crash fallback, bar-show retry,
  native outage/restart, dependency update, missing IPC/multiple outputs.
  Chaos 4/4 (lock lúc hide, hotplug, reserve âm và reserve vượt surface
  bị từ chối trước native hide). Không đổi controller production.
- Independent matching installed Fedora Quickshell/Qt via private bwrap
  offscreen, synthetic services/data and isolated HOME/XDG: exact archive
  SHA256 `c374da94736db881c575f1e5be7ded468c51e9a510ee3b68be90dee00161c8ee`,
  staged tree `1ba02ad5d1a680eca4e6e6a3e225f2aa40ef9c125f8eef5910081078557c7ac0`.
  Full root **125/125** (496 mẫu), focused **51/51** (113 mẫu), reserve42
  fixed, no ABI warning or crash. Independent guard regression 3/3 and
  chaos 4/4. Temporary isolated test directories cleaned. No Wayland
  deployment, native bar/config or user data changes from these tests.

### Short-lived sender preview retention

- Native Fedora observation on prior release: held synthetic D-Bus sender produced notification mode at 0.05s; disconnect at 3.01s caused immediate collapse despite enabled/safe true. Original notify-send exits immediately, explaining missed preview. No real notification payload read.
- Core 12/12 and protocol 10/10 pass. New private-bus regression verifies accepted preview survives sender disconnect, action/close/replacement fences, history active until expiry. Production candidate not yet deployed.

### Aggregate notification diagnostics (privacy-preserving)
- Separate counters for accepted/rejected FDO Notify, backend eligible/enqueued preview, QML received/shown. Status-only metadata, no content/IDs/app attribution/timestamps/persistence. Backend suppression = accepted minus eligible, parser/gate drop = enqueued minus QML received after status catches up, modal suppression = QML received minus shown. Counts reset per receiver instance; status snapshots may be ahead/behind a just-arrived packet for at most the regular tick.
- Protocol 11/11 and cloud synthetic QML client 35/35 passed; existing exactly two history requests unchanged. Cloud AppDir Qt mismatch warning and sandbox IPC limitation as previously recorded; exact Fedora QA still required.

- Follow-up fixed rejection counters (size/unavailable/invalid/internal) preserve input policy and never expose exception strings, sender or payload. Native prior monitor observed three rejected Notify calls, zero accepted and safe display gate. Protocol12/12 and cloud QML35/35 pass, no production changes in this candidate.

### Explicit independent update-and-launch

- Launcher fixture 12/12; actual local Git / synthetic desktop updater 15/15 pass (including default no-op/update, independent no-op preserves receiver PID, changed version stops verified receiver and restarts only with flag, dirty/diverged/default refusal, competing owner, native bar restoration failure, failed fresh independent check and failed startup fallback). No production desktop or GitHub changes during testing.

- Follow-up exact-active predicate shares open-page checks: sentinel/guard/child, session stamp, no pending launch/transfer/rollback, exact config/controller/QS executable, independent owner proof and journal re-read after health. Independent no-op update and start refuse a pending legitimate rollback marker; targeted marker/no-op/fast-forward fixture 2/2 passed.

## Live KDE shortcut registration and cache identity

Separate approved native registration on published Tide `766951b`,
Fedora 45 / KineticWE 0.2.3, Noctalia-kwe 5.8.0, KGlobalAccelD 6.8.4.
Read-only running KGlobalAccel preflight: all four proposed chords
(Super+Alt+Space/W/T/C) available, no existing active assignments.
The first atomic hidden service entry with the terminal's ordinary
KDE cache rebuild did **not** register all four in the live daemon;
rollback deleted only the unchanged entry and readback confirmed no
remaining action owned by it. No stock shortcut or core daemon changed.

Owner-specific, read-only environment query identified separate
KineticWE XDG config/cache directories and en_US locale while the
terminal's ordinary cache/locale differed. The original KWE cache
timestamp stayed unchanged across the ordinary rebuild. Retried with
the verified owner-matched cache/locale and the same user-authorized
entry; all four chords were rechecked free first.

| Live exact registration | Qt code | Action |
|---|---:|---|
| Super+Alt+Space | 402653216 | _launch |
| Super+Alt+W | 402653271 | Wallpaper |
| Super+Alt+T | 402653268 | Theme |
| Super+Alt+C | 402653251 | Control |

**4/4** exact rows, each under one generated NoDisplay component
`local.tide.IslandShortcuts.desktop`, unchanged unique owner/PID/process
identity. One user-level desktop entry only, no overwrite, no compositor/
Noctalia restart, no gap/notification setting mutation and no auto-start.
No actual host keypress was simulated or verified; physical keypress and
Tide page/keyboard UX remain native acceptance. The earlier isolated
actual-library synthetic tests (11/11 visible, 8/8 hidden) are separate
evidence, not physical keypress verification. See
[safe install/readback/rollback](scripts/SHORTCUTS.md); both install and
rollback must regenerate the matching running KineticWE service's KDE
cache and verify the exact owner/readback. Documentation-only update;
no new desktop changes made by this commit.

## Native wallpaper directory fallback

Base published `e6c43ebff530f15d22b2f7c64b8b152681d6e4bc2a8f1b6fc2a1c051ab9fcc52`.
Live read-only audit: Noctalia 5.8 native base/dark/light directory
settings empty, per-monitor false, current wallpaper in `$HOME/Pictures`.
Native session has no environment directory override; XDG user dirs
select `$HOME/Pictures`. This folder has five readable regular supported
images (3 JPG, 2 PNG), no image symlinks. No image names or contents
recorded, no dedicated Wallpaper(s) folder found at the checked standard
locations. The old service treated empty config as current-only.

Exact installed-source reference: `src/shell/wallpaper/wallpaper_paths.cpp`
`resolveGlobalWallpaperDirectory` falls back to
`lib/util/file_utils.h::defaultPicturesDirectory`; keep resolved-mode
and monitor-specific directory precedence. New async local scanner uses
XDG Pictures environment/user-dirs/HOME Pictures precedence, only when
native effective keys are empty. No shell eval, parent-of-current guess,
recursive walk, symlink preview/scan or broad implicit directory.
Conservative restrictions: explicit invalid directory stays current-only;
unsafe XDG config/disabled-home/broad or missing directory stays
current-only; at most 40 preview paths from first 4096 entries, 4-second
helper deadline. Current wallpaper is separate if outside the directory;
do not scan its parent. Existing explicit apply re-reads effective native
source and selected path, validates exact file/ack/readback; preserve
last-action semantics and existing fog/picker UI.

- Python synthetic scanner tests **12/12**.
- Actual cloud QML native empty-directory phase **8/8**, previous explicit
  directory/precedence/revalidation phase **15/15**; only one expected
  default-folder fixture setter, stale candidate never written.
  Exact frozen rerun full existing wallpaper phase passed; focused default
  phase passed on retry after intermittent cloud exit139 amid known Qt
  build6.12.0/runtime6.12.1 warning. Preserve failure log without inferring
  the ABI warning as certain cause.
- Existing appearance fixture **10/10**: configured directory, escaped URL,
  selected file and readback, 40-path cap, symlink rejection. Synthetic
  image paths and fake native setter, no real image contents/Noctalia writes.
- Independent matching installed Fedora Quickshell/Qt in isolated private
  bwrap, synthetic fixture archive SHA256
  `dcd4783a8a614388c20e6f2c3cde6ae90d52cae01e5f589700792f1b32900229`,
  staged tree `23dcc5a84b80c188b58dc3248822f37091e3441ca0ac57cc6ad61f0409cc78d7`:
  unit **12/12**, empty default **8/8**, prior wallpaper **15/15**,
  full root **125/125**, independent root **16/16**, keyboard EN/VI
  **27/27** each, notification EN/VI **23/23** each, all exit0.
  Temporary directories cleaned. No live wallpaper/theme write or
  real image reads; actual application after deployment remains a
  user-session test.
- Separate proposed portal icon compatibility: one canonical typed raw image-data array may be excluded from the 1 MiB non-image input bound only under hard 8 MiB total bound. No image unpack/decode, no file access or notification policy weakening. Synthetic actual GLib variant test covers ordinary 512x512 RGBA image, unknown/malformed/duplicate hints, oversized non-image/total and excessive hint cardinality. Protocol13/13 pass. Native aggregate on fd9c102 confirmed rejectedSize increment 1→2 during the actual Dot test (other counters zero) and later 2→3; exact oversized hint shape on real messages remains uninspected. Added positive coherent scalar image dimensions/stride/8-bit alpha channel/raw size validation without raw unpack. 512×512 and 1024×1024 valid synthetic cases pass; malformed header, length mismatch and repeated invalid requests reject without Store mutation.

## Wallpaper in-place selection after readback

Base published `fd9c102940d34fcb833a20a315648be556b956bb715204cb63d244efe150bea0`.
Native readback prepends applied current path to the ordered model; the
old onEntriesChanged handler called travel.sync(selection) before QML
derived selection binding caught up. Synthetic actual QtTest reproduced
focus C/current C/selection 0 while visual destination 2 rendered B in
the center. Pending E followed by a deliberate browse to C rendered E
instead; shrinking to three entries could leave the visual cursor outside
the finite pool. Reopening reset the stale virtual coordinate.

WallpaperView now reads fresh ordered paths, preserves focused path when
present, and rebases the cursor when order/count changes. If the current
focus disappears, existing authoritative-current/first-entry selection
rules still apply. Identical-order metadata refresh leaves glide active;
wheel/arrow reversal motion and crop/fog unchanged. Apply targets the
verified focused path, not a visual or derived index; existing native
transaction, busy gate, mode/theme and readback remain authoritative.
No backend, native wallpaper configuration or reserve change.

- Exact same actual cloud QtTest fixture: baseline **31/37** (six
  immediate/settled rebase failures), candidate **37/37**. Apply C
  centers C immediately; later focus C remains after pending E readback;
  removed path/source shrink reconciles; duplicate Enter ignored, only
  intended two accepted fixture writes, stale third request rejected,
  normal reversal and identical-order glide preserved; theme unchanged.
- Existing picker/theme/wallpaper keyboard/wheel/gradient/readback fixture
  **143/143** cloud EN.
- Independent matching installed Fedora Quickshell/Qt in private bwrap,
  exact archive SHA256
  `5ce034cc495fb1ddfaf1902c9230146dfe66b8ee1f860ae2ea1230f1681acc17`,
  staged tree `196838635280c5288fda405870cc18407a793ecf5ddcaff25aec05a3b7ddfec5`:
  same regression A/B **31/37 → 37/37**, exact before/after visual
  center identity and animation assertions. Synthetic paths, no real
  desktop wallpaper writes or reads. Live resolved selected directory
  audit confirms five supported direct regular readable images, current
  inside; no actual image names or content inspected.


## Notification preview typography

Base `39269b08daa3037659f0b1402725a072af3d1d1762a36f2d4ae9b118806f5aa6`.
The previous summary/title measured 14px and body 12px vs actual idle clock
15px. Share Theme.idleClockSize (15 logical px) between the idle clock,
both rendered preview labels, and their independent TextMetrics; keep the
platform system font, title weight, PlainText, single title and two-line
body elision, content-driven width 248–560/screen clamp, height 78 and
reserve42. No history/backend/notification privacy or motion changes.

- Same actual root focused synthetic fixture EN baseline **103/108**:
  exactly five font mismatch assertions (short, medium, long, body-only,
  generic), measured 15/14/12. Candidate **108/108**, all 15/15/15.
  Width examples 248/325/560 px with 78px height.
- Compact Vietnamese locale, logical width420, Qt scale1.5 candidate
  **108/108** on retry; measured same shared 15px, short/medium/long
  widths248/323/404. First run verified the five font/geometry cases
  without assertion failure then exited139 in the existing cloud
  Qt6.12.0-build/6.12.1-runtime mismatch environment. Preserved failure
  log, no certain cause inferred from warning alone. Wide and compact
  confirmed actual text bounds, no overlap, title/body ellipsis, locale,
  fixed reserve/mask geometry bindings and unchanged privacy.
- Cloud Quickshell software offscreen uses system fallback Sans Serif and
  test-only clip substitute; matching installed Fedora runtime/system
  font and real compositor input remain separate QA.

## Stable wallpaper catalog order

Base published `39269b08daa3037659f0b1402725a072af3d1d1762a36f2d4ae9b118806f5aa6`.
The earlier visual rebase fixed centered identity, but the scanner still
prepended the active wallpaper before sorting others. Each successful
native readback moved a different path to index 0 and displaced neighbors.
The selected image's real center could be correct while the rest jumped.
Independent baseline reproduction confirmed both order and capped membership
mutation.

The scanner now sorts by path, independent of the current wallpaper.
It preserves the bounded set of revalidated direct same-directory paths
from the last confirmed catalog and fills available positions deterministically;
an externally selected same-directory current beyond the cap is admitted
once and retained after later Apply. A genuinely outside current appears
as a separate tail without parent scan. Actual addition/removal, changed
directory/output and unavailable/unsafe paths may reconcile the catalog;
the initial set after process restart is rebuilt from the bounded scan.
Same-directory normal Apply leaves complete path order and membership
unchanged (no model rebuild or visual rebase); current highlight and
ordinary carousel motion stay independent. Existing source precedence,
symlink checks, scan cap/deadline, selected path revalidation, ack/readback,
theme last-action policy, fog and single-window reserve unchanged.

- Python synthetic **17/17**: far-apart qmr7or current switches, cap40
  exceptional/retained current, separate external tail, legitimate file
  add/remove, invalid/symlink/prior cross-directory and XDG fallback.
- Matching installed Fedora Quickshell/Qt actual WallpaperView +
  WallpaperService native QtTest in isolated private bubblewrap,
  synthetic valid PNGs + strict fake Noctalia: **43/43**, exact five
  intended mock wallpaper-set commands, no theme setter. Repeated Enter,
  rapid reversal, alternating far targets, stable qmr7or position, fixed
  and wallpaper-derived modes, new/remove and retained cap40 verified.
  Two initial runner attempts completed without debug assertion logs;
  unchanged earlier fixture behaved the same. Explicit native
  `--log-rules qml.debug=true` produced the full verified result.
- Cloud attachment stalled; this exact isolated source checkout and
  tests ran on Fedora with read-only runtime bindings, private HOME,
  mount/PID/network namespace, no host display/session D-Bus. No live
  checkout, native settings, or user images changed/read during the tests.


## Notification idle-clock weight and spacing

Base `03dc9ed5004f6debb773615d35de0c21962f89b430c206bd1c892fd00d3448da`.
Match the idle clock for all preview title/body typography: system display
font, 15 logical px, DemiBold weight, and 0.35 logical px letter spacing.
TextMetrics now bind directly to the rendered labels' fonts so measurements
cannot diverge after a typography change. Keep title/body colors and
elision, width min248/max560/screen clamp, height78, fixed reserve42,
existing motion, icon-only app representation, locale and privacy gates.

- Same actual-root synthetic fixture EN baseline **108/118**: exactly
  ten mismatch failures, previous requested weights idle/title/body
  600/600/400 and spacing 0.34375/0/0 (Qt's realized quantization).
  Candidate EN **118/118**, measured sizes15/15/15, weights600/600/600,
  spacing0.34375/0.34375/0.34375, widths248/333/560.
- Candidate VI compact logical420 with Qt scale1.5 **118/118**, same font,
  sizes/weights/spacing, widths248/333/404. Short, intermediate, long,
  body-only and locale-specific generic real labels fit at fixed78 height,
  long title and two-line body elide with no overlap, reserve42 and
  privacy untouched. Actual root software-rendered offscreen synthetic
  tests, cloud fallback Sans Serif; matching Fedora runtime and installed
  font remain independent verification rather than a native Wayland claim.

### KineticWE session-bound autostart candidate
- Exact 0.2.3 source starts kineticwe-session.target asynchronously relative to native shell readiness; after compositor exit withdraws PID file then stops target. No XDG-autostart reliance, no Git/network on login.
- Synthetic autostart lifecycle 16/16 (wrong desktop/cgroup, managed/manual duplicate, occupied FDO, one explicit start, bounded readiness, changed identity, SIGTERM exact generation and foreign generation refusal, unit semantics, cancellation during preflight/Popen, stale prior-session journal recovery versus pending/live refusal, and generation recheck under controller lock). Native login/logoff has not been exercised.

## Documentation discipline

Parent source `61e5100b998ea8b826d2fb1866ae4859aa259ea99f2d45081c558d18bcaaadc5`.
Documentation-only change: the universal synchronization rule is repeated in
all seven tracked AGENTS.md files, with a dedicated linked project skill and
README/test-release guidance. The rule applies to functionality changes, bug
fixes and architecture decisions before commit/push (actual behavior, usage,
tests, limitations, current status, relevant agent skills/context), with
explanations/notes in Markdown and minimal safety-critical code comments.
No runtime
behavior, dependency, test or configuration change. Non-document tracked
blob hashes and modes were compared against the parent; all are identical.
This documentation change does not constitute new native/runtime validation.

## Active capture privacy indicators

Base `4a7bf285c382c7ac8de3b28f74024c4077654f7f8a791d47c6d5c289636f4915`.
Native source audit: KineticWE 0.2.3's vendored Noctalia 5.8
`src/pipewire/pipewire_service.cpp` (capture and privacy state) counts linked
eligible `Stream/Input/Audio` endpoints, excluding node.link-group,
node.passive and stream.capture.sink. It counts graph link existence, not
frames/audio flowing. Video capture uses linked video endpoints/technical
screen identifiers, also monitors direct V4L2 opens and supports per-kind
regex filters. No public Noctalia capture IPC was found. Actual user native
regex values were checked empty without reading graph/app contents. Tide
uses existing Quickshell PipeWire registry and relevant node trackers, no
second capture daemon or polling. KineticWE screencast source's
`kwin-screencast-` node-name prefix was verified from compositor source.
The same linked-presence rule may include paused/muted connected streams;
direct V4L2, all screen backend variants and custom native regex filters are
not covered. PipeWire graph caps: 512 nodes, 512 groups, 128 tracked nodes.

Green mic/red camera/amber screen dots (adjusted to surface contrast) and
localized accessible type labels, zero inactive width, timer/clock-aware
compact geometry, active-only expanded overview rows, fixed 42 logical px
reserve. Hover expands directly even if peek enabled. Application identity
only `application.name`, bounded/sanitized (40 Unicode characters, three
names per kind), ephemeral and absent outside eligible hover. No call
content, media payload, titles, channel/participants/duration, logs, history,
status IPC, or device actions. DND/notification preferences do not suppress
privacy capture status. Fresh native lock check requires narrow ScreenSaver
ActiveChanged and owner-change monitor registration acknowledgement; then
NameHasOwner and strict `locked:false`. Generation/epoch fencing and
monitor/owner/graph/hover loss block stale disclosure. Native ext-session-lock
remains authoritative. No lock polling or lockscreen changes.

- Pure synthetic graph tests **12/12** passed (linked/unlinked/filtered,
  unready/missing backend, camera/screen, dedup/mixed kinds, names gated,
  sanitized and bounded, graph overflow).
- Actual-root cloud EN **81/81**, 645 sampled frames, at preceding gate
  version (before replacing process-start delay with explicit monitor ACK);
  previous root notification regression with no capture **118/118**.
  Includes real test pointer hover, timer cue, compact reflow, lock/owner
  loss, stale delayed reply, DND independence, no app identity in status.
  Final ACK revision actual-root EN retry **91/91**, 896 sampled frames,
  including explicit absent-ACK denial. Cloud Qt 6.12.0-built Quickshell
  with Qt 6.12.1 runtime warned of ABI mismatch; scaled VI startup and
  first final EN ACK run exited 139 (EN passed assertions through
  absent-ACK hover entry). Preserve as runtime-failure evidence, not a
  successful check; the matching-runtime independent run below supersedes this release blocker.
- Independent matching Fedora private D-Bus probe verified native busctl
  text monitor acknowledgement on stderr after BecomeMonitor and exact
  ActiveChanged/NameOwnerChanged header formatting, unrelated synthetic
  signal excluded. Independent private PipeWire synthetic camera/screen
  links and node types verified; linkGroups state -1 despite tracked links
  active, supporting link-presence classification. No host graph, actual
  media, user notification content, or private app metadata was accessed.
  Exact final release `a20e5cbd138111334c2a468af656d29b9f85a86d050c308bc942ee83d475bb33`
  independent matching Fedora **446/446**: EN privacy root 91/91, scaled
  VI privacy root 91/91, full offscreen root 125/125, notification root
  118/118, independent notification root 16/16 and private PipeWire graph
  5/5. The cloud pure graph 12/12 is a separate suite. Matching-runtime
  tests are synthetic/private-bus/offscreen, not real capture or GPU FPS.
- After the failed login skip below, the approved guarded launcher updated the
  user's clean Fedora checkout from 4a7bf28 to a20e5cb and started Tide in
  independent-notification mode. Exact guard/child/sentinel identity and
  owned health passed, native bar hidden, Noctalia PID unchanged and native
  notification daemon remained false. No real capture/app metadata read;
  live privacy hover and all actual Wayland capture combinations are not
  claimed as verified.


### Autostart relogin recovery wait
- Actual Fedora login: enabled unit ran but immediately skipped because prior
  activation still existed; new Wayland socket stamp differed from prior
  fallback journal and all old processes were gone by inspection. Native
  shell continued and the existing guarded manual start succeeded.
- A distinct, valid prior socket stamp with lingering recovery now waits
  within the existing 60s readiness deadline without signaling or adopting
  the old guard. Current/ambiguous generation still refuses immediately.
- Synthetic lifecycle **19/19**, including old guard settling, a concurrent
  current generation refusing, malformed stamp refusing and persistent
  pending/live prior timeout; no forced logout or native settings changes.
  Independent QA of exact fix `c6cdc044b890bffb9c4b35da2a573d21a673b163f9ccdd64b71b353c376906a3`:
  19 official + 7 additional adversarial cases = **26/26**, no native state
  mutation. Actual next login is not yet verified.
