pragma Singleton
import QtQuick
import Quickshell

QtObject {
    id: i18n
    readonly property var systemLocale: Qt.locale()
    readonly property string requestedLocale: preferredLocale()
    readonly property string language: /^vi(?:[_-]|$)/i.test(requestedLocale) ? "vi" : "en"
    readonly property bool supportedLanguage: /^(en|vi)(?:[_-]|$)/i.test(requestedLocale)
    // Regional LC_TIME/LC_NUMERIC are independent of UI language.
    readonly property var locale: categoryLocale("LC_TIME")
    readonly property var numericLocale: categoryLocale("LC_NUMERIC")
    readonly property int firstDayOfWeek: locale.firstDayOfWeek

    function clean(name: string): string {
        return name.trim().split(".")[0].split("@")[0].replace(/-/g, "_");
    }

    function preferredLocale(): string {
        // LC_ALL overrides; LC_MESSAGES/LANGUAGE select UI preference.
        const all = Quickshell.env("LC_ALL") || "";
        if (all) return clean(all);
        const messages = Quickshell.env("LC_MESSAGES") || "";
        if (/^(C|POSIX)(?:[.@]|$)/i.test(messages)) return "C";
        const languages = (Quickshell.env("LANGUAGE") || "").split(":")
            .map(value => clean(value)).filter(value => value.length);
        if (languages.length)
            return languages.find(value => /^(en|vi)(?:[_-]|$)/i.test(value)) || languages[0];
        if (messages) return clean(messages);
        const current = systemLocale.name;
        if (current && current !== "C") return clean(current);
        return clean(Quickshell.env("LANG") || current || "C");
    }

    function categoryLocale(category: string): var {
        const explicit = Quickshell.env("LC_ALL") || Quickshell.env(category)
            || Quickshell.env("LANG") || systemLocale.name;
        return Qt.locale(clean(explicit || "C"));
    }

    // One catalog of complete English fallback strings.
    readonly property var vietnamese: ({
        "Previous month": "Tháng trước",
        "Back to overview": "Về tổng quan",
        "Next month": "Tháng sau",
        "Back": "Quay lại",
        "Toggle microphone": "Bật hoặc tắt mic",
        "Microphone in use": "Đang dùng mic",
        "Camera in use": "Đang dùng camera",
        "Screen sharing": "Đang chia sẻ màn hình",
        "Application unavailable": "Chưa rõ ứng dụng",
        "Details hidden": "Ẩn thông tin ứng dụng",
        "Night Light": "Ánh sáng đêm",
        "Unpin Control Center": "Bỏ ghim bảng điều khiển",
        "Pin Control Center": "Ghim bảng điều khiển",
        "On": "Đã bật",
        "Off": "Tắt",
        "Open network settings": "Mở cài đặt mạng",
        "Open Bluetooth settings": "Mở cài đặt Bluetooth",
        "Audio": "Âm thanh",
        "Muted": "Tắt tiếng",
        "Speakers": "Loa",
        "Unavailable": "Không khả dụng",
        "Open audio settings": "Mở cài đặt âm thanh",
        "Do Not Disturb": "Yên lặng",
        "Volume": "Âm lượng",
        "Brightness": "Độ sáng",
        "Notifications": "Thông báo",
        "Island notification previews": "Hiện thông báo trên Island",
        "Island only": "Chỉ trên Island",
        "Loading preference": "Đang tải tùy chọn",
        "Disabled in config": "Đã tắt trong cấu hình",
        "Preference not saved": "Chưa lưu tùy chọn",
        "Open center  ›": "Mở trung tâm  ›",
        "Open Notification Center": "Mở trung tâm thông báo",
        "Notification Center": "Trung tâm thông báo",
        "Open history in Noctalia": "Mở lịch sử từ Noctalia",
        "Noctalia notification history": "Lịch sử thông báo Noctalia",
        "Island Do Not Disturb": "Island không làm phiền",
        "Open": "Mở",
        "Island history": "Lịch sử thông báo Island",
        "Clear history": "Xóa lịch sử",
        "Dismiss notification": "Bỏ thông báo",
        "Open calendar": "Mở lịch",
        "Open apps or calculator": "Mở ứng dụng hoặc máy tính",
        "Timer": "Hẹn giờ",
        "Choose desktop": "Chọn desktop",
        "Now playing": "Đang phát",
        "Play or pause": "Phát hoặc tạm dừng",
        "Previous track": "Bài trước",
        "Next track": "Bài tiếp theo",
        "Overview": "Tổng quan",
        "Home": "Chính",
        "Calendar": "Lịch",
        "Time": "Hẹn",
        "Controls": "Điều khiển",
        "Search": "Tìm kiếm",
        "Desktops": "Desktop",
        "Clipboard": "Bảng nhớ",
        "Open Noctalia clipboard": "Mở bảng nhớ Noctalia",
        "Opens Noctalia": "Mở trong Noctalia",
        "↑↓ Select · Enter Open · Tab Tools · Esc Close": "↑↓ Chọn · Enter Mở · Tab Công cụ · Esc Đóng",
        "Noctalia history ↗": "Lịch sử Noctalia ↗",
        "Open history": "Mở lịch sử",
        "Noctalia notifications": "Thông báo Noctalia",
        "Open history in Noctalia ↗": "Mở lịch sử trong Noctalia ↗",
        "System settings ↗": "Cài đặt hệ thống ↗",
        "System": "Máy",
        "Open Island": "Mở Island",
        "Return to overview": "Quay lại tổng quan",
        "Search apps or enter an expression starting with equals": "Tìm ứng dụng hoặc nhập phép tính bắt đầu bằng dấu bằng",
        "Search apps or = expression": "Tìm ứng dụng hoặc = phép tính",
        "Calculator": "Máy tính",
        "Open with Noctalia": "Mở qua Noctalia",
        "Application": "Ứng dụng",
        "No apps found": "Không tìm thấy ứng dụng",
        "Enter an expression": "Nhập biểu thức",
        "Calculation result": "Kết quả phép tính",
        "Enter to select result, Ctrl+C to copy": "Enter để chọn kết quả, Ctrl+C để sao chép",
        "Example: = 2+2 · sqrt(16) · pi*3": "Ví dụ: = 2+2 · sqrt(16) · pi*3",
        "Photo": "Ảnh",
        "Wallpaper": "Hình nền",
        "Choose appearance": "Chọn giao diện",
        "Power": "Nguồn",
        "Power menu": "Menu nguồn",
        "↑ ↓ Select  •  Enter Open  •  Esc Close": "↑ ↓ Chọn  •  Enter Mở  •  Esc Đóng",
        "Open Noctalia launcher": "Mở launcher Noctalia",
        "No media player": "Không có trình phát nhạc",
        "No media playing": "Không phát media",
        "No player available": "Chưa có trình phát",
        "Lock": "Khóa",
        "Sleep": "Ngủ",
        "Log out": "Đăng xuất",
        "Logout": "Thoát",
        "Restart": "Khởi động lại",
        "Shut down": "Tắt máy",
        "Confirm action": "Xác nhận thao tác",
        "Session": "Phiên làm việc",
        "Noctalia power menu": "Menu nguồn Noctalia",
        "Cancel": "Hủy",
        "Confirm": "Xác nhận",
        "Open Control Center": "Mở bảng điều khiển",
        "Dark": "Tối",
        "Light": "Sáng",
        "Auto": "Tự động",
        "Follow system": "Theo hệ thống",
        "Appearance": "Giao diện",
        "Not connected": "Chưa kết nối",
        "Noctalia palette and settings": "Bảng màu và cài đặt Noctalia",
        "TIMER": "HẸN GIỜ",
        "Pause": "Tạm dừng",
        "Resume": "Tiếp tục",
        "Start": "Bắt đầu",
        "Reset": "Đặt lại",
        "Loading...": "Đang tải...",
        "Reading wallpapers...": "Đang đọc hình nền...",
        "No images in the Noctalia folder.": "Chưa có ảnh trong thư mục Noctalia.",
        "Previous image": "Ảnh trước",
        "Next image": "Ảnh tiếp",
        "Open Noctalia wallpaper picker": "Mở trình chọn hình nền Noctalia",
        "Apply": "Áp dụng",
        "Workspaces": "Không gian làm việc",
        "Active": "Đang dùng",
        "Choose ›": "Chọn ›",
        "Unable to read desktop list": "Không thể đọc danh sách desktop",
        "Timer has finished.": "Hẹn giờ đã kết thúc.",
        "Battery %1 percent": "Pin %1 phần trăm",
        "Battery unavailable": "Pin không khả dụng",
        "Pause %1": "Tạm dừng %1",
        "Play %1": "Phát %1",
        "%1? Save your open work first.": "%1? Hãy lưu công việc đang mở.",
        "Appearance %1": "Giao diện %1",
        "%1 min": "%1 phút",
        "%1 local image": "%1 ảnh cục bộ",
        "%1 local images": "%1 ảnh cục bộ",
        "Choose wallpaper %1": "Chọn hình nền %1",
        "%1 desktop": "%1 desktop",
        "%1 desktops": "%1 desktop",
        "Desktop %1": "Desktop %1",
        "Expression is too long": "Biểu thức quá dài",
        "Result is not finite": "Kết quả không hữu hạn",
        "Expression is too complex": "Biểu thức quá phức tạp",
        "Expression is nested too deeply": "Biểu thức lồng quá sâu",
        "Missing closing parenthesis": "Thiếu dấu ngoặc đóng",
        "Use sqrt(expression)": "Dùng sqrt(biểu thức)",
        "Square root of a negative number": "Căn bậc hai của số âm",
        "Unknown function or constant": "Hàm hoặc hằng số không hợp lệ",
        "Expected a number": "Cần nhập một số",
        "Division by zero": "Không thể chia cho 0",
        "Modulo by zero": "Không thể lấy dư với 0",
        "Unexpected character": "Ký tự không hợp lệ",
        "Invalid expression": "Biểu thức không hợp lệ",
        "Theme": "Giao diện",
        "Dark mode": "Chế độ tối",
        "Light mode": "Chế độ sáng",
        "Current system mode": "Chế độ hệ thống hiện tại",
        "Mode preview": "Xem trước chế độ",
        "Reboot": "Khởi lại",
        "Mute": "Tắt",
        "New notification": "Thông báo mới",
        "Dismiss notification preview": "Ẩn thông báo trên Island",
        "Open notification history": "Mở lịch sử thông báo",
        "Current palette": "Bảng màu hiện tại",
        "Background": "Nền",
        "Surface": "Lớp nền",
        "Accent": "Màu nhấn",
        "Text": "Chữ",
        "Alert": "Cảnh báo",
        "Palette source": "Nguồn bảng màu",
        "From wallpaper": "Theo hình nền",
        "Named themes": "Bảng màu có sẵn",
        "Selected": "Đang dùng",
        "Not available": "Không khả dụng",
        "Follow wallpaper colors": "Theo màu hình nền",
        "Color scheme %1": "Bảng màu %1",
        "Choose color scheme": "Chọn bảng màu",
        "No additional color schemes": "Không có bảng màu khác",
        "Color schemes": "Bảng màu hệ thống",
        "Preview unavailable": "Không có bản xem trước",
        "Display mode": "Chế độ hiển thị",
        "Refresh color schemes": "Làm mới bảng màu",
        "Wallpaper-generated": "Tạo từ hình nền",
        "Fixed preset": "Bảng màu cố định",
        "Preview": "Xem trước",
        "Applied": "Đang dùng",
        "Read-only theme": "Bảng màu chỉ đọc",
        "Apply preview": "Áp dụng bản xem trước",
        "Scroll or use arrows": "Cuộn hoặc dùng phím mũi tên",
        "Enter Apply": "Enter Áp dụng",
        "Esc Back": "Esc Quay lại",
        "Tab Mode": "Tab Chế độ",
        "Browse color schemes": "Duyệt bảng màu",
        "Mode %1": "Chế độ %1",
        "Mode preview: %1": "Xem trước chế độ: %1",
        "Choose display mode": "Chọn chế độ hiển thị",
        "Current wallpaper": "Hình nền hiện tại",
        "Wallpaper colors": "Màu hình nền",
        "No preview colors": "Chưa có màu xem trước",
        "System settings": "Cài đặt hệ thống",
        "Theme applied": "Bảng màu đã áp dụng",
        "Default": "Mặc định",
        "Active wallpaper override": "Ghi đè từ hình nền hiện tại",
        "Enter set default": "Enter Đặt mặc định",
        "Follows wallpaper": "Theo hình nền"
})

    function tr(key: string): string {
        return language === "vi" ? (vietnamese[key] || key) : key;
    }

    function privacyKind(kind: string): string {
        return tr(kind === "mic" ? "Microphone in use"
            : kind === "camera" ? "Camera in use" : "Screen sharing");
    }

    function format(key: string, args): string {
        return tr(key).replace(/%([1-9])/g, (whole, digit) =>
            Number(digit) <= args.length ? String(args[Number(digit) - 1]) : whole);
    }

    function number(value: real): string {
        return Number(value).toLocaleString(numericLocale, "f", 0);
    }

    function percentage(value: real): string {
        return number(Math.round(value)) + numericLocale.percent;
    }

    function digits(value: string, timeDigits: bool): string {
        const zero = (timeDigits ? locale : numericLocale).zeroDigit.charCodeAt(0);
        if (zero === 48) return value;
        return value.replace(/[0-9]/g, digit => String.fromCharCode(zero + Number(digit)));
    }

    // Keep 24h HH:mm; locale controls digits and calendar.
    function clock(value: date): string {
        return digits(Qt.formatTime(value, "HH:mm"), true);
    }

    function date(value: date, compact: bool): string {
        const numeric = value.toLocaleDateString(locale, Locale.ShortFormat);
        if (compact) return numeric;
        return locale.dayName(value.getDay(), Locale.LongFormat) + ", " + numeric;
    }

    function month(value: date): string {
        const title = value.toLocaleDateString(locale, "MMMM yyyy");
        return title.charAt(0).toLocaleUpperCase() + title.slice(1);
    }

    function calculatorResult(value: string): string {
        return digits(value.replace(".", numericLocale.decimalPoint), false);
    }

    function calculatorExpression(value: string): string {
        const localizedDecimal = numericLocale.decimalPoint;
        const normalized = localizedDecimal === "." ? value
            : value.split(localizedDecimal).join(".");
        const zero = numericLocale.zeroDigit.charCodeAt(0);
        if (zero === 48) return normalized;
        return Array.from(normalized).map(ch => {
            const n = ch.charCodeAt(0) - zero;
            return n >= 0 && n <= 9 ? String(n) : ch;
        }).join("");
    }
}
