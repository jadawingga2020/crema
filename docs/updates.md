# In-app updates (อัปเดตผ่านอินเทอร์เน็ต)

Crema ตรวจสอบเวอร์ชันใหม่จาก GitHub Releases ของ repo
`jadawingga2020/crema` โดยตรง และอัปเดตแอปได้โดยไม่ต้องดาวน์โหลดไฟล์จาก
browser เอง

## ทำงานอย่างไร

- ตอนเปิดแอป (cold launch) Crema เรียก
  `https://api.github.com/repos/jadawingga2020/crema/releases/latest`
  แบบเงียบทันทีโดยไม่ติดแคช (`ignoreCache: true`) และเช็กซ้ำเมื่อกลับเข้าแอปจากเบื้องหลัง
  (แคชไว้ 5 นาทีต่อครั้ง) รวมถึงกดตรวจเองได้ที่
  **Settings → Updates → Check for updates**
- เมื่อพบเวอร์ชันใหม่ (และไม่ได้กำลังชง/ชั่งสูตรอยู่) จะเด้งป็อปอัปพร้อม **รายละเอียดการปรับปรุง (What's New)** ที่ดึงจาก Release Notes บน GitHub ให้อ่านก่อนกดอัปเดต
- เปรียบเทียบเวอร์ชันจาก `version+build` ใน `app/pubspec.yaml` กับ release:
  - ใช้เลข build จาก tag (`v25` → build `25`) หรือชื่อไฟล์ APK
    (`Crema-v25.apk`) ก่อน
  - ถ้าไม่มีเลข build จะเทียบ semantic version (`1.23.0` > `1.22.0`) แทน
- ถ้ามีเวอร์ชันใหม่ จะแสดง dialog ให้เลือก **Later** หรืออัปเดต
  (กด Later แล้วจะไม่เด้งซ้ำสำหรับเวอร์ชันนั้น แต่ยังกดอัปเดตเองได้ใน Settings)

### Android

1. ดาวน์โหลด APK จาก asset ของ release ล่าสุดภายในแอป
   (เลือกไฟล์ `universal` ถ้ามี, ไม่งั้นเลือก `arm64` หรือไฟล์ `.apk` แรก)
2. ตรวจ SHA-256 กับ `digest` ของ GitHub release asset อย่างเข้มงวด
   ก่อนนำไปติดตั้ง (ปฏิเสธไฟล์หากไม่มี checksum หรือค่าไม่ตรง)
3. เปิดตัวติดตั้งของ Android ผ่าน `FileProvider` + `METHOD_CHANNEL`
   (`com.thanawutwongkongkeaw.crema/updater`) เพื่อให้ผู้ใช้กดยืนยันติดตั้ง
4. ครั้งแรก Android จะขออนุญาต **Install unknown apps** ให้ Crema
   (Settings → Apps → Crema → Install unknown apps) จากนั้นกลับมากด
   **Install update** อีกครั้ง

แอปไม่ติดตั้งแบบเงียบ — ต้องมีการยืนยันในหน้าตัวติดตั้งของ Android เสมอ
และ Android จะตรวจลายเซ็นของ APK ใหม่ให้ตรงกับแอปที่ติดตั้งอยู่

### iOS

iOS ไม่อนุญาตให้แอปติดตั้งไฟล์ IPA เอง (โดยเฉพาะ IPA ที่ไม่ได้เซ็นผ่าน
App Store/TestFlight/Enterprise) ดังนั้นบน iPhone Crema จะ:

- แจ้งว่ามีเวอร์ชันใหม่
- เปิดหน้า GitHub Release ให้ดาวน์โหลด IPA ใหม่ แล้วติดตั้งด้วย Sideloadly
  (หรือ TestFlight / App Store ถ้าเผยแพร่ผ่านช่องทางนั้น)

> **สำคัญสำหรับครั้งแรก:** build v24 ที่สมาชิกติดตั้งอยู่ตอนนี้ยังไม่มีโค้ด
> ตรวจอัปเดตในแอป ดังนั้นสมาชิกต้องดาวน์โหลด **v25** ไปติดตั้งเองหนึ่งครั้ง
> ก่อน (ทับ v24 ได้เลย ข้อมูลไม่หาย) หลังจากมี v25 แล้ว การอัปเดตเป็น v26,
> v27, ... จะทำผ่านในแอปได้อัตโนมัติ

## วิธีออกรีลีสใหม่ (เช่น v25)

1. แก้ `app/pubspec.yaml`:
   ```yaml
   version: 1.23.0+25
   ```
   แก้ค่าสำรองเวอร์ชัน/build ใน `app/lib/main.dart` และ test
   ที่ตรวจข้อความเวอร์ชัน (`app/test/profiling_ui_test.dart`) — หน้า Settings
   อ่านเวอร์ชันจาก package โดยตรงแล้ว
   — **ต้องเพิ่มเลข build หลัง `+` ทุกครั้ง** ไม่อย่างนั้นแอปจะเข้าใจว่า
   ยังเป็นเวอร์ชันเดิมและแจ้งอัปเดตซ้ำไม่จบ
2. Build:
   ```bash
   cd app
   flutter analyze
   flutter test
   flutter build apk --release
   ```
3. สร้าง GitHub Release:
   - tag เป็นเลข build เช่น `v25` (หรือใส่ `v25` ในชื่อไฟล์/ชื่อ release)
   - อัปโหลด APK เป็น asset ชื่อ `Crema-v25.apk` (ห้ามเป็น draft;
     ต้อง publish แล้ว)
   - GitHub จะคำนวณ `digest` SHA-256 ของ asset ให้อัตโนมัติ ซึ่งแอปจะใช้
     ตรวจก่อนติดตั้ง
4. คัดลอกไฟล์ไปเก็บไว้ที่ `D:\Crema\Crema-v25.apk` และอัปเดต
   `docs/releases.md` / `README.md` ตามเดิม

## ข้อควรระวังเรื่องลายเซ็น (สำคัญมาก)

Android จะติดตั้งทับแอปเดิมได้เฉพาะเมื่อ APK ใหม่เซ็นด้วย keystore
**ตัวเดียวกับที่ใช้เซ็นแอปที่ติดตั้งอยู่** เท่านั้น

- ปัจจุบัน `android/app/build.gradle.kts` ใช้ `signingConfigs.debug`
  สำหรับ release build (ค่าเริ่มต้นของโปรเจกต์นี้)
- ตรวจแล้วว่า `Crema-v24.apk` และ release build ที่สร้างจากเครื่องนี้
  ใช้ใบรับรองเดียวกัน (`CN=Android Debug`,
  SHA-256 `674c0603db079234231c88a410b01a6d0919589ca5e0d7b9d50ee268d6ddd2a0`)
  ดังนั้น build จากเครื่องเดิมจะอัปเดตทับ v24 ได้
- ถ้า build บนเครื่องอื่น/CI ที่ใช้ debug keystore คนละตัว ผู้ใช้จะเจอ
  "App not installed" และต้องถอนแอปเดิม (ประวัติช็อตจะหาย)
  → ควรย้ายไปใช้ release keystore ถาวรก่อนแจกจ่ายจริง และต้องทำการ
  ติดตั้งใหม่แบบ manual หนึ่งครั้งตอนเปลี่ยนลายเซ็น
- **อย่าเปลี่ยน keystore** หลังเริ่มใช้ in-app update แล้ว

## ข้อจำกัด

- ต้องมีอินเทอร์เน็ตเพื่อเช็ก/ดาวน์โหลด; GitHub API แบบไม่ล็อกอินมี limit
  ประมาณ 60 requests/ชั่วโมงต่อ IP (แอปจึงแคชการเช็กอัตโนมัติขณะกลับเข้าแอป 5 นาที
  ส่วนการเปิดแอปใหม่และการเช็กแบบ manual จะข้ามแคช)
- ต้องมี asset `.apk` ใน release (ถ้าไม่มี จะเปิดหน้า Release ให้แทน)
- การติดตั้งต้องให้ผู้ใช้ยืนยันในตัวติดตั้งของ Android
- iOS ต้องติดตั้งผ่าน Sideloadly/TestFlight/App Store เหมือนเดิม

## ไฟล์ที่เกี่ยวข้อง

- `app/lib/services/app_update.dart` — เรียก GitHub API, เลือก asset,
  ดาวน์โหลด, ตรวจ SHA-256, bridge ไปยัง platform
- `app/lib/state/update_controller.dart` — สถานะการตรวจ/ดาวน์โหลด/ติดตั้ง
- `app/lib/widgets/update_dialog.dart` — dialog แจ้งอัปเดต
- `app/lib/screens/settings_screen.dart` — การ์ด **Settings → Updates**
- `app/android/app/src/main/kotlin/com/thanawutwongkongkeaw/crema/MainActivity.kt`
  — method channel สำหรับติดตั้ง APK
- `app/android/app/src/main/res/xml/file_paths.xml`,
  `AndroidManifest.xml` — FileProvider และสิทธิ์ `INTERNET` /
  `REQUEST_INSTALL_PACKAGES`
- `app/test/app_update_test.dart` — ชุดทดสอบระบบอัปเดต
