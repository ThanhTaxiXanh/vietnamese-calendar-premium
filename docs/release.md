# Phát hành, ký ứng dụng và CI

## Workflow

| Tệp | Kích hoạt | Nội dung |
| --- | --- | --- |
| `ci.yml` | push/PR `main` | `flutter analyze`, `flutter test`, kiểm thử backend |
| `flutter-test.yml` | thay đổi `lib/test/assets/pubspec` | `flutter test --coverage`, tóm tắt độ phủ, tải `lcov.info` |
| `android-build.yml` | push/PR/tag | Dựng APK + AAB release, tải artifact |
| `ios-build.yml` | push/PR/tag trên runner `macos-latest` | `pod install`, `flutter build ios --release --no-codesign`, gói `Runner.app` |
| `backend-test.yml` | thay đổi `backend/**` | `node --check`, kiểm tra TOML, chạy migration trên SQLite, `node --test` |
| `release.yml` | tag `v*` hoặc thủ công | Dựng APK/AAB, dựng iOS không ký, tạo GitHub Release đính kèm APK/AAB |
| `security-audit.yml` | push/PR, hằng tuần | OSV scan `pubspec.lock`, kiểm tra khóa bí mật bị commit, `npm audit` nếu có lockfile |

Tất cả workflow chỉ đọc `secrets.*`; không có khóa bí mật nào nằm trong repo. iOS chỉ dựng trên runner macOS; không thể dựng IPA trên Linux.

## Ký Android (tùy chọn nhưng khuyến nghị cho bản phát hành)

Tạo khóa:

```bash
keytool -genkeypair -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 \
  -validity 10000 -alias upload
base64 -w0 upload-keystore.jks > upload-keystore.b64
```

Thêm 4 **GitHub Actions secrets** (Settings → Secrets and variables → Actions):

| Secret | Giá trị |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | nội dung `upload-keystore.b64` |
| `ANDROID_KEYSTORE_PASSWORD` | mật khẩu kho khóa |
| `ANDROID_KEY_ALIAS` | `upload` |
| `ANDROID_KEY_PASSWORD` | mật khẩu khóa |

Workflow ghi `android/key.properties` và `android/app/upload-keystore.jks` tạm thời rồi xóa sau khi dựng. Nếu chưa có secrets, bản dựng dùng khóa debug và workflow in cảnh báo — **không dùng để phát hành lên Google Play**.

Cấu hình trong `android/app/build.gradle.kts`: đọc `key.properties` nếu tồn tại. Tính năng thu gọn mã R8 (`isMinifyEnabled`, `isShrinkResources`) được **tắt có chủ đích** để tránh lỗi reflection của plugin trong bản release; APK vẫn được nén và ký bình thường.

## Ký iOS

Workflow hiện chỉ dựng bản **không ký** (`--no-codesign`) và đóng gói `Runner.app` để kiểm tra biên dịch. Để có IPA ký phát hành cần:

- Tài khoản Apple Developer, chứng chỉ phân phối, provisioning profile.
- Thêm secrets (ví dụ `IOS_CERTIFICATE_P12`, `IOS_CERTIFICATE_PASSWORD`, `IOS_PROVISIONING_PROFILE`) và bước `xcodebuild -exportArchive` hoặc công cụ như fastlane. Phần này chưa được tự động hóa trong repo.

Bundle ID: `vn.lichviet.vietnameseCalendarPremium`; Android `applicationId`: `vn.lichviet.vietnamese_calendar_premium`.

## Quy trình phát hành

1. Cập nhật `version:` trong `pubspec.yaml` và `CHANGELOG.md`.
2. Chạy cục bộ: `flutter analyze && flutter test` và `node --test backend/tests/worker.test.mjs`.
3. Gắn thẻ: `git tag v1.0.0 && git push origin v1.0.0`.
4. Theo dõi tab Actions; tải APK/AAB từ GitHub Release.

## Kiểm chứng tại môi trường phát triển hiện tại

- `flutter analyze`: đạt.
- `flutter test`: 93/93 đạt (chạy cục bộ).
- Backend: 12/12 đạt (Node 24).
- **Chưa dựng APK/AAB/IPA cục bộ** vì môi trường không có Android SDK/JDK/Xcode; kết quả dựng thực tế nằm ở các lần chạy GitHub Actions.
