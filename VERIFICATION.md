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
