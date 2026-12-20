import '../models/shot.dart';
import '../models/time_series.dart';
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
  String get navHistory => _t('History', 'ประวัติ');
  String get navSettings => _t('Settings', 'ตั้งค่า');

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

  String get liveShotLabel => _t('LIVE SHOT', 'ช็อตสด');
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
    '${dose.toStringAsFixed(1)} g · 1:${ratio.toStringAsFixed(1)} · ${target.toStringAsFixed(1)} g out',
    '${dose.toStringAsFixed(1)} g · 1:${ratio.toStringAsFixed(1)} · ได้ ${target.toStringAsFixed(1)} g',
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
    'เฉลี่ย ${value.toStringAsFixed(1)}s',
  );
  String trendAvgRatio(double value) => _t(
    'Avg 1:${value.toStringAsFixed(1)}',
    'เฉลี่ย 1:${value.toStringAsFixed(1)}',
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
    'Dial in dose and ratio. The target yield updates automatically.',
    'ตั้งปริมาณผงและอัตราส่วน เป้าหมายจะอัปเดตอัตโนมัติ',
  );
  String get doseTitle => _t('Dose', 'ปริมาณผง');
  String get brewRatio => _t('Brew ratio', 'อัตราส่วนชง');
  String get targetYield => _t('TARGET YIELD', 'ปริมาณเป้าหมาย');
  String get updateRecipe => _t('Update recipe', 'อัปเดตสูตร');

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
    'Pinch or drag to zoom & pan · tap for values · double-tap to reset',
    'หุบหรือลากเพื่อซูมและเลื่อน · แตะเพื่อดูค่า · ดับเบิลแตะเพื่อรีเซ็ต',
  );
  String get legendWeight => _t('Weight', 'น้ำหนัก');
  String get legendFlow => _t('Flow', 'ฟลว์');
  String get legendPressure => _t('Pressure', 'ความดัน');
  String get legendTarget => _t('Target range', 'ช่วงเป้าหมาย');
  String get legendCritical => _t('Critical markers', 'จุดวิกฤต');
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
}
