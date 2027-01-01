# Tide Island v5

Dynamic Island kiểu Dynamite cho KineticWE/Noctalia trên Fedora. Một pill
animate từ đồng hồ sang overview, Control Center, workspace, launcher,
calculator, lịch, timer, theme, hình nền và menu nguồn. Có cue thông báo
mới nếu API/gate Noctalia xác minh an toàn.

Giao diện theo locale hệ thống (en_US/vi_VN), màu tự cập nhật từ palette
Noctalia, vùng reserve cố định 52 px mặc định. Theme/hình nền: di chuyển
bằng phím hoặc scroll để preview, Enter/Áp dụng để đổi thật, Esc/hủy để
quay về palette hiện tại. Carousel trượt và biến hình liên tục, chuyển hướng ngay khi nhận phím/scroll
mới. Gradient sương cố định ở hai mép, giữ rõ mục được chọn ở giữa.
Noctalia vẫn là nguồn thiết lập thật. Launcher prewarm để tránh hitch lần
mở đầu. Không cần cài bộ font hay runtime bổ sung.

## Chạy thử, chưa thay Tide

Bản preview trên cloud chưa được kích hoạt trên Fedora. Giữ Tide/Accordion
hiện tại; giải nén vào thư mục riêng, chạy trong phiên đồ họa:

```bash
P="$HOME/Downloads/tide-island-v5"  # sửa theo thư mục giải nén
noctalia-kwe msg status
qs --no-duplicate -p "$P"
```

Terminal khác: `qs -p "$P" ipc call island ready`, `status`,
`toggleControlCenter` hoặc `toggleLauncher`. Thử hover, desktop trống,
keyboard focus, ESC, click-through và Wallhaven. Hai bar cùng hiện có thể
chồng nhau; đặt `reserveSpace: false` chỉ trong bản thử nếu cần.

Dừng bản thử bằng Ctrl+C hoặc:

```bash
noctalia-kwe msg bar-show
qs kill -p "$P"
```

Chỉ sau khi kiểm chứng trên KineticWE và đồng ý thay bar mới sao lưu/thay
`~/.config/quickshell/island`. Nếu hệ thống đã có script chuyển bar riêng, hãy kiểm tra đúng đường dẫn
trước khi dùng chế độ rollback của script. Không bật autostart hoặc
restart compositor; script cá nhân không nằm trong repository này.

Notification chỉ là cue chung, không đọc lịch sử hay hiển thị title/body;
toast Noctalia vẫn có thể hiện song song. Nếu gate lock/DND/filter/API
không an toàn, cue sẽ không hiện. Tắt riêng bằng
`enableNotificationIsland: false`. Xem [VERIFICATION.md](VERIFICATION.md)
về kết quả và giới hạn cloud; coder đọc [AGENTS.md](AGENTS.md).
