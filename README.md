# CREMA ☕ — Precision Espresso Companion

**แอปจับเวลาและวิเคราะห์การสกัด Espresso ที่ทำงานร่วมกับ Bluetooth Scale แบบเรียลไทม์**

![Version](https://img.shields.io/badge/version-1.31.0%20v33-C87941)
![Platform](https://img.shields.io/badge/platform-Android%20%7C%20iOS-1F1B18)
![Flutter](https://img.shields.io/badge/Flutter-3.50.3-02569B?logo=flutter&logoColor=white)

CREMA เกิดจากความอยากสร้างเครื่องมือช่วยจับเวลา Espresso สำหรับเพื่อน ๆ ที่เปิดร้านกาแฟ และคนที่ชอบชงกาแฟเองที่บ้าน เป้าหมายคือทำให้การชง Espresso มีข้อมูลที่วัดผลได้จริง ไม่ต้องอาศัยแค่การคาดเดาจากเวลาและสายตา

---

## ดาวน์โหลด

| แพลตฟอร์ม | ไฟล์ | เวอร์ชัน | หมายเหตุ |
| --- | --- | --- | --- |
| **Android 7.0+** | [**Crema-v33.apk**](https://github.com/jadawingga2020/crema/releases/latest) | 1.31.0 (v33) | ~56.7 MB ติดตั้งได้ทันที |
| **iOS 15.0+** | build เอง (IPA unsigned) | 1.31.0 (v33) | ดู [docs/ios-build.md](docs/ios-build.md) |

> ดาวน์โหลดเวอร์ชันล่าสุดได้ที่หน้า **[Releases](https://github.com/jadawingga2020/crema/releases/latest)**

> **สำคัญมาก (อัปเดตบน Android):** ตั้งแต่ **v33** เป็นต้นไป แอปย้ายไปใช้ **Release Keystore ถาวร (4096-bit RSA)** และเปิด **R8 minify/shrink** — ผู้ที่ใช้ **v32 ลงไป** ต้อง **ถอนติดตั้งแอปเดิมก่อนติดตั้ง v33 หนึ่งครั้ง** (ประวัติเดิมในเครื่องจะไม่ย้ายมา) หลังจากติดตั้ง v33 แล้ว เวอร์ชัน v34 ขึ้นไปจะอัปเดตทับผ่านในแอปได้ตลอดไปครับ

> **เปลี่ยน Bundle ID ใน v22:** จาก `com.brewlabs.crema` เป็น `com.thanawutwongkongkeaw.crema` — หากเคยติดตั้ง v21 ไว้ ให้ถอนแอปเดิมก่อนติดตั้ง v22 ขึ้นไป เพราะระบบจะมองเป็นคนละแอป และประวัติช็อตเดิมจะไม่ย้ายมา

### ติดตั้งบน Android

1. ดาวน์โหลดไฟล์ `Crema-v33.apk` จากหน้า Releases
2. *(เฉพาะคนที่ยังใช้ v32 ลงไป)* ถอนติดตั้งแอป CREMA เวอร์ชันเดิมก่อน 1 ครั้ง (เปลี่ยนเป็น Release Keystore ถาวรตั้งแต่ v33) · *(ตั้งแต่ v33 ขึ้นไปติดตั้งทับผ่านในแอปได้เลย)*
3. เปิดไฟล์ที่ดาวน์โหลด แล้วกด **Install**
4. ถ้าเครื่องถาม ให้อนุญาต **Install unknown apps** สำหรับแอปที่ใช้เปิดไฟล์ (เช่น Chrome หรือ Files)
5. เปิดแอป CREMA แล้วอนุญาตสิทธิ์ **Bluetooth** (และ **Location** สำหรับ Android 11 ลงมา)

### ติดตั้งบน iPhone

CREMA ทำงานบน iOS ได้ แต่ไฟล์ IPA ต้อง build เอง เนื่องจาก repo นี้ไม่ได้แจก IPA ที่เซ็นชื่อแล้ว:

- build ผ่าน **Codemagic** workflow `ios-unsigned` (ไม่ต้องมี Apple Developer account)
- ติดตั้งด้วย **Sideloadly** ผ่านสาย USB
- Apple ID ฟรี: แอปจะหมดอายุใน **7 วัน** แล้วต้องติดตั้งใหม่
- ครั้งแรกต้องเปิด **Developer Mode**: Settings → Privacy & Security → Developer Mode → เปิด แล้วรีสตาร์ทเครื่อง

ขั้นตอนละเอียดอยู่ใน [docs/ios-build.md](docs/ios-build.md)

---

## ฟีเจอร์หลัก

| ฟีเจอร์ | รายละเอียด |
| --- | --- |
| **Bluetooth Scale** | เชื่อมต่อตาชั่ง BLE (Icomon-compatible) รับค่าน้ำหนักแบบเรียลไทม์ พร้อมโหมด Demo สำหรับลองใช้โดยไม่ต้องมีตาชั่ง |
| **Recipe Scale Mode** | โหมดชั่งสูตรเครื่องดื่มที่ผู้ใช้สร้างเอง (ไม่มีสูตรสำเร็จรูปและไม่บังคับค่า Tolerance) ตั้งเป้าหมาย/ค่าต่ำกว่า/ค่าเกินเอง ชั่งต่อเนื่องแบบไม่กด TARE ระหว่างส่วนผสม ตรวจจับน้ำหนักนิ่ง แจ้งเตือนด้วยเสียงไทย/อังกฤษเฉพาะตอนหลุดช่วงที่กำหนด และเก็บประวัติแยกจากสูตรต้นฉบับ |
| **Auto Start / Stop** | ตรวจจับการเริ่มไหลของกาแฟเพื่อเริ่มจับเวลาอัตโนมัติ และหยุดช็อตเมื่อถึงเป้าหมายหรือการไหลจบ |
| **Keep Screen Awake** | หน้าจอสว่างตลอดขณะใช้งานแอป ไม่มืดหรือล็อกหน้าจอกลางการชง |
| **Smart Pre-infusion** | ระบบจับเวลา Pre-infusion พร้อม Countdown `2 / 3 / 5` วินาที ก่อนเริ่มสกัด |
| **First Drip Detection** | ตรวจจับกาแฟหยดแรกจากน้ำหนักบนตาชั่ง แล้วเริ่มนับ Extraction Time โดยอัตโนมัติ |
| **Real-time Extraction Graph** | กราฟ Weight และ Flow Rate แบบเรียลไทม์ พร้อม Target Range, First Drip marker, ซูม/เลื่อน และ tooltip |
| **Shot Analysis** | วิเคราะห์ความเร็วการไหล เวลา Yield และ Ratio พร้อมช่วยแนะนำการปรับสูตร |
| **Shot History** | บันทึกประวัติการสกัดไว้ในเครื่อง เปรียบเทียบช็อตและเปิดดูกราฟย้อนหลังได้ |
| **Shot Comparison** | เลือกช็อต A/B จากประวัติจริง สลับ A/B เปรียบเทียบ 7 เมตริกพร้อมผลต่าง B − A เปิดกราฟ Weight/Flow ซ้อนทับ (เปิด/ปิดเส้น A/B และแตะ/ลากดูค่าจริงตามเวลา) ดูโน้ตและแท็กชิมเคียงข้างกัน บันทึกโน้ตข้อสรุป/Favorite และส่งออกรายงาน |
| **Voice Assistant** | ผู้ช่วยเสียงไทย/อังกฤษด้วย TTS ของเครื่อง (เลือกเสียงผู้หญิงอัตโนมัติถ้ามี) แจ้งเตือน Start, Pre-infusion, First Drip, Stop และบันทึกสำเร็จ พร้อมหน้าตั้งค่าความเร็ว/ความดัง/เหตุการณ์ และปุ่มทดสอบเสียง |
| **Extraction Lab** | วิเคราะห์เชิงลึกแบบ 5 phase (Pre-infusion → Pressure Build-up → Main Extraction → Declining Flow → Complete) พร้อม metrics และ phase breakdown |
| **Recipe / Profile** | ตั้ง Dose, Brew Ratio, Target Yield, Flow Window และค่าคาดหวังของแต่ละช่วงการสกัด |
| **Thai / English** | สลับภาษาไทย–อังกฤษได้ในแอป |
| **In-app Updates** | ตรวจเวอร์ชันใหม่จาก GitHub Releases อัตโนมัติ และอัปเดต APK ได้ในแอป (Android) / เปิดหน้า Release (iOS) — ดู [docs/updates.md](docs/updates.md) |
| **Demo Mode** | ลองใช้ทุกฟีเจอร์ได้ทันทีโดยไม่ต้องเชื่อมต่อตาชั่ง |

---

## ภาพหน้าจอ

| Home | Live Shot | Extraction Graph |
| --- | --- | --- |
| <img src="docs/screenshots/v13-home-idle.png" width="240" alt="CREMA home idle"> | <img src="docs/screenshots/v13-home-live.png" width="240" alt="CREMA live shot"> | <img src="docs/screenshots/v13-home-graph.png" width="240" alt="CREMA extraction graph"> |

**Shot Comparison (v23)** — rendered preview:

<img src="docs/screenshots/v23-shot-comparison.png" width="720" alt="CREMA v23 Shot Comparison">

---

## วิธีใช้งานเร็ว ๆ

1. **เชื่อมต่อตาชั่ง** — เปิด Bluetooth แล้วกด **Connect scale** (หรือเลือก Demo mode)
2. **ตั้งสูตร** — กำหนด Dose, Ratio และ Target Yield ในหน้า Recipe
3. **เริ่มชง** — กด **Brew** ระบบจะนับถอยหลังและเข้าช่วง Pre-infusion
4. **หยดแรก** — เมื่อกาแฟหยดแรกตกบนตาชั่ง แอปจะเริ่มนับ Extraction Time ให้อัตโนมัติ
5. **จบช็อต** — Auto Stop จะหยุดเมื่อถึงเป้าหมาย จากนั้นดูผลวิเคราะห์และบันทึกลง History

---

## ความเข้ากันได้

- **Android:** 7.0 (API 24) ขึ้นไป — target SDK 36
- **iOS:** 15.0 ขึ้นไป (ทดสอบบน iOS 27.2.1)
- **ตาชั่ง:** BLE scale ที่ใช้โปรโตคอล Icomon (service `FFB0`) หรือชื่อที่ตรงกับตัวกรองของแอป
- **ภาษา:** ไทย / อังกฤษ (ค่าเริ่มต้นเป็นอังกฤษ)

> ยังไม่รองรับเซนเซอร์วัดแรงดันจริง — กราฟแรงดันจะแสดง `Not connected` จนกว่าจะมีการเชื่อมต่อเซนเซอร์ในอนาคต

---

## ความเป็นส่วนตัว

- ทำงานแบบออฟไลน์ ไม่ต้องสมัครบัญชี และไม่มี analytics
- ประวัติช็อตและค่าตั้งต่าง ๆ เก็บไว้ในเครื่องเท่านั้น (`SharedPreferences`)
- ไม่มีการส่งข้อมูลออกจากอุปกรณ์

---

## โครงสร้างโปรเจกต์

```text
Crema/
├─ app/                    # Flutter application
│  ├─ lib/
│  │  ├─ screens/          # Home, Live Shot, History, Extraction Lab, Settings
│  │  ├─ services/         # BLE scale, Icomon parser, shot storage
│  │  ├─ state/            # BrewController (state machine ของการสกัด)
│  │  ├─ analysis/         # Extraction analyzer
│  │  ├─ models/           # Shot, ExtractionProfile, TimeSeries
│  │  ├─ widgets/          # Graph, cards, controls
│  │  └─ l10n/             # ไทย / อังกฤษ
│  ├─ test/                # 186 tests
│  ├─ android/
│  └─ ios/
├─ docs/                   # เอกสาร build, protocol, release notes
├─ codemagic.yaml          # CI workflow (ios-unsigned / ios-release)
└─ README.md
```

---

## Build จาก source

```bash
cd app
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

- **Android:** ต้องมี JDK 21 และ Android SDK — ไฟล์ APK จะอยู่ที่ `app/build/app/outputs/flutter-apk/app-release.apk`
- **iOS:** ต้องใช้ macOS + Xcode หรือ build ผ่าน Codemagic workflow `ios-unsigned` (ดู [docs/ios-build.md](docs/ios-build.md))
- **เวอร์ชัน:** แก้ที่ `app/pubspec.yaml` (`version: 1.31.0+33`) ค่าตัวเลขสำรองใน `app/lib/main.dart` และ test ที่ตรวจเวอร์ชัน (หน้า Settings อ่านเวอร์ชันจาก package โดยตรง)
- **การอัปเดตผ่านอินเทอร์เน็ต:** ดูขั้นตอนออกรีลีสและข้อควรระวังเรื่องลายเซ็นได้ที่ [docs/updates.md](docs/updates.md)

---

## ประวัติเวอร์ชัน

| Build | Version | สรุป |
| --- | --- | --- |
| v33 | 1.31.0 | ย้ายไปใช้ **Release Keystore ถาวร (4096-bit RSA, `CN=CREMA`)** และเปิด **R8 minify/shrink** พร้อม `proguard-rules.pro` (ตั้งแต่ v33 ขึ้นไปอัปเดตทับผ่านในแอปได้ถาวร — **ผู้ใช้ v32 ลงไปต้องถอนแอปเดิมก่อนติดตั้ง v33 หนึ่งครั้ง**) + ปรับ UX เพิ่มเติม: ขยายปุ่ม `±` / ปุ่มปิดในหน้า Profile, กันป้าย `pressure-unavailable` ทับข้อความ Target บนกราฟ และแตะซ้ำเพื่อล้างคะแนน Body/Quality กลับเป็น `0` ในหน้าผลช็อต |
| v32 | 1.30.0 | เพิ่ม **อิสระในการปรับสูตรชง (Free-input Recipe)**: พิมพ์ Dose (`8–40 g`), Brew Ratio (`1:1.0–1:4.0`) และ Target Yield เองได้อย่างอิสระพร้อมคำนวณเชื่อมโยงทั้ง 3 ค่า (เช่น `20.5 g` → `37 g` ได้ `1:1.8` / `38 g` ได้ `1:1.85`) + ยกระดับ **ความปลอดภัย เสถียรภาพ และ UX/UI** รอบด้าน (บังคับตรวจ SHA-256 และ URL/Redirect allowlist ใน In-app Update, ตรวจ path & metadata ของ APK ใน Android native, ปิด Auto Backup และลดขอบเขต `FileProvider`, แก้บัคสิทธิ์ BLE Android ≤ 11 และกันชนการเชื่อมต่อซ้อน, ป้องกันประวัติช็อตหายทั้งชุดเมื่อข้อมูลเสียบางรายการ พร้อมล้าง Comparison Note ที่ค้าง, แก้ป็อปอัปอัปเดตซ้อนทับหน้าอื่น, แก้ `onGoHistory` / tab-lock / SnackBar overlap, เพิ่ม life-cycle auto-pause และกันกดซ้ำใน Recipe Weighing, แปลข้อความค้างในโหมดไทยและปรับความสม่ำเสมอของ Ratio ทั้งแอป) (ลายเซ็นตรงกับ v28–v31 — อัปเดตทับได้เลย) |
| v31 | 1.29.0 | ปรับหน้า **Recipe Scale Mode** ให้สะอาดและเข้าใจทันที แยกชัดจากโหมดสกัด: ใช้ **ลำดับการชั่ง (ทีละขั้น)** เป็นแหล่งข้อมูลเดียว, เพิ่มปุ่มเพิ่มด่วน (`+ Espresso`, `+ นม`, `+ น้ำ`, `+ น้ำแข็ง`, `+ ไซรัป`), พับโน้ตเมล็ดกาแฟ/น้ำหนักสกัดเป็นค่าเริ่มต้น, แสดงขั้นตอนเป็นลูกศร `1 → 2 → 3` บนการ์ดสูตร และเปลี่ยนปุ่มเป็น **`ชั่งสูตรนี้`** (ลายเซ็นตรงกับ v28–v30 — อัปเดตทับได้เลย) |
| v30 | 1.28.0 | แก้ป็อปอัป **In-app Updates** ให้เช็กอัปเดตทันทีทุกครั้งที่เปิดแอปและเช็กซ้ำเมื่อกลับมาจากเบื้องหลัง (cooldown 5 นาที), แสดง **รายละเอียดการปรับปรุง (What's New)** แบบเลื่อนอ่านได้พร้อมขนาดไฟล์และปุ่มอัปเดตเด่นชัด (ลายเซ็นตรงกับ v28–v29 — อัปเดตทับได้เลย) |
| v29 | 1.27.0 | เพิ่ม **Coffee Spec (เมล็ดกาแฟ / สกัดออก / Brew Ratio)** ใน Recipe Scale Mode พร้อมปุ่มลัดเพิ่มขั้นตอนชั่งช็อตกาแฟ (ไม่บังคับ default tolerance), แสดงบนการ์ดสูตร/หน้าชั่งจริง/หน้าสรุป พร้อมเก็บ snapshot แยกในประวัติ และแก้ overflow บนจอ `320px` (ลายเซ็นตรงกับ v28 — อัปเดตทับได้เลย) |
| v28 | 1.26.0 | เพิ่ม **Recipe Scale Mode** (แท็บที่ 4 `Scale / สูตรชั่ง`): สร้าง/แก้ไข/ลบ/คัดลอกสูตรเองโดยไม่มีสูตรสำเร็จรูปและไม่มี Default Tolerance, Custom Asymmetric Tolerance Engine, ชั่งต่อเนื่องแบบไม่กด TARE ระหว่างส่วนผสม, ตรวจจับความน่าเชื่อถือของน้ำหนัก, Scale Ownership ป้องกันชนกับ Shot Analyzer, แจ้งเตือนเสียงไทย/อังกฤษเมื่อน้ำหนักนิ่งและหลุดช่วงที่ตั้งไว้ และประวัติแบบ snapshot แยกจากสูตรต้นฉบับ (**เปลี่ยนลายเซ็น APK จาก v27 — ต้องถอน v27 ก่อนติดตั้ง**) |
| v27 | 1.25.0 | ปรับปรุง **Live Shot ดีไซน์ใหม่** ด้วยภาพสตูดิโอเอสเพรสโซ่พร้อมแอนิเมชัน, เพิ่ม **ค้นหา / ตัวกรอง / ลบช็อตพร้อม Undo** ในประวัติ, ล็อกแท็บระหว่างชง, ปรับปรุง Shot Comparison, หน้าผลช็อต, ตัวอักษรและการแสดงเวอร์ชันแอปแบบไดนามิก |
| v26 | 1.24.0 | แก้ปัญหา **หน้าจอมืดและล็อกระหว่างเปิดแอปไว้** — ล็อกให้หน้าจอสว่างตลอดขณะใช้งานทั้ง Android (`FLAG_KEEP_SCREEN_ON`) และ iOS (`isIdleTimerDisabled`) |
| v25 | 1.23.0 | เพิ่ม **In-app Updates**: ตรวจเวอร์ชันใหม่จาก GitHub Releases อัตโนมัติ, ดาวน์โหลด APK พร้อมตรวจ SHA-256 และเปิดตัวติดตั้งในแอป (Android), แจ้งเตือน + เปิดหน้า Release (iOS), เพิ่มการ์ด **Settings → Updates** และ dialog แจ้งอัปเดต |
| v24 | 1.22.0 | เพิ่ม Voice Assistant (TTS ไทย/อังกฤษ เลือกเสียงผู้หญิงอัตโนมัติ + Settings + ปุ่มทดสอบเสียง), อัปเดตไอคอนใหม่พื้นดำ `#000000` ครบทุกขนาด และเติม Shot Comparison (Swap A/B, เปิด/ปิดเส้นกราฟ, แตะ/ลากดูค่าจริง, Comparison Note) |
| v23 | 1.21.0 | เพิ่มหน้า Shot Comparison จากประวัติช็อตจริง: เลือก A/B, เมตริก + ผลต่าง B − A, กราฟ Weight/Flow ซ้อนทับ, โน้ต/แท็ก, Favorite และส่งออกรายงาน |
| v22 | 1.20.0 | เปลี่ยน Bundle ID เป็น `com.thanawutwongkongkeaw.crema` (แอปตัวตนใหม่) + อัปเดตเอกสาร |
| v21 | 1.19.1 | แก้บัค iOS ที่แจ้ง `Bluetooth is off` ทั้งที่เปิด Bluetooth อยู่ |
| v20 | 1.19.0 | Smart Pre-infusion Timer + Metrics Summary Bar 5 คอลัมน์ |
| v19 | 1.18.0 | ปรับ First Drip Detection และ Countdown `2 / 3 / 5` วินาที |

ดูรายละเอียดทั้งหมดได้ที่ [docs/releases.md](docs/releases.md)

### SHA-256 ของ APK v33

```text
1F29C3D71447F9A5FF767B240DAF4BE381E4C8592EF11BC6F63D7B6567153876
```

---

## English summary

CREMA is a Flutter-based espresso companion for Android and iOS. It connects to BLE coffee scales for real-time weight, detects the first drip to start extraction timing automatically, supports smart pre-infusion with a 2/3/5-second countdown, auto start/stop, a real-time weight and flow graph, shot analysis with recipe suggestions, local shot history with search, filters and delete/undo, a Thai/English device-TTS Voice Assistant with configurable event cues and test button, side-by-side Shot Comparison built from saved shots (metrics, B − A differences, swap A/B, interactive overlay graph with legend toggles and tap/drag inspection, notes, favorite and text report export), and a five-phase Extraction Lab. It also keeps the screen awake while the app is in use. The UI is available in Thai and English, and a demo mode lets you explore the app without a scale.

---

**CREMA** — พัฒนาโดย Mr. Thanawut Wongkongkeaw · Bundle ID `com.thanawutwongkongkeaw.crema`
