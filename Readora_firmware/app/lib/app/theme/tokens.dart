import 'package:material_ui/material_ui.dart';

abstract final class AppTokens {
  static const storyPreviewWidth = 252.0;
  static const readingNight = Color(0xFF101513);
  static const readingInk = Color(0xFFE9EEEB);
  static const readingMuted = Color(0xFF9AA5A0);
  static const readingRingSize = 278.0;
  static const readingClockSize = 52.0;
  static const readingNightSurface = Color(0xFF1A211E);
  static const readingClockPaused = Color(0xFF929B97);
  static const readingAwayInk = Color(0xFF6B4500);
  static const readingCoverLiterature = Color(0xFF5E6B3A);
  static const readingCoverHistory = Color(0xFF8F7125);
  static const readingCoverAudio = Color(0xFF694E72);
  static const readingCoverRadius = 3.0;
  static const bookCoverSpine = Color(0x26000000);
  static const bookCoverPalette = [
    Color(0xFF2A5C4F),
    Color(0xFF79483F),
    Color(0xFF4C5977),
    Color(0xFF765578),
    Color(0xFF6C5837),
    Color(0xFF3E6564),
    Color(0xFF435237),
    Color(0xFF785437),
  ];
  static const readingAppBarHeight = 64.0;
  static const readingQuickSize = 56.0;
  static const readingSummaryHeight = 154.0;
  static const homeReadingCardHeight = 162.0;
  static const homeSummaryHeight = 136.0;
  static const quoteItalic = TextStyle(
    fontFamily: 'Literata Quote',
    fontSize: 18,
    height: 30 / 18,
    fontStyle: FontStyle.italic,
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
    fontVariations: [FontVariation('opsz', 18), FontVariation('wght', 400)],
  );

  static const isbnCornerExtent = 31.0;
  static const bookFinishToolbar = 40.0;
  static const checkinHeatLight = [
    Color(0xFFFBE9CB),
    Color(0xFFF7D496),
    Color(0xFFF4BE62),
    Color(0xFFF0A92E),
  ];
  static const checkinHeatDark = [
    Color(0xFF514528),
    Color(0xFF886B31),
    Color(0xFFBE903B),
    Color(0xFFF5B544),
  ];

  static const space4 = 4.0;
  static const space8 = 8.0;
  static const space12 = 12.0;
  static const space16 = 16.0;
  static const space24 = 24.0;
  static const space32 = 32.0;
  static const space48 = 48.0;
  static const nfcHeaderIcon = 20.0;
  static const nfcTitleSize = 19.0;
  static const nfcBodySize = 14.0;
  static const nfcSuccessTop = 108.0;
  static const nfcShortcutHeight = 136.0;
  static const nfcCaptionGap = 2.0;
  static const nfcRecipientScrollPadding = 96.0;
  static const space20 = 20.0;
  static const nfcSmallCoverWidth = 40.0;
  static const nfcSmallCoverHeight = 60.0;
  static const nfcBookRowPadding = 6.0;
  static const nfcRowPadding = 10.0;
  static const nfcBottomPadding = 28.0;
  static const nfcCoverWidth = 72.0;
  static const nfcCoverHeight = 108.0;
  static const nfcScrim = Color(0x66101513);
  static const nfcCoverBrown = Color(0xFF784D2E);
  static const nfcCoverTeal = Color(0xFF2E646D);
  static const nfcDangerSoft = Color(0xFFF6DEDB);
  static const nfcLampSoft = Color(0xFFFCEBC6);
  static const nfcLampInk = Color(0xFF6B4500);
  static const authStatusIconRadius = 44.0;
  static const authSplashTitleSize = 30.0;
  static const authSplashRingSize = 100.0;
  static const radiusSm = 8.0;
  static const tapTarget = 48.0;
  static const appBarHeight = 64.0;
  static const uiFont = 'Be Vietnam Pro';
  static const screenTitle = TextStyle(
    fontFamily: uiFont,
    fontSize: 24,
    height: 32 / 24,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
  );
  static const barTitle = TextStyle(
    fontFamily: uiFont,
    fontSize: 19,
    height: 26 / 19,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
  );
  static const panelTitle = TextStyle(
    fontFamily: uiFont,
    fontSize: 16,
    height: 22 / 16,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
  );
  static const bodySmall = TextStyle(
    fontFamily: uiFont,
    fontSize: 14,
    height: 20 / 14,
  );
  static const buttonLabel = TextStyle(
    fontFamily: uiFont,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
  );
  static const radiusMd = 14.0;
  static const radiusPill = 999.0;

  static const googleLightText = Color(0xFF1F1F1F);
  static const googleLightBorder = Color(0xFF747775);
  static const googleDarkSurface = Color(0xFF131314);
  static const googleDarkText = Color(0xFFE3E3E3);
  static const googleDarkBorder = Color(0xFF8E918F);
  static const googleButtonText = TextStyle(
    fontFamily: 'Google Sans',
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w500,
    fontVariations: [FontVariation('wght', 500)],
  );

  static const paper = Color(0xFFF3F4EF);
  static const surface = Color(0xFFFFFFFF);
  static const surface2 = Color(0xFFE9ECE5);
  static const line = Color(0xFFD8DCD3);
  static const ink = Color(0xFF1C2321);
  static const ink2 = Color(0xFF59625E);
  static const primary = Color(0xFF2A5C4F);
  static const primarySoft = Color(0xFFDCE8E2);
  static const onPrimary = Color(0xFFFFFFFF);
  static const lamp = Color(0xFFF0A92E);
  static const danger = Color(0xFFB4372C);

  static const darkPaper = Color(0xFF121715);
  static const darkSurface = Color(0xFF1A201E);
  static const darkSurface2 = Color(0xFF232A27);
  static const darkLine = Color(0xFF2E3633);
  static const darkInk = Color(0xFFE7ECE9);
  static const darkInk2 = Color(0xFFA0AAA5);
  static const darkPrimary = Color(0xFF86C3B0);
  static const darkPrimarySoft = Color(0xFF1F3A33);
  static const darkOnPrimary = Color(0xFF0E1A16);
  static const darkLamp = Color(0xFFF5B544);
  static const darkDanger = Color(0xFFE5867B);
}
