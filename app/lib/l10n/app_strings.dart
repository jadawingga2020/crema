import '../analysis/tolerance_engine.dart';
import '../models/recipe_models.dart';
import '../models/shot.dart';
import '../models/time_series.dart';
import '../utils/format.dart';
import 'app_language.dart';

/// All user-facing copy in one place.
///
/// English is the source language and the default. Every getter falls back to
/// English, so a widget rendered without a [LocaleScope] (tests, previews)
/// keeps the original copy.
class AppStrings {
  const AppStrings(this.language);

  final AppLanguage language;

  bool get isThai => language == AppLanguage.th;

  String _t(String en, String th) => isThai ? th : en;

  // ---------------------------------------------------------------- navigation

  String get navBrew => _t('Brew', 'ชง');
  String get navRecipeScale => _t('Scale', 'สูตรชั่ง');
  String get navHistory => _t('History', 'ประวัติ');
  String get navSettings => _t('Settings', 'ตั้งค่า');
  String get navLockedWhileBrewing => _t(
    'Finish or cancel the current shot before switching tabs',
    'กรุณาหยุดหรือยกเลิกช็อตปัจจุบันก่อนสลับแท็บ',
  );
  String get navLockedWhileWeighing => _t(
    'Finish or exit the active recipe weighing session first',
    'กรุณาจบหรือออกจากโหมดชั่งสูตรที่กำลังทำงานอยู่ก่อนสลับแท็บ',
  );

  // ---------------------------------------------------------------- connection

  String get connectLabel => _t('Connect', 'เชื่อมต่อ');
  String get connectingLabel => _t('Connecting', 'กำลังเชื่อมต่อ');
  String get demoLabel => _t('Demo', 'เดโม');
  String get scaleFallback => _t('Scale', 'เครื่องชั่ง');

  // ------------------------------------------------------------------- brewing

  String get statusTargetReached => _t('Target reached', 'ถึงเป้าหมายแล้ว');
  String get statusPreInfusion => _t('Pre-infusion', 'พรีอินฟิวชัน');
  String statusExtracting(double flow) => _t(
    'Extracting · ${flow.toStringAsFixed(1)} g/s',
    'กำลังสกัด · ${flow.toStringAsFixed(1)} g/s',
  );
  String get statusPaused => _t('Paused', 'หยุดชั่วคราว');
  String get statusShotComplete => _t('Shot complete', 'ช็อตเสร็จแล้ว');

  // Required v14 workflow status copy.
  String get statusPreparing =>
      _t('Preparing your shot...', 'กำลังเตรียมช็อต...');
  String get statusStartMachine =>
      _t('Start your coffee machine', 'เริ่มเครื่องชงกาแฟ');
  String get statusPreInfusionInProgress =>
      _t('Pre-infusion in progress', 'กำลังพรีอินฟิวชัน');
  String get waitingFirstDrip =>
      _t('Waiting for first drip...', 'รอหยดแรก...');
  String get statusCoffeeFlowing =>
      _t('Coffee is flowing', 'กาแฟกำลังไหล');
  String get statusShotCompleted =>
      _t('Shot completed', 'ช็อตเสร็จสมบูรณ์');

  String get statusDemoMode => _t('Demo mode', 'โหมดเดโม');
  String get statusArmed =>
      _t('Armed · waiting for drops', 'พร้อม · รอกาแฟหยดแรก');
  String get statusReadyToPull => _t('Ready to pull', 'พร้อมชง');
  String get statusConnecting => _t('Connecting…', 'กำลังเชื่อมต่อ…');
  String get statusNoScale =>
      _t('No scale connected', 'ยังไม่ได้เชื่อมต่อเครื่องชั่ง');

  // Bluetooth scale status line (separate from the phase status pill).
  String get scaleStatusConnected =>
      _t('Bluetooth scale connected', 'เชื่อมต่อเครื่องชั่งบลูทูธแล้ว');
  String get scaleStatusOffline =>
      _t('Bluetooth scale offline', 'เครื่องชั่งบลูทูธออฟไลน์');
  String get scaleStatusConnecting =>
      _t('Bluetooth scale connecting', 'กำลังเชื่อมต่อเครื่องชั่งบลูทูธ');
  String get scaleStatusDemo =>
      _t('Demo scale · simulated data', 'เครื่องชั่งเดโม · ข้อมูลจำลอง');
  String get scaleStatusLost =>
      _t('Bluetooth scale disconnected', 'เครื่องชั่งบลูทูธขาดการเชื่อมต่อ');

  String get hintPreparing =>
      _t('Get ready · the countdown starts next', 'เตรียมตัว · เริ่มนับถอยหลัง');
  String get hintCountdown => _t(
    'Countdown only · the timer starts when it ends',
    'นับถอยหลังเท่านั้น · เริ่มจับเวลาเมื่อครบ',
  );
  String get countdownLabel => _t('COUNTDOWN', 'นับถอยหลัง');

  String get countdownSettingTitle =>
      _t('Shot Start Countdown', 'นับถอยหลังก่อนเริ่มช็อต');
  String get countdownSettingSubtitle => _t(
    'Delay after Start before the pre-infusion timer begins',
    'หน่วงเวลาหลังกดเริ่มก่อนเริ่มจับเวลาพรีอินฟิวชัน',
  );
  String countdownOption(int seconds) => _t('$seconds s', '$seconds วิ');

  String get firstDripSettingTitle =>
      _t('First-drip threshold', 'เกณฑ์หยดแรก');
  String get firstDripSettingSubtitle => _t(
    'Scale rise needed to confirm the first drip',
    'น้ำหนักที่เพิ่มขึ้นเพื่อยืนยันหยดแรก',
  );
  String thresholdOption(double grams) => '${grams.toStringAsFixed(1)} g';

  String get hintTargetReached =>
      _t('Cut the pump, then tap stop.', 'ปิดปั๊ม แล้วกดหยุด');
  String hintStopsAt(double target) => _t(
    'Stops at ${target.toStringAsFixed(1)} g or when the flow ends.',
    'หยุดที่ ${target.toStringAsFixed(1)} g หรือเมื่อฟลว์สิ้นสุด',
  );
  String hintAutoStops(double target) => _t(
    'Auto-stops at ${target.toStringAsFixed(1)} g.',
    'หยุดอัตโนมัติที่ ${target.toStringAsFixed(1)} g',
  );
  String get hintFlowEnds =>
      _t('Stops when the coffee flow ends.', 'หยุดเมื่อกาแฟหยุดไหล');
  String hintStopManually(double target) => _t(
    'Stop manually at ${target.toStringAsFixed(1)} g.',
    'หยุดเองที่ ${target.toStringAsFixed(1)} g',
  );
  String get hintOnHold => _t(
    'Timer and scale are on hold · resume when ready.',
    'เวลาและเครื่องชั่งหยุดชั่วคราว · ทำต่อเมื่อพร้อม',
  );
  String get hintSaved =>
      _t('Saved to your history.', 'บันทึกไปยังประวัติแล้ว');
  String get hintDemo => _t(
    'Start to simulate a full extraction.',
    'กดเริ่มเพื่อจำลองการสกัดเต็มรูปแบบ',
  );
  String get hintDisconnected => _t(
    'Connect your scale · auto first-drip detection unavailable.',
    'เชื่อมต่อเครื่องชั่ง · ยังตรวจจับหยดแรกอัตโนมัติไม่ได้',
  );
  String get hintPlaceCup => _t(
    'Place the cup · tare · start when the pump begins.',
    'วางแก้ว · ตั้งศูนย์ · เริ่มเมื่อปั๊มทำงาน',
  );
  String get hintWaitingFirstDrop => _t(
    'Start the pump · timer starts with the first drops.',
    'เปิดปั๊ม · เริ่มจับเวลาอัตโนมัติเมื่อกาแฟหยดแรก',
  );

  String get liveShotLabel => _t('ESPRESSO', 'เอสเพรสโซ');
  String get recipeLabel => _t('RECIPE', 'สูตร');

  String get titleOnHold => _t('On hold', 'พักไว้');
  String get titleReadyToStop => _t('Ready to stop', 'พร้อมหยุด');
  String get titlePullingShot => _t('Pulling shot', 'กำลังชง');
  String get titleShotComplete => _t('Shot complete', 'ช็อตเสร็จแล้ว');
  String get titleLiveShot => _t('Live shot', 'ช็อตสด');

  String get emptyGlass =>
      _t('Empty glass · ready when you are', 'แก้วว่าง · พร้อมเมื่อคุณพร้อม');
  String get sceneWaitingDrop =>
      _t('Waiting for the first drops', 'รอกาแฟหยดแรก');
  String get frozenFrame =>
      _t('Frozen frame · no coffee flowing', 'ภาพหยุดนิ่ง · ไม่มีกาแฟไหล');
  String fillingPercent(int percent) => _t(
    'Live fill follows the scale · $percent%',
    'การเติมตามน้ำหนักจริง · $percent%',
  );

  String get extractionTime => _t('EXTRACTION TIME', 'เวลาสกัด');
  String get totalTime => _t('TOTAL TIME', 'เวลารวม');
  String get preInfusionLabel => _t('PRE-INFUSION', 'พรีอินฟิวส์');

  /// Live breakdown under the total timer: the wait before the first drops
  /// plus the extraction clock.
  String timeBreakdown(double preInfusion, double extraction) => _t(
    'Pre-infusion ${preInfusion.toStringAsFixed(1)} s · extraction ${extraction.toStringAsFixed(1)} s',
    'พรีอินฟิวส์ ${preInfusion.toStringAsFixed(1)} วิ · สกัด ${extraction.toStringAsFixed(1)} วิ',
  );

  String get weightLabel => _t('WEIGHT', 'น้ำหนัก');
  String get scaleLabel => _t('SCALE', 'เครื่องชั่ง');
  String get yieldLabel => _t('YIELD', 'ปริมาณ');
  String get avgFlowLabel => _t('AVG FLOW', 'ฟลว์เฉลี่ย');
  String get targetLabel => _t('TARGET', 'เป้าหมาย');

  String get shotCurve => _t('SHOT CURVE', 'เส้นโค้งช็อต');
  String get extractionGraph => _t('EXTRACTION GRAPH', 'กราฟการสกัด');
  String get idealFlowBand => _t('IDEAL 1.5–2.5', 'เหมาะสม 1.5–2.5');
  String get flowCurveAppears =>
      _t('Flow curve appears here', 'เส้นฟลว์จะแสดงที่นี่');
  String get noFlowData => _t('No flow data', 'ไม่มีข้อมูลฟลว์');
  String get holdPill => _t('HOLD', 'พัก');
  String get livePill => _t('LIVE', 'สด');
  String get armedPill => _t('ARMED', 'พร้อม');
  String get prePill => _t('PRE', 'พรี');
  String get idlePill => _t('IDLE', 'ว่าง');

  String get timeLabel => _t('TIME', 'เวลา');
  String get flowLabel => _t('FLOW', 'ฟลว์');
  String get ratioLabel => _t('RATIO', 'อัตราส่วน');

  String get tare => _t('Tare', 'ตั้งศูนย์');
  String get recipe => _t('Recipe', 'สูตร');
  String get start => _t('Start', 'เริ่ม');
  String get cancelArm => _t('Cancel', 'ยกเลิก');
  String get stop => _t('Stop', 'หยุด');
  String get pause => _t('Pause', 'พัก');
  String get resume => _t('Resume', 'ทำต่อ');

  // ------------------------------------------------------------------ settings

  String get settingsTitle => _t('Settings', 'ตั้งค่า');
  String get settingsSubtitle =>
      _t('Tune your workflow.', 'ปรับแต่งการทำงานของคุณ');

  String get sectionScale => _t('Scale', 'เครื่องชั่ง');
  String get demoScale => _t('Demo scale', 'เครื่องชั่งเดโม');
  String get noScaleConnected =>
      _t('No scale connected', 'ยังไม่ได้เชื่อมต่อเครื่องชั่ง');
  String get connectedNotifications =>
      _t('Connected · notifications live', 'เชื่อมต่อแล้ว · รับข้อมูลสด');
  String get simulatedData =>
      _t('Simulated extraction data', 'ข้อมูลการสกัดจำลอง');
  String get connectIcomonScale =>
      _t('Connect an ICOMON BLE scale', 'เชื่อมต่อเครื่องชั่ง ICOMON BLE');
  String get manage => _t('Manage', 'จัดการ');
  String get connectScaleShort => _t('Connect scale', 'เชื่อมต่อเครื่องชั่ง');
  String get disconnect => _t('Disconnect', 'ตัดการเชื่อมต่อ');
  String get demoMode => _t('Demo mode', 'โหมดเดโม');

  String get sectionBrewing => _t('Brewing', 'การชง');
  String get defaultRecipe => _t('Default recipe', 'สูตรเริ่มต้น');
  String recipeSummary(double dose, double ratio, double target) => _t(
    '${dose.toStringAsFixed(1)} g · ${formatBrewRatio(ratio)} · ${target.toStringAsFixed(1)} g out',
    '${dose.toStringAsFixed(1)} g · ${formatBrewRatio(ratio)} · ได้ ${target.toStringAsFixed(1)} g',
  );
  String get autoFinish =>
      _t('Auto stop when flow ends', 'หยุดอัตโนมัติเมื่อฟลว์สิ้นสุด');
  String get autoFinishSubtitle => _t(
    'Start first · the shot finishes when the coffee stops',
    'กด Start ก่อน · ช็อตจะจบเมื่อกาแฟหยุดไหล',
  );
  String get autoStopTarget =>
      _t('Auto-stop at target', 'หยุดอัตโนมัติเมื่อถึงเป้าหมาย');
  String get autoStopTargetSubtitle => _t(
    'Cut the timer when the target yield is reached',
    'หยุดเวลาเมื่อได้ปริมาณตามเป้าหมาย',
  );
  String get haptics => _t('Haptics', 'สั่นตอบสนอง');
  String get hapticsSubtitle => _t(
    'Feedback on start, target and stop',
    'สั่นเมื่อเริ่ม ถึงเป้าหมาย และหยุด',
  );

  String get sectionData => _t('Data', 'ข้อมูล');
  String get restoreSamples => _t('Restore sample shots', 'คืนค่าช็อตตัวอย่าง');
  String get restoreSamplesSubtitle => _t(
    'Reload the demo history used for previews',
    'โหลดประวัติเดโมสำหรับพรีวิวใหม่',
  );
  String get sampleHistoryRestored =>
      _t('Sample history restored', 'คืนค่าประวัติตัวอย่างแล้ว');
  String get historySearchHint =>
      _t('Search notes, taste, or diagnosis…', 'ค้นหาโน้ต รสชาติ หรือผลวิเคราะห์…');
  String get historyFilterAll => _t('All', 'ทั้งหมด');
  String get historyFilterReal => _t('Real', 'ช็อตจริง');
  String get historyFilterDemo => _t('Demo', 'เดโม');
  String get historyFilterFavorite => _t('Favorite', 'โปรด');
  String get historyFilterEmpty =>
      _t('No shots match this filter', 'ไม่พบช็อตที่ตรงกับตัวกรอง');
  String get historyClearFilter => _t('Reset filters', 'ล้างตัวกรอง');
  String get historyShotDeleted => _t('Shot deleted', 'ลบช็อตแล้ว');
  String get historyUndo => _t('Undo', 'เลิกทำ');
  String get comparisonNeedTwoHint => _t(
    'Save at least 2 shots to compare',
    'บันทึกอย่างน้อย 2 ช็อตเพื่อเปรียบเทียบ',
  );
  String get clearHistory => _t('Clear history', 'ล้างประวัติ');
  String shotsStored(int count) => _t(
    '$count shots stored on this device',
    'เก็บไว้ $count ช็อตในเครื่องนี้',
  );

  String get diagnostics => _t('Diagnostics', 'การวินิจฉัย');
  String get lastPacket => _t('Last packet', 'แพ็กเก็ตล่าสุด');
  String get packetCopied => _t('Packet copied', 'คัดลอกแพ็กเก็ตแล้ว');
  String unitState(int unit, bool stable) => _t(
    'Unit $unit · ${stable ? 'stable' : 'live'}',
    'หน่วย $unit · ${stable ? 'นิ่ง' : 'สด'}',
  );

  String get builtFor => _t(
    'Built for ICOMON BLE scales · iOS & Android',
    'สร้างสำหรับเครื่องชั่ง ICOMON BLE · iOS และ Android',
  );
  String get notAffiliated =>
      _t('Not affiliated with ICOMON.', 'ไม่เกี่ยวข้องกับ ICOMON');

  String get sectionLanguage => _t('Language', 'ภาษา');
  String get languageTitle => _t('App language', 'ภาษาของแอป');
  String get languageSubtitle => _t(
    'English is the default · switch anytime',
    'ค่าเริ่มต้นเป็นอังกฤษ · เปลี่ยนได้ทุกเมื่อ',
  );
  String get languageEnglish => _t('English', 'อังกฤษ');
  String get languageThai => _t('Thai', 'ไทย');

  // ------------------------------------------------------------------- updates

  String get sectionUpdates => _t('Updates', 'อัปเดตแอป');
  String updateCurrentVersion(String version) =>
      _t('Installed · $version', 'ติดตั้งอยู่ · $version');
  String get updateCheckButton => _t('Check for updates', 'ตรวจสอบอัปเดต');
  String get updateChecking =>
      _t('Checking for updates…', 'กำลังตรวจสอบอัปเดต…');
  String get updateUpToDate =>
      _t('You are on the latest version', 'คุณใช้เวอร์ชันล่าสุดแล้ว');
  String updateAvailableTitle(String version) =>
      _t('Update available · $version', 'มีอัปเดต · $version');
  String updateAvailableSubtitle(String version) => _t(
    'Version $version is ready to install',
    'เวอร์ชัน $version พร้อมติดตั้งแล้ว',
  );
  String updateSize(String size) =>
      _t('Download · $size', 'ดาวน์โหลด · $size');
  String get updateAndroidNote => _t(
    'Download the APK inside Crema, then confirm the Android installer.',
    'ดาวน์โหลด APK ภายใน Crema แล้วยืนยันตัวติดตั้ง Android',
  );
  String get updateIOSNote => _t(
    'On iPhone, open the release page to download the new IPA and install it with Sideloadly or TestFlight.',
    'บน iPhone ให้เปิดหน้า Release เพื่อดาวน์โหลด IPA ใหม่ แล้วติดตั้งด้วย Sideloadly หรือ TestFlight',
  );
  String updateDownloadButton(String version) =>
      _t('Update to $version', 'อัปเดตเป็น $version');
  String get updateOpenReleaseButton =>
      _t('Open release page', 'เปิดหน้า Release');
  String updateDownloading(double percent) => _t(
    'Downloading… ${percent.round()}%',
    'กำลังดาวน์โหลด… ${percent.round()}%',
  );
  String get updateReadyToInstall =>
      _t('Downloaded · ready to install', 'ดาวน์โหลดแล้ว · พร้อมติดตั้ง');
  String get updateInstallButton => _t('Install update', 'ติดตั้งอัปเดต');
  String get updatePermissionRequired => _t(
    'Allow Crema to install unknown apps, then return and tap Install.',
    'อนุญาตให้ Crema ติดตั้งแอปจากแหล่งอื่น แล้วกลับมากดติดตั้ง',
  );
  String get updateOpenSettingsButton =>
      _t('Open install settings', 'เปิดการตั้งค่าการติดตั้ง');
  String get updateInstallPrompted => _t(
    'Follow the system installer to finish updating.',
    'ทำตามตัวติดตั้งของระบบเพื่ออัปเดตให้เสร็จ',
  );
  String get updateLater => _t('Later', 'ไว้ทีหลัง');
  String get updateWhatsNewLabel => _t("WHAT'S NEW", 'รายละเอียดการปรับปรุง');
  String get updateNoNotes => _t(
    'Bug fixes and improvements.',
    'ปรับปรุงประสิทธิภาพและแก้ไขข้อบกพร่อง',
  );
  String get updateHide => _t('Hide', 'ซ่อน');
  String get updateClose => _t('Close', 'ปิด');
  String updateError(String details) =>
      _t('Update failed: $details', 'อัปเดตไม่สำเร็จ: $details');
  String get updateRetry => _t('Try again', 'ลองอีกครั้ง');

  String get clearHistoryTitle => _t('Clear history?', 'ล้างประวัติ?');
  String get clearHistoryBody => _t(
    'This removes every saved shot from this device. It cannot be undone.',
    'การลบนี้จะลบช็อตที่บันทึกไว้ทั้งหมดในเครื่องและไม่สามารถย้อนกลับได้',
  );
  String get cancel => _t('Cancel', 'ยกเลิก');
  String get clear => _t('Clear', 'ล้าง');

  // ------------------------------------------------------------------- history

  String get historyTitle => _t('History', 'ประวัติ');
  String get historySubtitleEmpty =>
      _t('Your espresso, over time.', 'เอสเปรสโซของคุณในแต่ละวัน');
  String daysLabel(int shots, int days) {
    if (!isThai) {
      if (shots < 2) return '1 day';
      return days <= 1 ? 'today' : '$days days';
    }
    if (shots < 2) return '1 วัน';
    return days <= 1 ? 'วันนี้' : '$days วัน';
  }

  String historySubtitle(int shots, int days) => _t(
    '$shots shots · ${daysLabel(shots, days)}',
    '$shots ช็อต · ${daysLabel(shots, days)}',
  );

  String get recentShots => _t('Recent shots', 'ช็อตล่าสุด');
  String get statShots => _t('SHOTS', 'ช็อต');
  String get statAvgTime => _t('AVG TIME', 'เวลาเฉลี่ย');
  String get statAvgRatio => _t('AVG RATIO', 'อัตราส่วนเฉลี่ย');
  String get statBalanced => _t('BALANCED', 'สมดุล');
  String get trend => _t('Trend', 'แนวโน้ม');
  String trendAvgSeconds(double value) => _t(
    'Avg ${value.toStringAsFixed(1)}s',
    'เฉลี่ย ${value.toStringAsFixed(1)} วิ',
  );
  String trendAvgRatio(double value) => _t(
    'Avg ${formatBrewRatio(value)}',
    'เฉลี่ย ${formatBrewRatio(value)}',
  );
  String trendAvgFlow(double value) => _t(
    'Avg ${value.toStringAsFixed(1)} g/s',
    'เฉลี่ย ${value.toStringAsFixed(1)} g/s',
  );
  String get trendNeedMore =>
      _t('Pull another shot to unlock trends.', 'ชงอีกช็อตเพื่อดูแนวโน้ม');
  String get averageLabel => _t('average', 'ค่าเฉลี่ย');
  String get metricTime => _t('Total time', 'เวลารวม');
  String get metricRatio => _t('Ratio', 'อัตราส่วน');
  String get metricFlow => _t('Flow', 'ฟลว์');
  String get demoShort => _t('DEMO', 'เดโม');
  String get noShotsTitle => _t('No shots yet', 'ยังไม่มีช็อต');
  String get noShotsBody => _t(
    'Pull your first shot and Crema will start building your history.',
    'ชงช็อตแรก แล้ว Crema จะเริ่มสร้างประวัติให้คุณ',
  );
  String get pullAShot => _t('Pull a shot', 'เริ่มชง');
  String get historyCompareShots => _t('Compare shots', 'เปรียบเทียบช็อต');

  // -------------------------------------------------------------------- result

  String get shotSummaryCopied =>
      _t('Shot summary copied', 'คัดลอกสรุปช็อตแล้ว');
  String get shotResult => _t('Shot result', 'ผลลัพธ์ช็อต');
  String demoShotSamples(int count) =>
      _t('Demo shot · $count samples', 'ช็อตเดโม · $count ตัวอย่าง');
  String get loggedFromScale =>
      _t('Logged from your scale', 'บันทึกจากเครื่องชั่งของคุณ');

  String get heroDose => _t('DOSE', 'ปริมาณผง');
  String get heroYield => _t('YIELD', 'ปริมาณกาแฟ');
  String get heroTime => _t('TOTAL TIME', 'เวลารวม');
  String get ratioTile => _t('Ratio', 'อัตราส่วน');
  String get avgFlowTile => _t('Avg flow', 'ฟลว์เฉลี่ย');
  String get peakFlowTile => _t('Peak flow', 'ฟลว์สูงสุด');
  String get firstDropTile => _t('First drop', 'หยดแรก');
  String get preInfusionTile => _t('Pre-infusion', 'พรีอินฟิวส์');
  String get extractionCurve => _t('Extraction curve', 'เส้นโค้งการสกัด');
  String get targetFlowBand =>
      _t('Target flow band · 1.5–2.5 g/s', 'ช่วงฟลว์เป้าหมาย · 1.5–2.5 g/s');
  String get cremaAndTaste => _t('Crema & taste', 'ครีม่าและรสชาติ');
  String get optionalNotes => _t(
    'Optional notes that make your history useful.',
    'โน้ตเพิ่มเติมที่จะเป็นประโยชน์ต่อประวัติของคุณ',
  );
  String get cremaColour => _t('Crema colour', 'สีครีม่า');
  String get notSet => _t('Not set', 'ยังไม่ตั้ง');
  String get bodyQuality => _t('Body / quality', 'บอดี้ / คุณภาพ');
  String get notRated => _t('Not rated', 'ยังไม่ให้คะแนน');
  String get tasteLabel => _t('Taste', 'รสชาติ');
  String get notesLabel => _t('Notes', 'โน้ต');
  String get notesHint =>
      _t('Sweetness, acidity, finish…', 'หวาน เปรี้ยว ปลายรส…');
  String get done => _t('Done', 'เสร็จสิ้น');
  String get changesSaved =>
      _t('Changes are saved automatically', 'บันทึกการเปลี่ยนแปลงอัตโนมัติ');
  String get whatToAdjust => _t('What to adjust', 'สิ่งที่ควรปรับ');

  String copySummary({
    required double dose,
    required double yieldGrams,
    required double duration,
    required String ratio,
    required String diagnosis,
    required double avgFlow,
  }) => _t(
    'Crema — ${dose.toStringAsFixed(1)} g → '
        '${yieldGrams.toStringAsFixed(1)} g in '
        '${duration.toStringAsFixed(1)} s · $ratio\n'
        '$diagnosis · ${avgFlow.toStringAsFixed(1)} g/s avg',
    'Crema — ${dose.toStringAsFixed(1)} g → '
        '${yieldGrams.toStringAsFixed(1)} g ใน '
        '${duration.toStringAsFixed(1)} s · $ratio\n'
        '$diagnosis · เฉลี่ย ${avgFlow.toStringAsFixed(1)} g/s',
  );

  // ----------------------------------------------------------------- diagnosis

  String diagnosisLabel(ShotDiagnosis diagnosis) {
    switch (diagnosis) {
      case ShotDiagnosis.balanced:
        return _t('Balanced', 'สมดุล');
      case ShotDiagnosis.fast:
        return _t('Fast', 'เร็วเกินไป');
      case ShotDiagnosis.slow:
        return _t('Slow', 'ช้าเกินไป');
      case ShotDiagnosis.under:
        return _t('Under', 'สกัดน้อยเกินไป');
      case ShotDiagnosis.over:
        return _t('Over', 'สกัดมากเกินไป');
    }
  }

  String diagnosisHeadline(ShotDiagnosis diagnosis) {
    switch (diagnosis) {
      case ShotDiagnosis.balanced:
        return _t('Beautifully balanced', 'สมดุลอย่างสวยงาม');
      case ShotDiagnosis.fast:
        return _t('Ran a little fast', 'ไหลเร็วไปเล็กน้อย');
      case ShotDiagnosis.slow:
        return _t('Ran a little slow', 'ไหลช้าไปเล็กน้อย');
      case ShotDiagnosis.under:
        return _t('Under-extracted', 'สกัดออกมาน้อยเกินไป');
      case ShotDiagnosis.over:
        return _t('Over-extracted', 'สกัดออกมามากเกินไป');
    }
  }

  String diagnosisAdvice(ShotDiagnosis diagnosis) {
    switch (diagnosis) {
      case ShotDiagnosis.balanced:
        return _t(
          'Keep this recipe. Pull it again and save it as your reference shot.',
          'เก็บสูตรนี้ไว้ ชงซ้ำแล้วบันทึกเป็นช็อตอ้างอิงของคุณ',
        );
      case ShotDiagnosis.fast:
        return _t(
          'Grind finer, or nudge the dose up. Aim for a 1.8–2.2 g/s flow.',
          'บดละเอียดขึ้นหรือเพิ่มปริมาณผงเล็กน้อย ตั้งเป้าฟลว์ 1.8–2.2 g/s',
        );
      case ShotDiagnosis.slow:
        return _t(
          'Grind coarser, or lower the dose. Keep the same yield target.',
          'บดหยาบขึ้นหรือลดปริมาณผง โดยคงเป้าหมายปริมาณกาแฟเดิม',
        );
      case ShotDiagnosis.under:
        return _t(
          'Push the yield a little higher or grind finer to unlock more sweetness.',
          'เพิ่มปริมาณกาแฟหรือบดละเอียดขึ้นเพื่อดึงความหวานออกมา',
        );
      case ShotDiagnosis.over:
        return _t(
          'Pull a shorter yield or grind coarser to keep bitterness in check.',
          'ลดปริมาณกาแฟหรือบดหยาบขึ้นเพื่อควบคุมความขม',
        );
    }
  }

  String tasteName(String taste) {
    if (!isThai) return taste;
    switch (taste) {
      case 'Sour':
        return 'เปรี้ยว';
      case 'Sweet':
        return 'หวาน';
      case 'Bitter':
        return 'ขม';
      case 'Balanced':
        return 'สมดุล';
      case 'Chocolate':
        return 'ช็อกโกแลต';
      case 'Fruity':
        return 'ผลไม้';
      default:
        return taste;
    }
  }

  String cremaName(int index) {
    if (index < 0 || index >= cremaNames.length) return notSet;
    if (!isThai) return cremaNames[index];
    const thai = ['บลอนด์', 'โกลเดน', 'คาราเมล', 'เชสต์นัต', 'เข้ม'];
    return thai[index];
  }

  // ---------------------------------------------------------------- connection

  String get connectScaleTitle => _t('Connect scale', 'เชื่อมต่อเครื่องชั่ง');
  String get connectScaleSubtitle => _t(
    'Your ICOMON scale talks BLE. Keep it close and awake.',
    'เครื่องชั่ง ICOMON ใช้ BLE เปิดไว้และวางใกล้ ๆ',
  );
  String get showAllDevices =>
      _t('Show all Bluetooth devices', 'แสดงอุปกรณ์บลูทูธทั้งหมด');
  String get tryDemoInstead => _t('Try demo mode instead', 'ลองโหมดเดโมแทน');
  String get useDemoMode => _t('Use demo mode', 'ใช้โหมดเดโม');
  String get closeOfficialApp => _t(
    'Close the official scale app first. A BLE scale can only be connected to one app at a time.',
    'ปิดแอปเครื่องชั่งอย่างเป็นทางการก่อน เพราะเครื่องชั่ง BLE เชื่อมต่อได้ทีละแอป',
  );
  String get searchingScales =>
      _t('Searching for nearby scales…', 'กำลังค้นหาเครื่องชั่งใกล้ ๆ…');
  String get readyToScan => _t('Ready to scan', 'พร้อมสแกน');
  String devicesFound(int count) =>
      _t('$count device${count == 1 ? '' : 's'} found', 'พบ $count อุปกรณ์');
  String get unnamedDevice => _t('Unnamed device', 'อุปกรณ์ไม่มีชื่อ');
  String get matchLabel => _t('MATCH', 'ตรงกัน');
  String connectedUnit(int unit) => unit == 0
      ? _t('Connected · grams', 'เชื่อมต่อแล้ว · กรัม')
      : _t('Connected · unit $unit', 'เชื่อมต่อแล้ว · หน่วย $unit');
  String get demoModeActive => _t('Demo mode active', 'โหมดเดโมทำงานอยู่');
  String get demoModeBody => _t(
    'Start a shot to see a simulated extraction curve. Perfect for testing the UI without a scale.',
    'กดเริ่มช็อตเพื่อดูเส้นโค้งจำลอง เหมาะสำหรับทดสอบ UI โดยไม่ต้องใช้เครื่องชั่ง',
  );
  String get connectRealScale =>
      _t('Connect a real scale', 'เชื่อมต่อเครื่องชั่งจริง');
  String get noScalesFound => _t('No scales found yet.', 'ยังไม่พบเครื่องชั่ง');
  String get wakeScale => _t(
    'Press the button on the scale to wake it up.',
    'กดปุ่มบนเครื่องชั่งเพื่อปลุก',
  );
  String get scanAgain => _t('Scan again', 'สแกนอีกครั้ง');
  String scaleConnectedSnack(String name) =>
      _t('$name connected', '$name เชื่อมต่อแล้ว');
  String get pairedScaleTitle => _t('Paired scale', 'เครื่องชั่งที่ผูกไว้');
  String pairedScaleBody(String name) => _t(
    'Crema only connects to $name.',
    'Crema จะเชื่อมต่อกับ $name เท่านั้น',
  );
  String get pairDifferentScale =>
      _t('Pair a different scale', 'ผูกเครื่องชั่งเครื่องใหม่');
  String get forgetScale => _t('Forget this scale', 'ลืมเครื่องชั่งนี้');
  String get scaleLockedToAnother => _t(
    'Crema is paired with another scale. Forget it before pairing this one.',
    'Crema ผูกกับเครื่องชั่งเครื่องอื่นอยู่ ต้องลืมเครื่องเดิมก่อนจึงจะผูกเครื่องนี้ได้',
  );

  String scaleError(String message) {
    if (!isThai) return message;
    const thai = <String, String>{
      'Bluetooth permission is required to find the scale.':
          'ต้องอนุญาตใช้บลูทูธเพื่อค้นหาเครื่องชั่ง',
      'Bluetooth permission was denied.': 'การอนุญาตใช้บลูทูธถูกปฏิเสธ',
      'Bluetooth is off. Turn it on and try again.':
          'บลูทูธปิดอยู่ กรุณาเปิดแล้วลองใหม่',
      'Bluetooth is still starting up. Please try again.':
          'บลูทูธกำลังเริ่มทำงาน กรุณาลองใหม่อีกครั้ง',
      'Bluetooth is not available on this device.':
          'อุปกรณ์นี้ไม่รองรับบลูทูธ',
      'This device does not expose the scale channel (FFB2).':
          'อุปกรณ์นี้ไม่มีช่องสัญญาณเครื่องชั่ง (FFB2)',
      'The scale disconnected.': 'เครื่องชั่งขาดการเชื่อมต่อ',
      'The scale did not respond. Move closer and try again.':
          'เครื่องชั่งไม่ตอบสนอง เข้าใกล้แล้วลองใหม่',
      'This scale is not paired with Crema. Forget the saved scale first.':
          'เครื่องชั่งนี้ไม่ได้ผูกกับ Crema ต้องลืมเครื่องชั่งที่บันทึกไว้ก่อน',
    };
    return thai[message] ?? message;
  }

  // -------------------------------------------------------------------- recipe

  String get recipeTitle => _t('Recipe', 'สูตร');
  String get recipeSubtitle => _t(
    'Tap any value to type freely. Dose, ratio, and target yield stay in sync.',
    'แตะตัวเลขเพื่อพิมพ์ค่าเองได้อิสระ ปริมาณผง อัตราส่วน และเป้าหมายจะคำนวณตรงกันอัตโนมัติ',
  );
  String get doseTitle => _t('Dose', 'ปริมาณผง');
  String get brewRatio => _t('Brew ratio', 'อัตราส่วนชง');
  String get targetYield => _t('TARGET YIELD', 'ปริมาณเป้าหมาย');
  String get updateRecipe => _t('Update recipe', 'อัปเดตสูตร');
  String get customRatioHint => _t('Custom ratio (1:x)', 'กรอกอัตราส่วนเอง (1:x)');
  String get recipeDoseRange => _t('Dose must be 8–40 g', 'ปริมาณผงต้องอยู่ระหว่าง 8–40 g');
  String get recipeRatioRange => _t('Ratio must be 1:1.0–1:4.0', 'อัตราส่วนต้องอยู่ระหว่าง 1:1.0–1:4.0');
  String recipeYieldRange(double min, double max) => _t(
    'Target for this dose: ${min.toStringAsFixed(1)}–${max.toStringAsFixed(1)} g (1:1.0–1:4.0)',
    'เป้าหมายสำหรับผงนี้: ${min.toStringAsFixed(1)}–${max.toStringAsFixed(1)} g (1:1.0–1:4.0)',
  );

  // ----------------------------------------------------------------- animation

  String get animReadyToBrew => _t('READY TO BREW', 'พร้อมชง');
  String get animPreInfusion => _t('PRE-INFUSION', 'พรีอินฟิวชัน');
  String get animExtracting => _t('EXTRACTING', 'กำลังสกัด');
  String get animShotComplete => _t('SHOT COMPLETE', 'ช็อตเสร็จแล้ว');
  String get animPaused => _t('PAUSED', 'หยุดชั่วคราว');

  String get espressoReady =>
      _t('Espresso machine ready to brew', 'เครื่องเอสเปรสโซพร้อมชง');
  String get espressoPreInfusion =>
      _t('Espresso pre-infusion in progress', 'กำลังพรีอินฟิวชัน');
  String get espressoExtracting =>
      _t('Espresso extraction in progress', 'กำลังสกัดเอสเปรสโซ');
  String get espressoComplete =>
      _t('Espresso shot complete', 'ช็อตเอสเปรสโซเสร็จแล้ว');
  String get espressoPaused =>
      _t('Espresso extraction paused', 'หยุดการสกัดชั่วคราว');
  String get espressoBasketReady =>
      _t('Espresso basket ready', 'ตะกร้าเอสเปรสโซพร้อม');

  // --------------------------------------------------------- extraction lab

  String get profilingKicker =>
      _t('EXTRACTION PROFILING', 'การวิเคราะห์การสกัด');
  String get extractionLab => _t('Extraction Lab', 'แล็บการสกัด');
  String get openExtractionLab => _t('Extraction Lab', 'แล็บการสกัด');
  String get openLabSubtitle => _t(
    'Weight, flow, pressure, phases & professional metrics',
    'น้ำหนัก ฟลว์ ความดัน ช่วงการสกัด และตัวชี้วัดมืออาชีพ',
  );
  String get labLiveSubtitle => _t('Live · current shot', 'สด · ช็อตปัจจุบัน');
  String get labSavedSubtitle => _t(
    'Saved shot · replayed with your profile',
    'ช็อตที่บันทึก · เล่นซ้ำด้วยโปรไฟล์ของคุณ',
  );
  String get dataMeasured => _t('Measured data', 'ข้อมูลที่วัดจริง');
  String get dataSimulated => _t('Simulated data', 'ข้อมูลจำลอง');
  String get dataBleScale => _t('Bluetooth scale', 'เครื่องชั่งบลูทูธ');
  String get dataDemoScale =>
      _t('Demo scale · simulated', 'เครื่องชั่งเดโม · จำลอง');
  String get dataWaiting =>
      _t('Waiting for scale data', 'รอข้อมูลจากเครื่องชั่ง');
  String get dataNoSource =>
      _t('No scale connected', 'ยังไม่ได้เชื่อมต่อเครื่องชั่ง');

  String get chartModeWeight => _t('Weight', 'น้ำหนัก');
  String get chartModeFlow => _t('Flow', 'ฟลว์');
  String get chartModePressure => _t('Pressure', 'ความดัน');
  String get chartModeCompare => _t('Compare', 'เปรียบเทียบ');
  String get chartAxisTime => _t('TIME (s)', 'เวลา (s)');
  String get chartAxisWeight => _t('WEIGHT · g', 'น้ำหนัก · g');
  String get chartAxisFlow => _t('FLOW · g/s', 'ฟลว์ · g/s');
  String get chartAxisPressure => _t('PRESSURE · bar', 'ความดัน · bar');
  String get chartInteractionHint => _t(
    'Pinch to zoom · drag to pan · tap values · double-tap reset',
    'จีบนิ้วเพื่อซูม · ลากเลื่อน · แตะดูค่า · ดับเบิลแตะรีเซ็ต',
  );
  String get legendWeight => _t('Weight', 'น้ำหนัก');
  String get legendFlow => _t('Flow', 'ฟลว์');
  String get legendPressure => _t('Pressure', 'ความดัน');
  String get legendTarget => _t('Target range', 'ช่วงเป้าหมาย');
  String get legendCritical => _t('Critical', 'วิกฤต');
  String get chartEmpty => _t('No samples yet', 'ยังไม่มีข้อมูล');
  String get chartEmptyLive =>
      _t('Graph builds as coffee lands', 'กราฟจะเริ่มเมื่อกาแฟลงถ้วย');
  String get notConnected => _t('Not Connected', 'ไม่ได้เชื่อมต่อ');
  String get pressureSensorMissing =>
      _t('No pressure sensor detected', 'ไม่พบเซ็นเซอร์ความดัน');
  String get pressureUnavailable =>
      _t('Pressure unavailable', 'ไม่มีข้อมูลความดัน');
  String get firstDripShort => _t('1st drip', 'หยดแรก');
  String get pressureInferredNote => _t(
    'Pressure build-up is inferred from flow · no pressure sensor connected.',
    'ประเมินช่วงสร้างแรงดันจากฟลว์ · ไม่ได้เชื่อมต่อเซ็นเซอร์ความดัน',
  );
  String get tooltipTime => _t('Time', 'เวลา');
  String get tooltipWeight => _t('Weight', 'น้ำหนัก');
  String get tooltipFlow => _t('Flow', 'ฟลว์');
  String get tooltipPressure => _t('Pressure', 'ความดัน');
  String get tooltipTarget => _t('Target', 'เป้าหมาย');

  String get flowWindowTitle => _t('Flow calculation window', 'ช่วงคำนวณฟลว์');
  String get flowWindowHint => _t(
    'Longer windows smooth scale noise; shorter windows react faster.',
    'ช่วงที่ยาวขึ้นช่วยกรองสัญญาณรบกวนของเครื่องชั่ง ช่วงที่สั้นลงตอบสนองเร็วขึ้น',
  );
  String get averageFlowRate => _t('AVERAGE FLOW', 'ฟลว์เฉลี่ย');
  String get peakFlowRate => _t('PEAK FLOW', 'ฟลว์สูงสุด');

  String get professionalMetrics =>
      _t('Professional metrics', 'ตัวชี้วัดระดับมืออาชีพ');
  String get metricExtractionTime => _t('Extraction time', 'เวลาสกัด');
  String get metricDose => _t('Dose', 'ปริมาณผง');
  String get metricYield => _t('Yield', 'ปริมาณกาแฟ');
  String get metricBrewRatio => _t('Brew ratio', 'อัตราส่วนชง');
  String get metricAverageFlow => _t('Average flow rate', 'ฟลว์เฉลี่ย');
  String get metricPeakFlow => _t('Peak flow rate', 'ฟลว์สูงสุด');
  String get metricPressure => _t('Pressure', 'ความดัน');
  String get metricPreInfusionDuration =>
      _t('Pre-infusion duration', 'ระยะพรีอินฟิวชัน');
  String get metricBrewingDuration => _t('Brewing duration', 'ระยะการชง');
  String get unavailableValue => '—';

  String get extractionPhases => _t('Extraction phases', 'ช่วงการสกัด');
  String get editProfile => _t('Edit profile', 'แก้ไขโปรไฟล์');
  String get phaseDurationLabel => _t('DURATION', 'เวลา');
  String get phaseMeasuredLabel => _t('MEASURED', 'ค่าวัดจริง');
  String get phaseTargetWindowLabel => _t('TARGET WINDOW', 'ช่วงเป้าหมาย');
  String phaseGoal(String value, String unit) =>
      _t('Goal $value $unit', 'เป้าหมาย $value $unit');
  String get verdictOnTarget => _t('On target', 'ได้ตามเป้า');
  String get verdictOffTarget => _t('Off target', 'ไม่ตามเป้า');
  String get verdictInProgress => _t('In progress', 'กำลังดำเนินอยู่');
  String get verdictPending => _t('Waiting', 'รออยู่');
  String get verdictUnconfirmed => _t('Unconfirmed', 'ยังยืนยันไม่ได้');
  String get phaseUnconfirmedNote => _t(
    'Not enough measured data to confirm this phase.',
    'ข้อมูลที่วัดได้ยังไม่พอจะยืนยันช่วงนี้',
  );

  String phaseName(ExtractionState phase) {
    switch (phase) {
      case ExtractionState.preInfusion:
        return _t('Pre-infusion', 'พรีอินฟิวชัน');
      case ExtractionState.pressureBuildUp:
        return _t('Pressure build-up', 'สร้างแรงดัน');
      case ExtractionState.mainExtraction:
        return _t('Main extraction', 'การสกัดหลัก');
      case ExtractionState.decliningFlow:
        return _t('Declining flow', 'ฟลว์ลดลง');
      case ExtractionState.complete:
        return _t('Extraction complete', 'สกัดเสร็จสมบูรณ์');
      case ExtractionState.idle:
        return _t('Idle', 'ว่าง');
    }
  }

  /// Unit of the profile target for each phase.
  String phaseUnit(ExtractionState phase) {
    switch (phase) {
      case ExtractionState.preInfusion:
      case ExtractionState.complete:
      case ExtractionState.idle:
        return 'g';
      case ExtractionState.pressureBuildUp:
      case ExtractionState.mainExtraction:
      case ExtractionState.decliningFlow:
        return 'g/s';
    }
  }

  String get profileTitle => _t('Extraction profile', 'โปรไฟล์การสกัด');
  String get profileSubtitle => _t(
    'Set expected time windows and targets for each phase. Phases are only confirmed when measured weight and flow support them.',
    'กำหนดช่วงเวลาและเป้าหมายของแต่ละช่วง ช่วงจะถูกยืนยันเมื่อข้อมูลน้ำหนักและฟลว์ที่วัดได้รองรับเท่านั้น',
  );
  String get profileReset => _t('Reset to defaults', 'คืนค่าเริ่มต้น');
  String get profileSave => _t('Save profile', 'บันทึกโปรไฟล์');
  String get profileDurationMin => _t('MIN', 'ต่ำสุด');
  String get profileDurationMax => _t('MAX', 'สูงสุด');
  String get profileTarget => _t('TARGET', 'เป้าหมาย');
  String profileSummary(double target, double minSeconds, double maxSeconds) {
    String sec(double value) =>
        value % 1 == 0 ? value.toStringAsFixed(0) : value.toStringAsFixed(1);
    return _t(
      '5 phases · main ${target.toStringAsFixed(2)} g/s · ${sec(minSeconds)}–${sec(maxSeconds)} s',
      '5 ช่วง · หลัก ${target.toStringAsFixed(2)} g/s · ${sec(minSeconds)}–${sec(maxSeconds)} s',
    );
  }

  String get extractionInsights =>
      _t('Extraction insights', 'ข้อมูลเชิงลึกการสกัด');
  String get insightsSubtitle => _t(
    'From saved shots · measured weight & flow only',
    'จากช็อตที่บันทึก · เฉพาะน้ำหนักและฟลว์ที่วัดได้',
  );
  String get insightPeakFlow => _t('AVG PEAK FLOW', 'ฟลว์สูงสุดเฉลี่ย');
  String get insightPreInfusion => _t('AVG PRE-INFUSION', 'พรีอินฟิวชันเฉลี่ย');
  String get insightBrewing => _t('AVG BREWING', 'ระยะชงเฉลี่ย');
  String get insightPhaseTarget => _t('PHASES ON TARGET', 'ช่วงที่ได้ตามเป้า');
  String get insightPressure => _t('Pressure', 'ความดัน');

  // ----------------------------------------------------------- shot comparison

  String get comparisonTitle => _t('Shot Comparison', 'เปรียบเทียบช็อต');
  String get comparisonKicker =>
      _t('ANALYZE YOUR EXTRACTION', 'วิเคราะห์การสกัดของคุณ');
  String get comparisonIntro => _t(
        'Compare two real shots, understand what changed, and refine your next recipe.',
        'เปรียบเทียบช็อตจริงสองช็อต เข้าใจสิ่งที่เปลี่ยน แล้วปรับสูตรถัดไป',
      );
  String get comparisonVersion =>
      _t('V23 · SHOT COMPARISON', 'V23 · เปรียบเทียบช็อต');
  String get comparisonBackHistory =>
      _t('← Shot History', '← ประวัติช็อต');
  String get comparisonExportReport => _t('Export Report', 'ส่งออกรายงาน');
  String get comparisonExport => _t('Export Comparison', 'ส่งออกการเปรียบเทียบ');

  String get comparisonSectionSelect =>
      _t('01 / SELECT SHOTS', '01 / เลือกช็อต');
  String get comparisonSelectHint => _t(
        'Choose two shots from your history',
        'เลือกสองช็อตจากประวัติของคุณ',
      );
  String get comparisonShotAReference =>
      _t('SHOT A · REFERENCE', 'ช็อต A · อ้างอิง');
  String get comparisonShotBCompare =>
      _t('SHOT B · COMPARE', 'ช็อต B · เปรียบเทียบ');
  String get comparisonSelectA => _t('Select Shot A', 'เลือกช็อต A');
  String get comparisonSelectB => _t('Select Shot B', 'เลือกช็อต B');
  String get comparisonRecordedShot =>
      _t('Recorded shot', 'ช็อตที่บันทึก');
  String get comparisonDemoShot => _t('Demo shot', 'ช็อตเดโม');
  String get comparisonBeanNotRecorded =>
      _t('Bean not recorded', 'ไม่ได้บันทึกเมล็ดกาแฟ');
  String get comparisonDemoScale => _t('Demo scale', 'เครื่องชั่งเดโม');
  String get comparisonScaleFallback => _t('Scale', 'เครื่องชั่ง');

  String get comparisonNeedTwoTitle =>
      _t('Two shots needed', 'ต้องมีสองช็อต');
  String get comparisonNeedTwoBody => _t(
        'Pull and save at least two shots in Shot History, then come back to compare them.',
        'ชงและบันทึกอย่างน้อยสองช็อตในประวัติก่อน แล้วค่อยกลับมาเปรียบเทียบ',
      );
  String comparisonPickTitle(bool forA) =>
      forA ? comparisonSelectA : comparisonSelectB;
  String comparisonAlreadySelected(bool isA) => _t(
        'Already selected as Shot ${isA ? 'A' : 'B'}',
        'เลือกเป็นช็อต ${isA ? 'A' : 'B'} อยู่แล้ว',
      );
  String get comparisonDifferentShots => _t(
        'Shot A and Shot B must be different shots.',
        'ช็อต A และช็อต B ต้องเป็นคนละช็อต',
      );
  String get comparisonNoMoreShots => _t(
        'Save another shot to compare it.',
        'บันทึกช็อตเพิ่มเพื่อนำมาเปรียบเทียบ',
      );

  String get comparisonSectionMetrics =>
      _t('02 / METRICS COMPARISON', '02 / เปรียบเทียบตัวชี้วัด');
  String get comparisonMetricsHint =>
      _t('A = reference · B = comparison', 'A = อ้างอิง · B = เปรียบเทียบ');
  String get comparisonMetricHeader => _t('METRIC', 'ตัวชี้วัด');
  String get comparisonShotAHeader => _t('SHOT A', 'ช็อต A');
  String get comparisonShotBHeader => _t('SHOT B', 'ช็อต B');
  String get comparisonDifferenceHeader => _t('DIFFERENCE', 'ผลต่าง');
  String get comparisonMetricDose => _t('Dose', 'ปริมาณผง');
  String get comparisonMetricYield => _t('Yield', 'ปริมาณกาแฟ');
  String get comparisonMetricRatio => _t('Brew Ratio', 'อัตราส่วนชง');
  String get comparisonMetricPreInfusion =>
      _t('Pre-infusion', 'พรีอินฟิวชัน');
  String get comparisonMetricTotalTime => _t('Total Time', 'เวลารวม');
  String get comparisonMetricExtractionTime =>
      _t('Extraction Time', 'เวลาสกัด');
  String get comparisonMetricAverageFlow =>
      _t('Average Flow', 'ฟลว์เฉลี่ย');

  String get comparisonSectionGraph =>
      _t('03 / OVERLAY EXTRACTION GRAPH', '03 / กราฟการสกัดซ้อนทับ');
  String get comparisonLegendShotA => _t('Shot A', 'ช็อต A');
  String get comparisonLegendShotB => _t('Shot B', 'ช็อต B');
  String get comparisonModeWeight => _t('Weight', 'น้ำหนัก');
  String get comparisonModeFlow => _t('Flow', 'ฟลว์');
  String get comparisonModeBoth => _t('Both', 'ทั้งคู่');
  String get comparisonAxisWeight => _t('Weight (g)', 'น้ำหนัก (g)');
  String get comparisonAxisFlow => _t('Flow (g/s)', 'ฟลว์ (g/s)');
  String get comparisonAxisPressure => _t('Pressure (bar)', 'ความดัน (bar)');
  String get comparisonGraphNoteFirstDripTimestamp => _t(
        'Shared time axis · aligned to confirmed first drip timestamp (0 s)',
        'แกนเวลาร่วม · จัดแนวกับเวลาหยดแรกที่ยืนยันแล้ว (0 วิ)',
      );
  String get comparisonGraphNoteFirstDripElapsed => _t(
        'Shared time axis · first-drip timestamp missing, aligned by recorded pre-infusion duration',
        'แกนเวลาร่วม · ไม่มีเวลาหยดแรก จัดแนวด้วยระยะพรีอินฟิวชันที่บันทึกไว้',
      );
  String get comparisonGraphNoteShotStart => _t(
        'Shared time axis · first drip not recorded, aligned to shot start',
        'แกนเวลาร่วม · ไม่ได้บันทึกหยดแรก จัดแนวกับจุดเริ่มช็อต',
      );
  String get comparisonGraphNoteMixed => _t(
        'Shared time axis · alignment differs between shots',
        'แกนเวลาร่วม · การจัดแนวของสองช็อตไม่เหมือนกัน',
      );
  String get comparisonGraphNoInterpolation => _t(
        'Saved samples only · no interpolated data',
        'เฉพาะข้อมูลที่บันทึก · ไม่มีการสร้างข้อมูลแทรก',
      );
  String get comparisonGraphEmptyTitle =>
      _t('No graph samples recorded', 'ไม่มีข้อมูลกราฟที่บันทึกไว้');
  String get comparisonGraphEmptyBody => _t(
        'These shots were saved without weight or flow samples.',
        'ช็อตเหล่านี้ถูกบันทึกโดยไม่มีข้อมูลน้ำหนักหรือฟลว์',
      );
  String comparisonGraphMissingShot(bool isA) => _t(
        'Shot ${isA ? 'A' : 'B'} has no graph samples',
        'ช็อต ${isA ? 'A' : 'B'} ไม่มีข้อมูลกราฟ',
      );
  String get comparisonFirstDripLabel => _t('FIRST DRIP', 'หยดแรก');
  String comparisonGraphSamples(int count) => _t(
        '$count samples',
        '$count ตัวอย่าง',
      );
  String get comparisonPressureRecorded =>
      _t('Pressure (real sensor)', 'ความดัน (เซ็นเซอร์จริง)');

  String get comparisonSectionTasting =>
      _t('04 / TASTING NOTES', '04 / บันทึกรสชาติ');
  String get comparisonTastingHint =>
      _t('User-entered notes', 'บันทึกโดยผู้ใช้');
  String get comparisonNoNote => _t('No note recorded', 'ไม่ได้บันทึกโน้ต');
  String get comparisonNoTags =>
      _t('No flavor tags recorded', 'ไม่ได้บันทึกแท็กรสชาติ');

  String get comparisonSectionConclusion =>
      _t('05 / YOUR CONCLUSION', '05 / ข้อสรุปของคุณ');
  String get comparisonSectionExport =>
      _t('06 / EXPORT COMPARISON', '06 / ส่งออกการเปรียบเทียบ');
  String get comparisonExportHint => _t(
        'Creates a plain-text report from these saved shots and your favorite choice.',
        'สร้างรายงานข้อความจากช็อตที่บันทึกและรายการโปรดของคุณ',
      );
  String get comparisonErrorTitle =>
      _t('Comparison could not be built', 'ไม่สามารถสร้างการเปรียบเทียบได้');
  String get comparisonErrorBody => _t(
        'The saved shot data could not be read for this view. Your history was not changed.',
        'ไม่สามารถอ่านข้อมูลช็อตที่บันทึกไว้สำหรับหน้านี้ได้ ประวัติของคุณไม่ถูกเปลี่ยนแปลง',
      );
  String get comparisonExportFailed =>
      _t('Could not copy the comparison report', 'ไม่สามารถคัดลอกรายงานการเปรียบเทียบได้');
  String comparisonFavoriteRemoved(bool isA) => _t(
        'Shot ${isA ? 'A' : 'B'} removed from favorites',
        'นำช็อต ${isA ? 'A' : 'B'} ออกจากรายการโปรดแล้ว',
      );
  String get comparisonAxisTime => _t('Time (s)', 'เวลา (วิ)');
  String get comparisonConclusionBody => _t(
        'Choose which shot you prefer based on your own tasting. Numeric differences describe the extraction; they do not determine which coffee tastes best.',
        'เลือกช็อตที่คุณชอบจากรสชาติของคุณเอง ตัวเลขผลต่างอธิบายการสกัดเท่านั้น ไม่ได้ตัดสินว่ากาแฟใดอร่อยที่สุด',
      );
  String comparisonMarkFavorite(bool isA) => _t(
        '☆ Mark Shot ${isA ? 'A' : 'B'} as Favorite',
        '☆ ทำเครื่องหมายช็อต ${isA ? 'A' : 'B'} เป็นรายการโปรด',
      );
  String comparisonFavoriteSelected(bool isA) => _t(
        '★ Shot ${isA ? 'A' : 'B'} is Favorite',
        '★ ช็อต ${isA ? 'A' : 'B'} เป็นรายการโปรด',
      );
  String comparisonFavoriteSaved(bool isA) => _t(
        'Shot ${isA ? 'A' : 'B'} marked as favorite',
        'ทำเครื่องหมายช็อต ${isA ? 'A' : 'B'} เป็นรายการโปรดแล้ว',
      );
  String get comparisonReportCopied =>
      _t('Comparison report copied', 'คัดลอกรายงานการเปรียบเทียบแล้ว');
  String get comparisonFooter => _t(
        'CREMA · MORE THAN JUST A SHOT TIMER · V23',
        'CREMA · มากกว่าแค่ตัวจับเวลาช็อต · V23',
      );
  String get comparisonSwapShots => _t('Swap A / B', 'สลับ A / B');
  String get comparisonInspectHint => _t(
        'Tap or drag chart to inspect real values',
        'แตะหรือลากบนกราฟเพื่อดูค่าจริงตามเวลา',
      );
  String comparisonInspectTime(double seconds) => _t(
        't = ${seconds.toStringAsFixed(1)} s',
        'เวลา ${seconds.toStringAsFixed(1)} วิ',
      );
  String get comparisonToggleShow => _t('Shown', 'แสดง');
  String get comparisonToggleHide => _t('Hidden', 'ซ่อน');
  String get comparisonNoteLabel =>
      _t('COMPARISON NOTE', 'บันทึกข้อสรุป / การปรับสูตร');
  String get comparisonNoteHint => _t(
        'Record what changed or what you want to adjust next…',
        'จดสิ่งที่เปลี่ยนไปหรือสิ่งที่ต้องการปรับในช็อตถัดไป…',
      );
  String get comparisonNoteSaved =>
      _t('Comparison note saved', 'บันทึกข้อสรุปแล้ว');
  String get comparisonKeyDifferences =>
      _t('KEY DIFFERENCES (B − A)', 'สรุปความต่าง (B − A)');

  // ----------------------------------------------------------- voice assistant

  String get sectionVoice => _t('VOICE ASSISTANT', 'ผู้ช่วยเสียง');
  String get voiceTitle => _t('Voice Assistant', 'ผู้ช่วยเสียง');
  String get voiceSubtitle => _t(
        'Spoken Thai/English cues during extraction',
        'เสียงแจ้งเตือนไทย/อังกฤษระหว่างการสกัด',
      );
  String get voiceLanguageTitle => _t('Voice language', 'ภาษาเสียงพูด');
  String get voiceRateTitle => _t('Speech rate', 'ความเร็วการพูด');
  String get voiceVolumeTitle => _t('Volume', 'ความดังเสียง');
  String get voiceEventsLabel => _t('ANNOUNCED EVENTS', 'เหตุการณ์ที่พูดแจ้ง');
  String get voiceEventStart => _t('Start pressed', 'กด Start');
  String get voiceEventPreInfusion =>
      _t('Pre-infusion started', 'เริ่ม Pre-infusion');
  String get voiceEventFirstDrip => _t('First drip detected', 'ตรวจพบกาแฟหยดแรก');
  String get voiceEventStop => _t('Extraction stopped', 'สิ้นสุดการสกัด');
  String get voiceEventSaved => _t('Shot saved', 'บันทึกสำเร็จ');
  String get voiceTestButton => _t('Test voice', 'ทดสอบเสียง');
  String get voiceTestFailed => _t(
        'TTS engine unavailable on this device',
        'ไม่พบระบบเสียง TTS บนอุปกรณ์นี้',
      );
  String voiceSelectedLabel(String name) => _t(
        'Voice: $name',
        'เสียงที่เลือก: $name',
      );
  String get voiceDefaultLabel => _t(
        'Uses device TTS (prefers female voice when available)',
        'ใช้เสียง TTS ของเครื่อง (เลือกเสียงผู้หญิงอัตโนมัติถ้ามี)',
      );
  String get voiceRecipeAlertsTitle => _t(
        'Recipe Scale range alerts',
        'แจ้งเตือนช่วงน้ำหนักสูตรชั่ง',
      );
  String get voiceRecipeAlertsSubtitle => _t(
        'Spoken only when stable weight is below or above your allowed range',
        'พูดแจ้งเฉพาะเมื่อน้ำหนักนิ่งและต่ำกว่าหรือเกินช่วงที่ตั้งไว้เท่านั้น',
      );

  // ------------------------------------------------------- recipe scale mode

  String get recipeScaleTitle => _t('Recipe Scale', 'โหมดชั่งสูตร');
  String get recipeScaleSubtitle => _t(
        'Pick a recipe → place cup & TARE → add each step in order (no re-tare).',
        'เลือกเมนู → วางแก้วกด TARE → เติมทีละอย่างตามลำดับ (ไม่ต้อง TARE ซ้ำ)',
      );
  String get recipeScaleNew => _t('New recipe', 'สร้างสูตรใหม่');
  String get recipeScaleHistory => _t('History', 'ประวัติชั่ง');
  String get recipeScaleEmptyTitle => _t(
        'No custom recipes yet',
        'ยังไม่มีสูตรเครื่องดื่มของคุณ',
      );
  String get recipeScaleEmptyBody => _t(
        'Create your own drink recipe with custom ingredients, target weights, and allowed below/above tolerances.',
        'สร้างสูตรเองได้อย่างอิสระ กำหนดส่วนผสม น้ำหนักเป้าหมาย และค่าคลาดเคลื่อนด้านต่ำ/ด้านสูงเองทั้งหมด',
      );
  String get recipeScaleReadyBadge => _t('Ready', 'พร้อมชั่ง');
  String get recipeScaleIncompleteBadge =>
      _t('Setup required', 'ต้องตั้งค่าเพิ่ม');
  String recipeScaleIngredientCount(int count) => _t(
        count == 1 ? '1 ingredient' : '$count ingredients',
        '$count ส่วนผสม',
      );
  String get recipeScaleStartWeighing => _t('Weigh recipe', 'ชั่งสูตรนี้');
  String get recipeScaleEdit => _t('Edit', 'แก้ไข');
  String get recipeScaleDuplicate => _t('Duplicate', 'คัดลอก');
  String get recipeScaleDelete => _t('Delete', 'ลบ');
  String get recipeScaleCopySuffix => _t('Copy', 'สำเนา');
  String get recipeScaleOwnedByEspresso => _t(
        'Espresso Shot Analyzer is using the scale right now. Finish or cancel the active shot first.',
        'โหมดสกัดเอสเพรสโซกำลังใช้งานเครื่องชั่งอยู่ กรุณาจบหรือยกเลิกช็อตปัจจุบันก่อน',
      );
  String get recipeScaleOwnedByRecipe => _t(
        'Recipe Scale Mode is using the scale right now. Finish or cancel the weighing session first.',
        'โหมดชั่งสูตรกำลังใช้งานเครื่องชั่งอยู่ กรุณาจบหรือออกจากการชั่งปัจจุบันก่อน',
      );
  String get recipeScaleConnectFirst => _t(
        'Connect a Bluetooth scale or enable Demo mode before starting.',
        'กรุณาเชื่อมต่อเครื่องชั่งบลูทูธหรือเปิดโหมดเดโมก่อนเริ่มชั่ง',
      );
  String get recipeScaleIncompleteWarning => _t(
        'Please configure target weight and both allowed below/above tolerances for every ingredient before weighing.',
        'กรุณากำหนดน้ำหนักเป้าหมายและค่าคลาดเคลื่อนด้านต่ำ/ด้านสูงให้ครบทุกส่วนผสมก่อนเริ่มชั่ง',
      );
  String get recipeScaleDeleteTitle => _t('Delete recipe?', 'ลบสูตรนี้?');
  String recipeScaleDeleteBody(String name) => _t(
        'Delete "$name"? Previous weighing sessions will remain safely in history.',
        'ต้องการลบ "$name" ใช่ไหม? ประวัติการชั่งเก่าจะยังคงถูกเก็บไว้อย่างปลอดภัย',
      );

  // Recipe Builder
  String get recipeBuilderCreateTitle => _t('Create Recipe', 'สร้างสูตรใหม่');
  String get recipeBuilderEditTitle => _t('Edit Recipe', 'แก้ไขสูตร');
  String get recipeBuilderNameLabel => _t('RECIPE NAME', 'ชื่อสูตร');
  String get recipeBuilderNameHint =>
      _t('Enter your drink recipe name', 'ตั้งชื่อสูตรเครื่องดื่มของคุณ');
  String get coffeeSpecSectionLabel =>
      _t('COFFEE NOTE (OPTIONAL)', 'บันทึกเมล็ดกาแฟ / น้ำหนักสกัด (ไม่บังคับ)');
  String get coffeeSpecHelper => _t(
        'Reference note only · separate from the weighing steps above.',
        'ใช้จดอ้างอิงเท่านั้น แยกจากลำดับการชั่งด้านบน',
      );
  String get coffeeSpecDoseLabel => _t('COFFEE DOSE (g)', 'เมล็ดกาแฟ (g)');
  String get coffeeSpecYieldLabel =>
      _t('YIELD OUT (g)', 'สกัดออก (g)');
  String get coffeeSpecDoseHint => _t('e.g. 18', 'เช่น 18');
  String get coffeeSpecYieldHint => _t('e.g. 36', 'เช่น 36');
  String get coffeeSpecRatioLabel => _t('BREW RATIO', 'อัตราส่วน');
  String get coffeeSpecDoseShort => _t('Dose', 'เมล็ด');
  String get coffeeSpecYieldShort => _t('Yield', 'สกัด');
  String get coffeeSpecDoseInvalid => _t(
        'Coffee bean dose must be greater than 0.',
        'ปริมาณเมล็ดกาแฟต้องมากกว่า 0',
      );
  String get coffeeSpecYieldInvalid => _t(
        'Espresso yield must be greater than 0.',
        'ปริมาณน้ำกาแฟที่สกัดออกต้องมากกว่า 0',
      );
  String get coffeeSpecUseAsStep => _t(
        'Add yield as weighing step',
        'เพิ่มเป็นขั้นตอนชั่งช็อตกาแฟ',
      );
  String get coffeeSpecStepName => _t('Espresso', 'Espresso');
  String get recipeQuickAddLabel => _t('QUICK ADD', 'เพิ่มด่วน');
  List<String> get recipeQuickAddNames => isThai
      ? const ['Espresso', 'นม', 'น้ำ', 'น้ำแข็ง', 'ไซรัป']
      : const ['Espresso', 'Milk', 'Water', 'Ice', 'Syrup'];
  String get recipeBuilderIngredientsLabel =>
      _t('WEIGHING STEPS (IN ORDER)', 'ลำดับการชั่ง (ทีละขั้น)');
  String get recipeBuilderAddIngredient =>
      _t('Add weighing step', 'เพิ่มขั้นตอนชั่ง');
  String get recipeBuilderNoIngredients => _t(
        'Tap a quick-add button below or add a custom step to build your 1 → 2 → 3 weighing order.',
        'กดปุ่มเพิ่มด่วนด้านล่าง หรือเพิ่มขั้นตอนเอง เพื่อกำหนดลำดับการชั่ง 1 → 2 → 3',
      );
  String get recipeBuilderSave => _t('Save recipe', 'บันทึกสูตร');
  String get recipeBuilderNoDefaultNote => _t(
        'No default tolerance is applied. Enter allowed below and above values for every ingredient.',
        'ระบบไม่กำหนดค่าคลาดเคลื่อนให้อัตโนมัติ กรุณากรอกค่าต่ำกว่าและสูงกว่าที่ยอมรับเองทุกส่วนผสม',
      );
  String get recipeBuilderReorderHint => _t(
        'Drag handles or use arrows to reorder steps',
        'ลากไอคอนหรือใช้ลูกศรเพื่อเรียงลำดับส่วนผสม',
      );
  String get recipeBuilderNameRequired =>
      _t('Please enter a recipe name.', 'กรุณากรอกชื่อสูตร');
  String get recipeBuilderSaved => _t('Recipe saved', 'บันทึกสูตรแล้ว');
  String get recipeBuilderDuplicated =>
      _t('Recipe duplicated', 'คัดลอกสูตรแล้ว');
  String get recipeBuilderDeleted => _t('Recipe deleted', 'ลบสูตรแล้ว');

  // Ingredient editor
  String get ingredientEditorNewTitle =>
      _t('New Ingredient', 'เพิ่มส่วนผสม');
  String get ingredientEditorEditTitle =>
      _t('Edit Ingredient', 'แก้ไขส่วนผสม');
  String get ingredientNameLabel => _t('INGREDIENT NAME', 'ชื่อส่วนผสม');
  String get ingredientNameHint =>
      _t('Enter ingredient name', 'กรอกชื่อส่วนผสม');
  String get ingredientTargetLabel =>
      _t('TARGET WEIGHT (g)', 'น้ำหนักเป้าหมาย (g)');
  String get ingredientBelowLabel =>
      _t('BELOW TOL (g)', 'ต่ำกว่าได้ (g)');
  String get ingredientAboveLabel =>
      _t('ABOVE TOL (g)', 'เกินได้ (g)');
  String get ingredientRangePreview =>
      _t('ACCEPTABLE RANGE', 'ช่วงน้ำหนักที่ยอมรับได้');
  String get ingredientSave => _t('Save ingredient', 'บันทึกส่วนผสม');
  String get ingredientRemove => _t('Remove ingredient', 'ลบส่วนผสม');
  String get ingredientRangeIncomplete => _t(
        'Enter target, allowed below, and allowed above to preview range',
        'กรอกเป้าหมาย ค่าต่ำกว่า และค่าสูงกว่าเพื่อดูช่วงที่ยอมรับได้',
      );
  String toleranceErrorText(ToleranceValidationError error) {
    switch (error) {
      case ToleranceValidationError.emptyName:
        return _t('Enter an ingredient name.', 'กรุณากรอกชื่อส่วนผสม');
      case ToleranceValidationError.missingTarget:
        return _t('Enter target weight.', 'กรุณากรอกน้ำหนักเป้าหมาย');
      case ToleranceValidationError.invalidTarget:
        return _t(
          'Target weight must be greater than 0.',
          'น้ำหนักเป้าหมายต้องมากกว่า 0',
        );
      case ToleranceValidationError.missingBelow:
        return _t(
          'Set allowed below tolerance (enter 0 for exact).',
          'กรุณากำหนดค่าต่ำกว่าที่ยอมรับได้ (กรอก 0 หากไม่ยอมให้ต่ำกว่า)',
        );
      case ToleranceValidationError.negativeBelow:
        return _t(
          'Allowed below cannot be negative.',
          'ค่าต่ำกว่าที่ยอมรับได้ต้องไม่ติดลบ',
        );
      case ToleranceValidationError.missingAbove:
        return _t(
          'Set allowed above tolerance (enter 0 for exact).',
          'กรุณากำหนดค่าเกินที่ยอมรับได้ (กรอก 0 หากไม่ยอมให้เกิน)',
        );
      case ToleranceValidationError.negativeAbove:
        return _t(
          'Allowed above cannot be negative.',
          'ค่าเกินที่ยอมรับได้ต้องไม่ติดลบ',
        );
      case ToleranceValidationError.negativeMinimum:
        return _t(
          'Minimum allowed (Target − Below) cannot be negative.',
          'ค่าน้ำหนักต่ำสุดที่ยอมรับได้ (เป้าหมาย − ต่ำกว่า) ต้องไม่ติดลบ',
        );
    }
  }

  // Tolerance statuses
  String toleranceStatusLabel(ToleranceStatus status) {
    switch (status) {
      case ToleranceStatus.belowRange:
        return _t('BELOW RANGE', 'ต่ำกว่าช่วง');
      case ToleranceStatus.withinRange:
        return _t('WITHIN RANGE', 'อยู่ในช่วง');
      case ToleranceStatus.exactTarget:
        return _t('EXACT TARGET', 'ตรงเป้าหมาย');
      case ToleranceStatus.aboveRange:
        return _t('ABOVE RANGE', 'เกินช่วงที่กำหนด');
    }
  }

  // Live Weighing Screen
  String get weighPlaceContainerTitle =>
      _t('Place container & tare', 'วางภาชนะแล้วกด TARE');
  String get weighPlaceContainerBody => _t(
        'Place your cup or glass on the scale, then press TARE to save the initial baseline. You do not need to tare between ingredients.',
        'วางภาชนะบนเครื่องชั่ง แล้วกด TARE เพื่อบันทึกน้ำหนักเริ่มต้น ไม่จำเป็นต้องกด TARE ซ้ำระหว่างส่วนผสม',
      );
  String get weighTareButton => _t('TARE & START', 'TARE และเริ่มชั่ง');
  String get weighNoTareReminder => _t(
        'No tare needed between steps — cumulative difference is calculated automatically.',
        'ไม่ต้อง TARE ระหว่างส่วนผสม ระบบคำนวณน้ำหนักส่วนต่างให้อัตโนมัติ',
      );
  String get weighLiveLabel => _t('INGREDIENT WEIGHT', 'น้ำหนักส่วนผสมนี้');
  String get weighCumulativeLabel => _t('CUMULATIVE', 'น้ำหนักสะสม');
  String get weighReferenceLabel => _t('PREV REF', 'อ้างอิงก่อนหน้า');
  String get weighTargetLabel => _t('TARGET', 'เป้าหมาย');
  String get weighBelowLabel => _t('BELOW', 'ต่ำกว่าได้');
  String get weighAboveLabel => _t('ABOVE', 'เกินได้');
  String get weighMinLabel => _t('MIN', 'ต่ำสุด');
  String get weighMaxLabel => _t('MAX', 'สูงสุด');
  String get weighDiffLabel => _t('DIFF', 'ผลต่าง');
  String get weighNext => _t('NEXT', 'ถัดไป');
  String get weighFinish => _t('FINISH', 'เสร็จสิ้น');
  String get weighBack => _t('BACK', 'ย้อนกลับ');
  String get weighPause => _t('PAUSE', 'พัก');
  String get weighResume => _t('RESUME', 'ทำต่อ');
  String get weighReweigh => _t('REWEIGH', 'ชั่งใหม่');
  String get weighUndo => _t('UNDO', 'เลิกทำ');
  String get weighVoiceOn => _t('Voice ON', 'เสียงเปิด');
  String get weighVoiceOff => _t('Voice OFF', 'เสียงปิด');
  String get weighDemoBadge => _t('DEMO SIM', 'จำลองเดโม');
  String get weighStable => _t('Stable', 'น้ำหนักนิ่ง');
  String get weighUnstable => _t('Stabilizing…', 'กำลังรอให้นิ่ง…');
  String get weighCompletedStep => _t('Completed', 'เสร็จแล้ว');
  String get weighCurrentStep => _t('Current', 'กำลังชั่ง');
  String get weighPendingStep => _t('Pending', 'รอชั่ง');
  String get weighRevisingBadge =>
      _t('REVISING RECORDED STEP', 'กำลังแก้ไขขั้นตอนที่บันทึกแล้ว');
  String get weighSaveRevision => _t('SAVE REVISION', 'บันทึกการแก้ไข');
  String get weighReturnCurrent => _t('Return to current', 'กลับไปขั้นตอนปัจจุบัน');

  String get weighExitTitle => _t('Exit weighing session?', 'ออกจากการชั่ง?');
  String get weighExitBody => _t(
        'Your current in-progress weighing session will not be saved.',
        'ข้อมูลการชั่งที่ยังไม่เสร็จจะไม่ถูกบันทึก',
      );
  String get weighExitConfirm => _t('Exit', 'ออก');

  String get weighConfirmReviseTitle =>
      _t('Edit confirmed step?', 'แก้ไขส่วนผสมที่ยืนยันแล้ว?');
  String weighConfirmReviseBody(String name, double oldWeight) => _t(
        '"$name" was already recorded at ${oldWeight.toStringAsFixed(1)} g. Reweighing will mark this entry as revised and preserve the original reading.',
        '"$name" ถูกบันทึกไว้ที่ ${oldWeight.toStringAsFixed(1)} g แล้ว หากชั่งใหม่ระบบจะบันทึกประวัติการแก้ไขและเก็บค่าเดิมไว้อย่างชัดเจน',
      );
  String get weighConfirmReviseButton => _t('Reweigh step', 'ยืนยันชั่งใหม่');

  String get weighReliabilityUnstable => _t(
        'Weight is fluctuating. Wait for the reading to stabilize before confirming.',
        'น้ำหนักยังแกว่งอยู่ กรุณารอให้น้ำหนักนิ่งก่อนกดยืนยัน',
      );
  String get weighReliabilityNegative => _t(
        'Negative weight change detected. Check the scale or reweigh this step.',
        'ตรวจพบน้ำหนักลดลงติดลบ กรุณาตรวจสอบเครื่องชั่งหรือกดชั่งใหม่',
      );
  String get weighReliabilityRemoved => _t(
        'Unexpected weight removal detected. Confirm container placement before continuing.',
        'ตรวจพบน้ำหนักหายไปกะทันหัน กรุณาตรวจสอบภาชนะบนเครื่องชั่งก่อนทำต่อ',
      );
  String get weighReliabilityDisconnected => _t(
        'Scale disconnected. Reconnect before confirming — stale data will not be used.',
        'เครื่องชั่งขาดการเชื่อมต่อ กรุณาเชื่อมต่อใหม่ก่อนยืนยัน ระบบจะไม่ใช้ค่าเก่า',
      );
  String get weighReliabilityStale => _t(
        'Weight data is stale. Waiting for fresh readings from the scale.',
        'ไม่ได้รับค่าน้ำหนักใหม่จากเครื่องชั่ง กำลังรอข้อมูลสด',
      );

  // Summary & History
  String get recipeSummaryTitle => _t('Recipe Summary', 'สรุปผลการชั่งสูตร');
  String get recipeSummaryTotalWeight => _t('TOTAL WEIGHT', 'น้ำหนักรวม');
  String get recipeSummarySteps => _t('STEPS', 'จำนวนขั้นตอน');
  String get recipeSummaryInRange => _t('ON TARGET', 'อยู่ในช่วง');
  String get recipeSummaryRevised => _t('REVISED', 'มีการแก้ไข');
  String get recipeSummarySnapshotNote => _t(
        'This summary stores the exact targets and tolerances used during this session.',
        'สรุปนี้เก็บค่าเป้าหมายและค่าคลาดเคลื่อนจริงที่ใช้ในครั้งนั้นไว้แยกจากสูตรต้นฉบับ',
      );
  String recipeSummaryOriginalWas(double grams) => _t(
        'Original: ${grams.toStringAsFixed(1)} g',
        'ค่าเดิม: ${grams.toStringAsFixed(1)} g',
      );
  String get recipeSummaryDone => _t('Done', 'เสร็จสิ้น');
  String recipeSessionStatusLabel(RecipeSessionStatus status) {
    switch (status) {
      case RecipeSessionStatus.completed:
        return _t('COMPLETED', 'เสร็จสมบูรณ์');
      case RecipeSessionStatus.partial:
        return _t('PARTIAL', 'บางส่วน');
      case RecipeSessionStatus.cancelled:
        return _t('CANCELLED', 'ยกเลิก');
    }
  }

  String get recipeHistoryTitle =>
      _t('Recipe Scale History', 'ประวัติการชั่งสูตร');
  String get recipeHistoryEmptyTitle =>
      _t('No weighing sessions yet', 'ยังไม่มีประวัติการชั่งสูตร');
  String get recipeHistoryEmptyBody => _t(
        'Complete a recipe weighing session to keep an immutable snapshot here.',
        'ชั่งสูตรให้ครบเพื่อเก็บประวัติย้อนหลังพร้อมค่าเป้าหมายและค่าคลาดเคลื่อนของครั้งนั้น',
      );
  String get recipeHistorySearchHint =>
      _t('Search recipe name…', 'ค้นหาชื่อสูตร…');
  String get ingredientTargetHint => _t('e.g. 150', 'เช่น 150');
  String get demoSimulatorLabel => _t('DEMO SIMULATOR', 'จำลองน้ำหนัก (เดโม)');
  String get demoSimBelow => _t('Below', 'ต่ำกว่า');
  String get demoSimExact => _t('Exact', 'ตรงเป้า');
  String get demoSimAbove => _t('Above', 'เกินเป้า');
  String get recipeHistorySearchEmpty =>
      _t('No matching sessions found.', 'ไม่พบประวัติที่ตรงกับคำค้นหา');
  String get recipeHistoryClearSearch => _t('Clear search', 'ล้างคำค้นหา');
  String get recipeHistoryDeleted =>
      _t('Session deleted', 'ลบประวัติการชั่งแล้ว');
}
