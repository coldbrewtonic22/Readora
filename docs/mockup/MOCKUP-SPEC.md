# Readora — Mockup Spec (Design System + quy tắc dựng Figma)

> **Dành cho:** **Claude Chat** (dựng mockup trên Figma, tư vấn thiết kế), **CodeX** (code giao diện Flutter khớp Figma), thành viên nhóm.
> **Đính kèm khi giao việc cho Claude Chat:** `docs/SPEC.md`, file này, `docs/spec/06-screens.md`, `docs/spec/10-sample-data.md`, và spec module của màn hình đang làm (ví dụ `docs/spec/08-audiobook.md` cho U29–U32).
> **Nguyên tắc vàng:** một design system duy nhất. Không ai tự thêm màu, font, kích thước, component ngoài file này. Cần thêm → đề xuất sửa file này trước (ghi vào §9).
> **Nguồn sự thật:** quy tắc → file này · hình ảnh → Figma (`n7yvB3b9aKqX64p5fFQVZN`) · dữ liệu mẫu → `10-sample-data.md`. Lệch nhau → sửa cho khớp, ghi §9.

---

## 1. Bối cảnh thiết kế

| | |
|---|---|
| **Sản phẩm** | App Android nhật ký đọc **sách giấy** (trọng tâm) và **sách nói**, kèm góc đọc IoT (đèn vòng LED, cảm biến người) và bookmark NFC |
| **Người dùng** | Người đọc Việt Nam 18–30 tuổi, đọc buổi tối, nghe sách khi di chuyển, không thích gõ nhiều |
| **Việc chính của giao diện** | Ghi nhận việc đọc/nghe nhanh nhất có thể (chạm thẻ, chụp trang, bấm đánh dấu) và cho cảm giác *muốn quay lại đọc tiếp* |
| **Tính cách** | Yên tĩnh, chăm chút, ấm — như cuốn sổ được giữ gìn dưới ánh đèn bàn. Không màu mè, không "gamification" ồn ào |

### Ý tưởng chủ đạo: *Ánh đèn bàn đọc*

- Phần lớn giao diện là **giấy và mực**: nền sáng hơi ngả xanh xám, chữ màu mực lục đậm, màu chính **xanh trà**.
- **Ánh đèn hổ phách** là màu hiếm, chỉ cho những gì liên quan *đang đọc/nghe*: phiên đọc, trình phát sách nói, góc đọc, streak, và **tô sáng kết quả tìm kiếm**.
- **Điểm nhấn duy nhất:** màn **Phiên đọc (U10)** — nền tối như góc đọc ban đêm, **vòng 16 chấm sáng** mô phỏng vòng LED WS2812B ngoài đời. Vòng này xuất hiện thu nhỏ ở Trang chủ và thanh mini phiên đọc.
- **Trình phát sách nói (U30)** dùng chung nền đêm với U10 (cùng "góc đọc ban đêm") nhưng **không** dùng LED Ring — trung tâm là bìa sách và nút phát màu đèn. Hai màn là anh em, không phải bản sao.
- **Họa tiết ruy băng bookmark** (dải dọc đuôi xẻ chữ V) đánh dấu sách đã gắn bookmark NFC và làm chỉ báo tab đang chọn.

Mọi thứ khác **tiết chế**: không gradient trang trí, không đổ bóng đồng loạt, không thẻ nào cũng bo tròn giống nhau.

---

## 2. Design tokens

### 2.1 Màu

Trong Figma: collection Variables **"Color"**, 2 mode **Sáng / Tối**, tên dạng `nhóm/tên` (`bg/paper`, `text/ink`, `primary/soft`, `lamp/lamp`, `status/danger`, `night/night`, `heat/0`, `cover/1` …). Trong Flutter: `app/theme/tokens.dart` cùng tên (camelCase). Khối CSS dưới đây là **giá trị chuẩn**.

```css
:root {
  /* Nền & bề mặt */
  --paper:        #F3F4EF;  /* nền app */
  --surface:      #FFFFFF;  /* thẻ, sheet */
  --surface-2:    #E9ECE5;  /* ô nhập, chip chưa chọn, vùng lõm */
  --line:         #D8DCD3;  /* viền 1px, divider */

  /* Chữ */
  --ink:          #1C2321;  /* chữ chính */
  --ink-2:        #59625E;  /* chữ phụ, meta, placeholder */
  --ink-3:        #8A938F;  /* CHỈ disabled & trang trí (2.65:1) */
  --on-primary:   #FFFFFF;

  /* Màu chính: xanh trà */
  --primary:      #2A5C4F;
  --primary-press:#214A3F;
  --primary-soft: #DCE8E2;

  /* Ánh đèn (dùng tiết kiệm) */
  --lamp:         #F0A92E;
  --lamp-soft:    #FCEBC6;
  --lamp-ink:     #6B4500;  /* chữ trên nền lamp-soft */

  /* Trạng thái */
  --success:      #2F7D4F;
  --danger:       #B4372C;
  --danger-soft:  #F6DEDB;
  --offline:      #8A938F;

  /* Lịch nhiệt (lamp trộn surface 25/50/75/100%) */
  --heat-0:       var(--surface-2);
  --heat-1:       #FBE9CB;
  --heat-2:       #F7D496;
  --heat-3:       #F4BE62;
  --heat-4:       #F0A92E;

  /* Đêm — U10, U30, mini bar (không đổi theo theme) */
  --night:        #101513;
  --night-2:      #1A211E;
  --night-ink:    #E9EEEB;
  --night-ink-2:  #9AA5A0;
  --led-off:      #2A332F;

  /* Bìa tự vẽ (không đổi theo theme) */
  --cover-1:#2A5C4F; --cover-2:#7A4E2D; --cover-3:#3E4A6B; --cover-4:#8C3B3B;
  --cover-5:#5E6B3A; --cover-6:#6B4E71; --cover-7:#2F6670; --cover-8:#8A6D24;
}

/* Mode Tối */
:root[data-theme="dark"] {
  --paper:#121715; --surface:#1A201E; --surface-2:#232A27; --line:#2E3633;
  --ink:#E7ECE9; --ink-2:#A0AAA5; --ink-3:#6E7874; --on-primary:#0E1A16;
  --primary:#86C3B0; --primary-press:#9FD2C2; --primary-soft:#1F3A33;
  --lamp:#F5B544; --lamp-soft:#3A2E14; --lamp-ink:#F7D79A;
  --success:#6CC08E; --danger:#E5867B; --danger-soft:#3A1F1C; --offline:#6E7874;
  --heat-1:#514528; --heat-2:#886B31; --heat-3:#BE903B; --heat-4:#F5B544;
}
```

**Quy tắc dùng màu:**
- `--lamp` **không** làm màu chữ trên nền sáng. Chữ trên `--lamp-soft` dùng `--lamp-ink`.
- Mỗi màn hình **tối đa một** nút Primary (hoặc một nút Lamp trên nền đêm).
- `--danger` chỉ cho hành động phá huỷ và lỗi.
- Bìa tự vẽ: mockup dùng `cover/((# − 1) % 8 + 1)` theo số thứ tự sách ở `10-sample-data.md §3`; app dùng `hash(title) % 8`.

### 2.2 Chữ

Figma: Text Styles cùng tên. Flutter: `TextTheme` + `ReadoraText` extension cùng tên.

| Style | Font | Cỡ / dòng (dp) | Độ đậm | Dùng cho |
|---|---|---|---|---|
| `display` | Literata | 30 / 38 | 600 | Tên sách ở U07, số lớn màn ăn mừng |
| `title-lg` | Be Vietnam Pro | 24 / 32 | 600 | Tiêu đề tab chính |
| `title` | Be Vietnam Pro | 19 / 26 | 600 | Tiêu đề màn con, sheet |
| `title-sm` | Be Vietnam Pro | 16 / 22 | 600 | Tiêu đề thẻ, tên mục |
| `body` | Be Vietnam Pro | 16 / 24 | 400 | Nội dung |
| `body-sm` | Be Vietnam Pro | 14 / 20 | 400 | Meta, mô tả phụ |
| `label` | Be Vietnam Pro | 14 / 20 | 500 | Nút, chip, tab |
| `caption` | Be Vietnam Pro | 12 / 16 | 500 | Nhãn trục, huy hiệu (không nhỏ hơn 12) |
| `book-title` | Literata | 16 / 22 | 600 | Tên sách trong danh sách, thẻ |
| `book-title-sm` | Literata | 14 / 20 | 600 | Thanh mini, dòng chật |
| `quote-italic` | Literata | 18 / 30 | 400 nghiêng | **Nội dung trích đoạn** |
| `quote` | Literata | 18 / 30 | 400 | Văn bản dài: ghi chú ở U16, câu trích trên Cover/Onboarding |
| `timer` | Be Vietnam Pro | 52 / 60 | 300, tabular-nums | Đồng hồ U10 |
| `timecode` | Be Vietnam Pro | 14 / 20 | 500, tabular-nums | Mốc sách nói `18:42`, `1:02:15` (U30, chip mốc) |

- **Be Vietnam Pro** cho giao diện; **Literata** cho tên sách và trích đoạn. Nếu lỗi dấu → Noto Serif.
- **Viết hoa đầu câu**; **không** IN HOA toàn bộ nhãn.
- Thơ/câu nhiều dòng: dấu `/` trong spec = **xuống dòng**, mỗi dòng viết hoa chữ đầu.

### 2.3 Khoảng cách, bo góc, đổ bóng

| Token | Giá trị |
|---|---|
| Lưới | bội số 4: `4 8 12 16 20 24 32 40 48` |
| Lề màn hình | 16 |
| Khoảng giữa khối lớn | 24 |
| Bo góc | `r-xs 3` (bìa sách) · `r-sm 8` (ô nhập, chip nhỏ, ô lịch) · `r-md 14` (thẻ, FAB, thanh mini) · `r-lg 24` (mép trên bottom sheet) · `r-pill 999` (nút, chip lọc, thanh tìm, pill) |
| Viền thẻ | 1px `line`, **không** đổ bóng |
| Đổ bóng nổi (FAB, sheet, thanh mini, snackbar) | `0 6 20 rgba(16,32,26,.14)` |
| Bóng gáy bìa | `inset 3 0 0 rgba(0,0,0,.18)` + `0 1 2 rgba(0,0,0,.2)` |
| Vùng chạm tối thiểu | 48 × 48. Hình **nhìn thấy** được phép nhỏ hơn (nút phát Mini player 40, AudioRefChip 28) nhưng vùng chạm vẫn 48: Figma đặt hình trong khung 48 trong suốt; Flutter dùng `SizedBox(48)`/`minimumSize` hoặc `MaterialTapTargetSize.padded` |

### 2.4 Biểu tượng

- **Material Symbols Rounded**, 24 (20 trong chip/meta), `wght 400`, `FILL 0`; tab chọn `FILL 1`.
- **Figma:** biểu tượng là chữ ligature; bản đặc dùng font **Material Icons Round** (Figma không chỉnh trục FILL).
- **Flutter:** package `material_symbols_icons` (`Symbols.x`, `fill: 0/1`); không trộn `Icons.*`.
- **Không emoji.**
- Danh sách dùng trong app: `menu_book` · `auto_stories` · `edit_note` · `format_quote` · `insights` · `search` · `nfc` · `light` · `chair` · `person` · `person_off` · `local_fire_department` · `photo_camera` · `document_scanner` · `pause` · `play_arrow` · `stop` · `router` · `qr_code_scanner` · `qr_code` · `lock` · `admin_panel_settings` · `home` · `arrow_back` · `add` · `check` · `close` · `more_vert` · `tune` · `star` · `bookmark` · `calendar_month` · `history` · `settings` · `logout` · `delete` · `edit` · `content_copy` · `share` · `filter_list` · `sort` · `grid_view` · `view_list` · `flash_on` · `crop` · `local_shipping` · `category` · `group` · `dashboard` · `cloud_off` · `notifications` · **sách nói:** `headphones` · `replay_10` · `forward_30` · `skip_previous` · `skip_next` · `speed` · `bedtime` (hẹn giờ) · `queue_music` (danh sách chương) · `bookmark_add` (đánh dấu) · `expand_more` · `library_music` (file từ máy) · `travel_explore` (LibriVox) · `drag_indicator` · `graphic_eq` (đang phát) · **bổ sung 18/11:** `refresh` (mọi nút "Thử lại") · `remove` · `check_circle` · `error` · `timer` · `visibility` · `visibility_off` · `mail` · `undo` · `chevron_right` · `keyboard_arrow_down` · `brightness_6` (độ sáng) · `touch_app` (phiên thủ công) · `radio_button_checked` · `radio_button_unchecked` · `search_off` (tìm không có kết quả) · `photo_library` (chọn ảnh có sẵn ở U13) · `check_box` · `check_box_outline_blank` (chọn nhiều) · `lock_open` (**chỉ** cho lời nhắc "mở khoá màn hình để đọc NFC": C02 trang 2, có thể dùng ở U09; `lock` giữ cho tài khoản bị khoá C06 và khối riêng tư A03).

### 2.5 Chuyển động (ghi chú prototype)

- Phản hồi chạm 100 ms. Mở sheet/màn 250 ms `cubic-bezier(.2,.8,.2,1)`; đóng 180 ms.
- LED U10 sáng dần khi thêm phút (300 ms); vắng: chấm "thở" 3 giây.
- U30: biểu tượng `graphic_eq` cạnh tên chương nhấp nhẹ khi đang phát; không hiệu ứng khác.
- Không hiệu ứng xuất hiện cho từng thẻ.

---

## 3. Component

Figma: mỗi component là **Component Set** với thuộc tính dạng `Style=…, State=…, Size=…` (đã làm đúng ở Design System). Flutter: một widget trong `core/widgets/` cùng tên.

### 3.1 Cơ bản

| Component | Mô tả |
|---|---|
| **Button** | Style: Primary (`primary`), Secondary (nền `primary-soft`, chữ `primary`), Outline (1px `line`), Text, Danger (`danger`), **Lamp** (nền `lamp`, chữ `night` — Kết thúc ở U10, Phát ở U30), **Night outline** (viền 1px `night-ink-2`, chữ `night-ink` — Tạm dừng ở U10). State: Default · Pressed (state layer 6–12% **phủ lên** nền) · Disabled (opacity .38). Cao 48, bo pill, `label` |
| **IconButton** | 48 vùng chạm; biến thể Plain / Tonal (`primary-soft`) / Night (`night-2`, 56) |
| **FAB** | 56 × 56, bo `r-md`, `primary`, bóng nổi |
| **Chip lọc** | Cao 36, pill; chưa chọn `surface-2` / chọn `primary-soft` + `check` 18 |
| **Segmented** | Nền `surface-2`, pill; mục chọn `surface` + bóng `0 1 2 rgba(0,0,0,.08)` |
| **TextField** | Nhãn `label` **phía trên**; ô 52, `surface-2`, `r-sm`; focus viền 2px `primary`; chữ `ink`; **placeholder `ink-2`**; disabled `ink-3`; lỗi viền `danger` + dòng lỗi `body-sm danger`. Biến thể Multiline (cảm nghĩ, tối thiểu 3 dòng) |
| **Search bar** | 48, pill, `surface-2`, `search` trái, `close` phải |
| **Slider** | Ray 4, phần đã chạy `primary` (trên nền đêm: `lamp`), nút kéo 20. **Figma:** thuộc tính `Giá trị` — `77%` (vị trí tua mẫu 18:42 / 24:10, mặc định) và `71%` (độ sáng 180); phần đã chạy co giãn theo bề ngang. Cần giá trị khác thì thêm biến thể, không detach. **Flutter:** dùng `Slider` thật, không có giới hạn này |
| **Switch** | Thanh 52×32 bo pill, vùng chạm 48. Bật: nền `primary`, nút tròn `on-primary` 24. Tắt: nền `surface-2`, viền 2px `line`, nút tròn `ink-2` 16. Disabled: opacity .38. Dùng cho bật/tắt tức thì (U26 đèn chào, U28 tự tạm dừng, nhắc check-in, giao diện) |
| **Checkbox** | Chọn **nhiều**: `check_box` FILL màu `primary` / `check_box_outline_blank` màu `ink-2`, 24, vùng chạm 48 (U13 chọn dòng, U23 chọn sách). Chọn **một** dùng radio `radio_button_checked` `primary` / `radio_button_unchecked` `ink-2` (U22, U31) |

### 3.2 Đọc sách & nghe

| Component | Mô tả |
|---|---|
| **BookCover** | 2:3; **XS 32×48** (Mini player và dòng nhắc tới sách trong màn khác: chọn sách ở U14, dòng sách ở U16, đầu kết quả ở U17, sheet chi tiết ngày ở U19) · S 40×60 (BookRow, danh sách) · M 72×108 · L 120×180. `r-xs` + bóng gáy. Tự vẽ: nền `cover/N`, chữ trắng; **XS/S chỉ chữ cái đầu** (Literata 600, trái dưới); M/L tên sách Literata trái dưới + tác giả `caption`. **Tên sách trên bìa chỉ xuống dòng ở khoảng trắng, không bao giờ ngắt giữa một từ, không bao giờ cắt "…"** (sai: "Algorit/hms", "Karama…"): tối đa 3 dòng (M) / 4 dòng (L); từ nào dài hơn bề ngang thì giảm cỡ chữ, tối thiểu **10** (chữ trên bìa là trang trí — tên sách luôn hiện lại bằng chữ thật cạnh bìa); vẫn không vừa thì bìa đó **chỉ hiện chữ cái đầu** như cỡ S. Flutter: đo bằng `TextPainter` trong widget BookCover. Gắn bookmark: ruy băng `lamp` 10×18 mép trên phải. **Sách nói:** huy hiệu tròn 20 `night` + `headphones` 14 màu `lamp` ở góc dưới phải (thay cho ruy băng — sách nói không có bookmark) |
| **BookRow** | BookCover S + `book-title` + tác giả `body-sm ink-2` + dòng phụ (tiến độ / ngày xong / Rating / "Sách nói · còn 54 giờ") |
| **Rating** | 5 sao, 16 hoặc 32. Đầy `primary` FILL, rỗng `line`. Không dùng `lamp` |
| **ProgressBar** | Cao 4, `surface-2` / `primary`, pill; nhãn `298/980 trang` hoặc `11% · còn 54 giờ` |
| **LED Ring** | 16 chấm. Large: bán kính 112, chấm 14 (U10). Small: bán kính 22 (U01). Mini: vòng 32, chấm 3 (thanh mini). Sáng `lamp` + quầng `0 0 12 3 rgba(240,169,46,.55)`; tắt `led-off`. Vắng: viền hổ phách mờ. Offline: xám. Số chấm sáng = `floor(phút hôm nay / mục tiêu × 16)`, tối đa 16 |
| **DeviceStatusPill** | Cao 24, pill, nền `surface-2` (nền đêm: `night-2`); chấm 8 + `caption`: Có người (`lamp`) · Vắng (`ink-3`) · Offline (chấm rỗng `offline`) |
| **StreakBadge** | `local_fire_department` FILL `lamp` + số `title-sm` (lớn: 32 + `title-lg`) |
| **Heat cell** | 14×14, bo 3, `heat/0…4`. Ô lịch tháng ở U19 có số ngày: chữ luôn `ink` trên mọi mức (`ink-2` trên `heat-4` chỉ đạt 3,13:1); ô hôm nay thêm viền 2px `ink` |
| **Highlight** | Nền `lamp-soft`, chữ `lamp-ink`, bo 3, padding ngang 2 |
| **Mini session bar** | Nổi trên bottom nav, cao 56, `night`, `r-md`, bóng nổi: LED Ring mini + `book-title-sm night-ink` + đồng hồ `timecode` + nút tạm dừng |
| **Mini player** *(mới)* | Cùng khung Mini session bar (cao 56); trái: **BookCover XS** 32×48; giữa: `book-title-sm night-ink` + dòng `timecode night-ink-2` "Chương 12 · 18:42"; phải: nút phát/tạm dừng **hình tròn 40** nền `lamp`, biểu tượng `night`, đặt trong **vùng chạm 48**. Thanh tiến độ chương 2px `lamp` sát mép dưới. Khi nào hiện: [06-screens.md §1](../spec/06-screens.md#1-bản-đồ-điều-hướng) |
| **Seek bar** *(mới)* | Trên nền đêm: Slider (ray `night-2`, phần đã nghe `lamp`) + hai nhãn `timecode night-ink-2` hai đầu (`18:42` … `24:10`) |
| **Player controls** *(mới)* | Hàng 5 nút: `skip_previous` 48 · `replay_10` 48 · **Phát/Tạm dừng** tròn 72 nền `lamp` biểu tượng `night` 36 · `forward_30` 48 · `skip_next` 48. Biểu tượng phụ màu `night-ink` |
| **Player actions** *(mới)* | Hàng 4 nút nhãn dưới (`caption night-ink-2`): `speed` "1.25×" · `bedtime` "Hẹn giờ" (khi bật: "Còn 23 phút", màu `lamp`) · `queue_music` "Chương" · `bookmark_add` "Đánh dấu" |
| **TrackRow** *(mới)* | Cao 56: số chương `caption ink-2` (rộng 32) · tên chương `body` (1 dòng, cắt …) · thời lượng `timecode ink-2`. Đang nghe: nền `lamp-soft`, chữ `lamp-ink`, `graphic_eq` thay số. Đã nghe xong: `check` 18 `ink-2` |
| **AudioRefChip** *(mới)* | Chip **nhìn thấy cao 28, vùng chạm 48**, pill, nền `surface-2`, `play_arrow` 16 + `timecode` "Chương 12 · 18:42" chữ `ink`. Chạm → mở U30 tại mốc |
| **LibrivoxResultRow** *(mới)* | BookCover S (tự vẽ) + `book-title` + tác giả `body-sm ink-2` + meta `caption ink-2` "English · 61 giờ · 365 chương" + nút `add` Tonal |
| **SourceNote** *(mới)* | Dòng `caption ink-2` có biểu tượng 16: `travel_explore` "Sách nói từ LibriVox — miền công cộng" / `library_music` "File trên máy này" |

### 3.3 Thẻ & phản hồi

| Component | Mô tả |
|---|---|
| **Card** | `surface`, viền 1px `line`, `r-md`, padding 16 |
| **StatTile** | Số `title-lg` + nhãn `body-sm ink-2` + biểu tượng 20 trong ô `primary-soft` |
| **QuoteCard** | `format_quote` **28** `primary-soft` góc trên trái; nội dung `quote-italic`; cảm nghĩ `body-sm` trong khối `surface-2 r-sm`; meta `caption ink-2` "Tên sách · tr. 54 · 11/11/2026" (tối đa 2 dấu `·`); entry sách nói: AudioRefChip thay "tr. …" |
| **NoteCard** | Chip loại (`Giữa chừng` `primary-soft` / `Sau phiên đọc` `primary-soft` / `Đọc xong` `lamp-soft`); nội dung `body`; meta |
| **Bottom sheet** | `surface`, bo trên `r-lg`, tay kéo 32×4 `line`, padding 24; nền phía sau tối 40% |
| **Snackbar** | Nền `ink`, chữ `paper`, `r-sm`, nổi trên bottom nav 8; nút hành động chữ `primary-soft` |
| **EmptyState** | Biểu tượng 48 trong vòng 88 `primary-soft` + `title-sm` + một câu hướng dẫn + một nút Secondary. Trạng thái lỗi: nút "Thử lại" có biểu tượng `refresh` (áp dụng cho **mọi** nút "Thử lại", kể cả banner lỗi U30) |
| **Biểu đồ** | Cột `primary` (kỳ hiện tại `lamp`), bo đầu 4; lưới 1px `line`; nhãn `caption ink-2`. **Cột chồng Đọc/Nghe/Thủ công:** Đọc `primary` · Nghe `primary-soft` có viền 1px `primary` · Thủ công `surface-2`. Có chú thích |

### 3.4 Điều hướng

| Component | Mô tả |
|---|---|
| **Status bar** | 28, giờ theo thời điểm của khung: mặc định `20:15`; U09 `19:33`; khung minh hoạ Mini player `07:35` (10-sample-data §1, §4b). `ink` (nền đêm: `night-ink`) |
| **Top app bar** | Tab chính: `title-lg` trái + kính lúp + avatar 32. Màn con: `arrow_back` + `title` + hành động phải |
| **Bottom nav (User)** | 72 + 16 thanh cử chỉ; 4 tab + **nút Đọc** tròn 56 giữa: mặc định `primary` + `menu_book`; có phiên đọc: `night`, viền 2px `lamp`, biểu tượng `lamp`; **có sách nói đang mở và không có phiên đọc: `night`, viền 2px `lamp`, biểu tượng `headphones` `lamp`** (thứ tự ưu tiên ở 06-screens §1). Tab chọn: FILL + ruy băng `primary` 10×14 phía trên |
| **Bottom nav (Admin)** | 5 tab: Tổng quan (`dashboard`) · Người dùng (`group`) · Danh mục (`menu_book`) · Bookmark (`nfc`) · Thiết bị (`router`) |

---

## 4. Quy tắc dựng Figma

### 4.1 Trang

| Trang | Nội dung |
|---|---|
| Cover | Bìa 1920×1080 |
| Design System | Các board: Màu · Chữ · Biểu tượng · Component — Cơ bản · Component — Đọc sách & nghe · Component — Thẻ & phản hồi · Component — Điều hướng |
| C · Auth | C01–C07. C03 có lối vào quản trị và [C07](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=136-204) có bốn khung mặc định, đang xác thực, sai thông tin và chưa có quyền. Nhánh Admin bị khoá dùng C06. |
| U · Home & Library | U01–U08 (+ U07 biến thể sách nói, U02 minh hoạ Mini player lúc 07:35) |
| U · Reading | U09–U12 |
| U · Notebook & Search | U13–U17 (+ U14 biến thể đánh dấu sách nói) |
| U · Stats & Check-in | U18, U19 |
| U · Bookmarks & Devices | U20–U26 |
| U · Profile & Settings | U27, U28 + vài màn chế độ tối |
| **U · Audiobook** | U29–U32 + U01 minh hoạ Mini player lúc 07:35 |
| A · Admin | A01–A11 |

- **Thanh điều hướng + thanh mini chỉ vẽ trên U01, U02, U03, U07, U15, U16, U18, U19** (06-screens §1). Các màn khác: không thanh điều hướng, không thanh mini.
- Mọi chú thích của khung (caption) nằm **trong** khung `cell / …`; không để text rời ngoài khung bao.

### 4.2 Bố trí khung — **không bao giờ để khung chèn nhau**

- Mỗi trang có **một khung bao ngoài dùng Auto Layout** (Design System: dọc, khoảng cách 160; trang màn hình: ngang + wrap, khoảng cách 80 ngang / 120 dọc). Mọi board/khung màn hình nằm **bên trong** khung bao này → khi một board to ra, các board khác tự dịch, không chèn.
- Board của Design System dùng **Hug contents** cả hai chiều.
- Nếu không dùng Auto Layout bao ngoài: sau **mỗi** lần sửa, kiểm tra không có hai khung giao nhau, khoảng cách tối thiểu 160.
- Khung màn hình: **360 × 800**, tên `U01 · Trang chủ`, biến thể `U10 · Phiên đọc — Tạm dừng (vắng)`. Nội dung dài hơn 800: cắt như ảnh chụp thật (clip content).
- Mỗi khung màn hình chỉ dùng **instance** từ Design System; không detach. Cần biến thể mới → thêm vào Component Set.
- Màu/chữ chỉ dùng **Variables / Text Styles**; không có mã màu rời (trừ trong board Màu).

### 4.3 Dành cho người code (CodeX / Claude Code)

- Đọc Figma bằng Figma MCP (`get_design_context`, `get_screenshot`, `get_variable_defs`) theo tên frame `Uxx · …`.
- Output của Figma MCP là **tham chiếu**; code phải dùng token + widget trong `core/widgets/`, không chép số cứng.

---

## 5. Nội dung mẫu

**Toàn bộ dữ liệu mẫu nằm ở [`docs/spec/10-sample-data.md`](../spec/10-sample-data.md)** — 22 cuốn sách, trạng thái, số liệu, trích đoạn, phiên đọc, LibriVox, dữ liệu admin. Không tự bịa thêm sách/số liệu ngoài file đó.

Các con số phải nhất quán giữa mọi màn hình (trích):

| Chỗ dùng | Giá trị |
|---|---|
| Thời điểm | Tối thứ Tư 11/11/2026, `20:15` |
| Người dùng | Lan Chi · `lanchi@example.com` |
| Đang đọc (U10) | *Anh em nhà Karamazov* — đồng hồ **42:18**, từ **trang 298**. Mọi màn lúc 20:15 hiện **298/980** (phiên chưa lưu); **312** chỉ xuất hiện ở U11 khi nhập trang cuối |
| Thanh mini lúc 20:15 | **Mini session bar** (phiên đọc được ưu tiên hơn sách nói đang mở) |
| Khung minh hoạ Mini player | Sáng thứ Ba 10/11, `07:35` — xem 10-sample-data §4b |
| Hôm nay | **42 / 60 phút** → LED Ring **11/16** |
| Streak | **12 ngày** (dài nhất 21) |
| Năm 2026 | **12** cuốn đã đọc · **191 giờ** (172 đọc + 19 nghe) · **38 trang/giờ** · **6.535 trang** · sổ tay **142 mục** · sao 7 × 5★, 5 × 4★ |
| Thời gian theo ngày/tuần, lịch nhiệt | `10-sample-data.md §6b` (hôm nay: lớp "Đang chạy" 42 phút, ô lịch `heat-0` + viền) |
| Sách nói đang nghe | *Chiến tranh và hòa bình* — Chương 12 · **18:42** / 24:10 · **1.25×** |
| Thư viện | 22 cuốn: Đang đọc 3 · Muốn đọc 3 · Đã đọc 15 · Bỏ dở 1 |
| Tìm kiếm mẫu (U17) | `hanh phuc` → *Đêm trắng*, tô "**hạnh phúc**" |

**Trích đoạn:** chỉ dùng câu trong `10-sample-data.md §5` (tự dịch từ tác phẩm miền công cộng). Không dùng câu trích từ sách còn bản quyền (Murakami, Coelho, Harari, …).

### Giọng văn

- Động từ rõ: "Bắt đầu đọc", "Nghe tiếp", "Lưu phiên", "Đánh dấu", "Ghi bookmark", "Gửi yêu cầu". Thông báo dùng cùng động từ ("Đã lưu phiên đọc", "Đã đánh dấu tại Chương 12 · 18:42").
- Từ vựng cố định: **Bookmark**, **Góc đọc**, **Phiên đọc**, **Phiên nghe**, **Sổ tay**, **Trích đoạn**, **Ghi chú**, **Đánh dấu**, **Chương**, **Sách nói**, **Check-in**.
- Màn hình rỗng là lời mời: "Chưa có cuốn nào ở đây. Quét mã ISBN sau bìa sách để thêm nhanh."
- Lỗi nói rõ chuyện gì và cách sửa, không xin lỗi: "Mất kết nối. Đã giữ vị trí nghe." · "File sách nói chỉ có trên thiết bị đã thêm. Chọn lại file?"
- Một dòng meta tối đa 2 dấu `·`.

---

## 6. Chỉ dẫn cho từng màn hình đặc biệt

- **U01 Trang chủ:** "Chào buổi tối, Lan Chi". Hàng 2 thẻ: Streak (StreakBadge lớn + "12 ngày liên tiếp") và Hôm nay (vòng tiến độ 42/60 phút). Thẻ Góc đọc: nền `lamp-soft` khi có người, LED Ring small (11/16), "Góc đọc phòng ngủ" + pill Có người + "Đèn đang bật". Carousel Đang đọc: *Anh em nhà Karamazov* (ruy băng), *Sapiens* (ruy băng), *Chiến tranh và hòa bình* (huy hiệu tai nghe, nút "Nghe tiếp"). QuoteCard: "Trên hết, đừng tự dối lòng mình." — *Anh em nhà Karamazov*.
- **U07 biến thể sách nói:** bìa L có huy hiệu tai nghe; ProgressBar "11% · còn 54 giờ 20 phút"; nút Primary "Nghe tiếp"; SourceNote LibriVox; tab **Chương** (TrackRow) thay cho tab Phiên đọc là tab thứ ba.
- **U09 sheet chạm bookmark:** sheet ~60% chiều cao, nền sau tối 40%. `nfc` + "Đã nhận bookmark". BookCover M có ruy băng. "Trang 298/980 · lần đọc trước: hôm qua". Nút "Bắt đầu đọc" có vòng đếm ngược 3 giây.
- **U10 Phiên đọc (điểm nhấn):** nền `night`. Trên: `expand_more` + "Góc đọc phòng ngủ" + DeviceStatusPill. Giữa: LED Ring large (11/16), `timer` "42:18", "Hôm nay 42/60 phút". Dưới: BookCover S + *Anh em nhà Karamazov* + "Bắt đầu từ trang 298". Hàng IconButton Night: Chụp trích đoạn · Ghi chú · Độ sáng. Cuối: Night outline "Tạm dừng" + Lamp "Kết thúc". 3 trạng thái: Đang đọc · Tạm dừng — bạn đã rời góc đọc · Góc đọc offline ("Đang đếm giờ thủ công").
- **U14 biến thể đánh dấu sách nói:** bottom sheet trên U30. Dòng mốc: AudioRefChip "Chương 12 · 18:42" + nút "Nghe lại 10 giây". Segmented Trích đoạn/Ghi chú. TextField multiline "Câu bạn nghe được" (placeholder "Gõ lại câu bạn vừa nghe — có thể bỏ trống"), "Cảm nghĩ". Nút Primary "Lưu đánh dấu".
- **U15 Sổ tay:** 3 mục đầu theo `10-sample-data §5` (mới nhất trước): trích đoạn tr. 54 → ghi chú tr. 287 → đánh dấu nhanh sách nói (AudioRefChip + "Đánh dấu tại Chương 12 · 18:42"). Meta mỗi thẻ có ngày ("Hôm nay", "Hôm qua", hoặc `dd/mm/yyyy`).
- **U17 Tìm kiếm:** truy vấn `hanh phuc` → 1 kết quả *Đêm trắng*, nội dung trích đoạn dùng `quote-italic`, chỉ tô Highlight đúng phần khớp "**hạnh phúc**" (không tô dấu câu). Dữ liệu mẫu không có entry sách nói nào khớp `hanh phuc`, nên AudioRefChip chỉ cần thể hiện ở U15.
- **U18 Thống kê:** khoảng cách khối 24; mỗi biểu đồ trong Card có tiêu đề + Segmented. Biểu đồ thời gian là cột chồng Đọc/Nghe/Thủ công có chú thích.
- **U29 Khám phá sách nói:** Top bar "Sách nói" + `arrow_back`. Search bar "Tìm theo tên hoặc tác giả (tiếng Anh)". Segmented Tên / Tác giả. Khi chưa tìm: tiêu đề "Gợi ý từ tủ sách của bạn" + 7 LibrivoxResultRow (10-sample-data §7); *War and Peace* và *Wuthering Heights* đã có trong thư viện → thay nút `add` bằng nhãn `caption ink-2` "Đã có trong thư viện". Cuối danh sách: SourceNote LibriVox. Sheet chi tiết: BookCover L, tên, tác giả, "English · 9 giờ · 12 chương", 3 TrackRow đầu, nút Primary "Thêm vào thư viện".
- **U30 Trình phát (anh em với U10):** nền `night`. Trên: `expand_more` + "Đang nghe" `label night-ink-2` + `more_vert`. Giữa trên: BookCover L (có bóng nổi nhẹ trên nền đêm). Dưới bìa: *Chiến tranh và hòa bình* (`book-title`, `night-ink`) + "Book One: Chapter XII" (`body-sm night-ink-2`) + `graphic_eq` `lamp`. Seek bar 18:42 / 24:10. Player controls. Player actions (1.25× · Hẹn giờ · Chương · Đánh dấu). Không dùng LED Ring. Trạng thái: Đang phát · Tạm dừng · Đang tải (nút Phát thành vòng xoay `lamp`) · Lỗi mạng (banner `danger-soft` trên seek bar) · File không có trên máy này (bìa mờ + EmptyState trên nền đêm + nút "Chọn lại file").
- **U31 sheet Chương & hẹn giờ:** Segmented Chương / Hẹn giờ. Chương: TrackRow (Chương 11 ✓, Chương 12 đang nghe, …). Hẹn giờ: danh sách lựa chọn radio (Tắt · 15 · 30 · 45 · 60 phút · Hết chương này).
- **U32 Thêm sách nói từ máy:** bước 1 nút lớn "Chọn file âm thanh" (`library_music`) + gợi ý định dạng; bước 2 danh sách TrackRow có `drag_indicator` và nút sửa tên; bước 3 TextField tên/tác giả + chip thể loại; nút Primary "Lưu sách nói". Trạng thái đang copy: ProgressBar "Đang sao chép 2/5 file".
- **Admin (A01–A11):** mật độ cao hơn (dòng 64). Top bar có chip "Quản trị" `primary-soft`. A03 có khối `lock` + "Admin không xem được sách, sổ tay và phiên đọc của người dùng."

---

## 7. Vai trò của Claude Chat trong dự án

1. **Thiết kế mockup** trên Figma theo file này, theo thứ tự trang ở [07-roadmap.md §2](../spec/07-roadmap.md#2-kế-hoạch-theo-sprint).
2. **Tư vấn thiết kế/kiến trúc chính:** khi thấy spec có vấn đề (UX, kiến trúc, dữ liệu), đề xuất bằng định dạng:
   ```
   ĐỀ XUẤT SỬA SPEC
   File: docs/spec/xx-....md · Mục: §n
   Hiện tại: ...
   Đề xuất: ...
   Lý do: ...
   Ảnh hưởng: (module/màn hình/người phụ trách bị ảnh hưởng)
   ```
   Trưởng nhóm duyệt → Claude Code cập nhật `docs/`.
3. Không tự ý đổi quy tắc trong Figma mà chưa có dòng tương ứng ở §9.

### Tự kiểm trước khi giao mỗi trang

- [ ] Không có hai khung/board chèn nhau (§4.2).
- [ ] Chỉ dùng Variables / Text Styles / instance; không màu rời, không detach.
- [ ] Mọi chữ tiếng Việt đúng dấu; câu nhiều dòng xuống dòng đúng.
- [ ] Mỗi màn tối đa một nút Primary/Lamp; vùng chạm ≥ 48.
- [ ] Chữ cần đọc đạt ≥ 4.5:1 (không dùng `ink-3`).
- [ ] Không IN HOA nhãn, không emoji, không gradient trang trí.
- [ ] Số liệu, tên sách, trích đoạn khớp `10-sample-data.md`.
- [ ] Đủ trạng thái bắt buộc ở `06-screens.md §5`.

---

## 8. Phụ lục — dựng bằng HTML (chỉ khi cần)

Nếu cần bản HTML (ví dụ để import bằng html.to.design): mỗi file tự chứa khối token §2.1 + CSS + Google Fonts (`Be Vietnam Pro` 300–700, `Literata` 400/600/italic, `Material Symbols Rounded`); HTML/CSS tĩnh, không JS; biểu đồ/ruy băng/LED bằng SVG inline; khung `.screen` 360×800 `overflow:hidden`; không `backdrop-filter`, `clip-path` phức tạp, `mix-blend-mode`.

---

## 9. Nhật ký thay đổi

| Ngày | Thay đổi | Lý do |
|---|---|---|
| 15/11/2026 | Biểu tượng Figma dạng ligature; FILL 1 = Material Icons Round; Flutter dùng `material_symbols_icons` | Figma không chỉnh trục FILL |
| 15/11/2026 | BookCover S chỉ chữ cái đầu | Tên đầy đủ < 12px |
| 15/11/2026 | Thêm `book-title-sm` | Thanh mini cần |
| 15/11/2026 | DeviceStatusPill có nền (`surface-2` / `night-2`) | Đọc được trên cả hai nền |
| 15/11/2026 | Token `heat/0…4` theo Figma; thêm `led-off` | Khớp Figma Variables |
| 15/11/2026 | Placeholder `ink-2` thay `ink-3` | WCAG 1.4.3 áp dụng cho placeholder |
| 15/11/2026 | Tách `quote-italic` / `quote` | Quy định chỗ dùng |
| 15/11/2026 | LED Ring mini 32/3 | Cỡ cũ trông như biểu tượng đang tải |
| 15/11/2026 | Component Rating (sao `primary`) | Giữ `lamp` cho việc đang đọc; tương phản |
| 15/11/2026 | Button Lamp + Night outline; Pressed là lớp phủ | U10 cần; sửa lỗi Pressed tô đen |
| 18/11/2026 | **Sách nói:** thêm `timecode`, Mini player, Seek bar, Player controls/actions, TrackRow, AudioRefChip, LibrivoxResultRow, SourceNote, huy hiệu tai nghe trên BookCover, nút Đọc biến thể sách nói, cột chồng Đọc/Nghe/Thủ công, trang **U · Audiobook**, biểu tượng mới | Tính năng sách nói (D16) |
| 18/11/2026 | Dữ liệu mẫu chuyển sang `10-sample-data.md` (22 cuốn); bỏ Truyện Kiều/Lão Hạc; "Hôm nay" đổi 24/30 → **42/60**, LED 11/16; năm 2026 đọc 12 cuốn (trước: 17) | D20; số liệu cũ tự mâu thuẫn (phiên 42 phút > 30 phút hôm nay) |
| 18/11/2026 | Quy tắc §4.2: Auto Layout bao ngoài, cấm khung chèn nhau | Board Design System đang chèn nhau |
| 18/11/2026 | Tua lùi 10 giây (`replay_10`) thay 15 giây | Material Symbols không có `replay_15` |
| 18/11/2026 | Mockup chính thức trên Figma; HTML chuyển thành phụ lục §8 | D14 |
| 18/11/2026 | Thứ tự ưu tiên nút Đọc / thanh mini: phiên đọc > sách nói đang mở; thanh mini chỉ ở màn có thanh điều hướng; khung minh hoạ Mini player chỉ ở Home & Library và Audiobook, theo thời điểm 07:35 10/11 | Đề xuất của Claude Chat; dữ liệu 20:15 có cả hai |
| 18/11/2026 | BookCover XS 32×48 (chỉ Mini player); hình 40/28 nhưng vùng chạm 48 | Đề xuất của Claude Chat |
| 18/11/2026 | Bìa không ngắt giữa từ; `refresh` cho "Thử lại"; U30 dùng `book-title` 16; thêm 15 biểu tượng đã có trong Figma | Rà Figma 18/11 |
| 18/11/2026 | Karamazov hiện 298/980 ở mọi màn lúc 20:15 (312 chỉ ở U11) | Bảng sách ghi 312 gây lệch U02 với U01/U07 |
| 18/11/2026 | Bìa M/L: thu chữ tới 10, không vừa thì chỉ chữ cái đầu, không cắt "…"; XS dùng thêm cho dòng nhắc sách ở U14/U16/U17; thêm `search_off`, `photo_library` | Đề xuất của Claude Chat ("Karama…"); rà trang Notebook & Search |
| 18/11/2026 | Năm 2026 = 191 giờ (172 đọc + 19 nghe); thêm §6b thời gian theo ngày/tuần + lịch nhiệt; lớp "Đang chạy" (STAT-10); sao theo năm 7/5 | Đề xuất của Claude Chat: 67 giờ đọc ↔ 97 trang/giờ mâu thuẫn với 38 |
| 18/11/2026 | Thêm Switch, Checkbox (`check_box` / `check_box_outline_blank`); radio chỉ cho chọn một; chữ trên ô heat luôn `ink`; XS dùng thêm ở sheet U19 | Đề xuất của Claude Chat (U13, U23, U26, U28 cần) |
| 18/11/2026 | Bookmark/đơn RD-0009/góc đọc có số liệu đầy đủ (10-sample-data §4); độ sáng hiện % (180 → 71%) | Đề xuất của Claude Chat |
| 18/11/2026 | Dữ liệu Admin đầy đủ (ngày tạo tài khoản, biểu đồ A01, 6 đơn, RD-0012, kho, 9 bản ghi danh mục) ở 10-sample-data §8; Top app bar có biến thể Admin / Admin sub | Đề xuất của Claude Chat; sửa Lan Chi tạo 01/03/2025, Algorithms nguồn Google Books, Đức Huy 8 ngày |
| 18/11/2026 | Thêm `lock_open` cho lời nhắc mở khoá màn hình; nút Google ở mockup chỉ có chữ | Đề xuất của Claude Chat: dùng `lock` cho ý "hãy mở khoá" là ngược nghĩa |
| 18/11/2026 | U28: "Tạm dừng sau" là lối tắt sang U26 (giá trị thuộc góc đọc); cài đặt của Lan Chi và phiên bản 1.0.0 ở 10-sample-data §4 | Đề xuất của Claude Chat: tránh lưu `awayTimeoutSec` hai nơi |
| 18/11/2026 | Slider có thuộc tính `Giá trị` (77% / 71%) trong Figma | Instance không cho đổi kích thước lớp con; giữ quy tắc không detach |
| 18/11/2026 | U15 sắp theo ngày tạo (tr. 54 → tr. 287 → đánh dấu Chương 12); U17 bỏ yêu cầu kết quả sách nói | Dữ liệu mẫu thêm ngày tạo; không entry sách nói nào khớp `hanh phuc` |
| 19/11/2026 | Đối chiếu Flutter U01/U10–U12, U20/U21/U24/A07–A09 và U13–U17 ở 360 × 800 | [Ảnh và APK các lượt build](../spec/07-roadmap.md#nhật-ký-build-flutter--19112026) |

## Lượt triển khai U02–U08 — 19/11/2026

- U02 có lọc định dạng/thể loại, đổi lưới/danh sách, sắp cập nhật gần nhất và mở danh sách tác giả. Kính lúp mở U17.
- U03 và U07 nằm trong nhánh Thư viện để giữ thanh điều hướng và mini session khi có phiên đọc.
- U04 có lựa chọn ISBN, tìm tên, nhập tay và sheet LibriVox/file từ máy. U05 dùng khung SVG từ Figma trên camera và giữ luồng nhập ISBN tay.
- U06 dùng form tạo và sửa thông tin sách. Mở sửa từ menu U07. Các trường tiến độ, đánh giá và ngày hoàn thành tiếp tục được xử lý ở luồng chuyên biệt.
- U07 hiển thị thông tin, tiến độ, số liệu tính từ phiên đọc, liên kết bookmark và tab sổ tay/phiên/chương. Số liệu thay đổi theo dữ liệu tài khoản.
- U08 có đánh giá, cảm nghĩ, ngày hoàn thành, Lưu và Bỏ qua. Gợi ý chuyển bookmark xuất hiện sau khi lưu đối với sách có bookmark.

Kiểm tra đạt 17 test app và 11 lượt dựng ảnh 360 × 800. Hai test bổ sung kiểm tra sửa thông tin giữ tiến độ/đánh giá/ngày hoàn thành, từ chối số trang vượt giới hạn và ISBN trùng. Firestore Emulator đạt sáu ca cho cập nhật trang, sửa metadata và từ chối truy cập từ tài khoản khác.

Ảnh trước dùng fixture thư viện giản lược. Ảnh sau đã bổ sung đủ 22 đầu sách, 19 tác giả và 12 sách hoàn thành năm 2026 theo spec. Lịch sử phiên và chương sách nói vẫn là dữ liệu mô phỏng. Màu bìa dự phòng có thể khác các bìa mẫu Figma. U05 trong widget test hiển thị trạng thái camera giả lập. Quét ISBN, quyền camera và tra cứu qua mạng trên Android thật cần kiểm tra tích hợp.

- [Ảnh Figma · trước · sau U02–U08](../../Readora_firmware/app/build/books-review/Readora-Figma-U02-U08.zip)
- [APK debug cho Android Emulator](../../Readora_firmware/app/build/readora-figma-u02-u08-debug.apk)

