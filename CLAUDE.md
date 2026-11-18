# Readora — hướng dẫn cho Claude Code

Personal reading-diary Android app (Flutter + Firebase Spark) for paper books and audiobooks, with an IoT reading corner (ESP32 + LD2410C + WS2812B via MQTT) and NFC bookmarks. University course project, team of 4, deadline **14/12/2026**.

## Vai trò của Claude Code trong dự án

- **Duy trì spec** trong `docs/` (nguồn sự thật về quy tắc). Nhận "ĐỀ XUẤT SỬA SPEC" từ Claude Chat / thành viên → cập nhật đúng file, giữ mọi file nhất quán (số liệu, mã yêu cầu, tên field, anchor link).
- **Rà Figma** qua Figma MCP (`.mcp.json`) so với `docs/mockup/MOCKUP-SPEC.md` và `docs/spec/10-sample-data.md`; viết feedback cho Claude Chat.
- **Rà code/PR** so với spec. Việc viết code chính do CodeX đảm nhận (đọc `AGENTS.md`).

## Đọc trước khi làm bất cứ việc gì

1. `docs/SPEC.md` — tổng quan, quyết định D1–D21, phân công, bản đồ tài liệu.
2. Spec chi tiết trong `docs/spec/` (01 features · 02 architecture · 03 data model · 04 IoT · 05 NFC · 06 screens · 07 roadmap · 08 audiobook · 09 module contracts · 10 sample data · 11 team assignments).
3. Giao diện → `docs/mockup/MOCKUP-SPEC.md` + Figma file `n7yvB3b9aKqX64p5fFQVZN`.

## Luật bất biến

- Chỉ Android. Chỉ Firebase **Auth + Firestore** (gói Spark): **không** Cloud Functions, **không** Cloud Storage.
- Code/comment/commit tiếng Anh; chuỗi UI tiếng Việt trong `AppStrings`.
- Feature-first + Riverpod (không codegen) theo `02-architecture.md`; interface theo `09-module-contracts.md`.
- Màu/chữ/khoảng cách chỉ từ theme tokens (khớp MOCKUP-SPEC).
- Đổi field Firestore → cập nhật `03-data-model.md`, `firebase/firestore.rules`, index, model Dart cùng lúc.
- Admin không bao giờ đọc `users/{uid}/books|entries|sessions|checkins` của người khác.
- App chạy được khi không có phần cứng IoT. Sách nói **không** gắn với IoT.
- Commit kèm mã yêu cầu, ví dụ `feat(sessions): auto-pause on away [SES-04]`.
- Không commit bí mật: `app/env/*.json` (trừ `*.example.json`), `firmware/include/secrets.h`.
- Dữ liệu mẫu chỉ lấy từ `10-sample-data.md`; trích đoạn chỉ tự dịch từ tác phẩm miền công cộng.

## Skill thiết kế có sẵn

`.claude/skills/frontend-design` (Anthropic) và `.claude/skills/ui-ux-pro-max` (stack `flutter`; script: `python .claude/skills/ui-ux-pro-max/scripts/search.py "<query>" --stack flutter`). MOCKUP-SPEC thắng khi mâu thuẫn.
