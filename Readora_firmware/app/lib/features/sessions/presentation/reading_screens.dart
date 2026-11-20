import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/tokens.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/strings/app_strings.dart';
import '../../auth/application/auth_providers.dart';
import '../../audio/application/audio_controller.dart';
import '../../books/application/books_providers.dart';
import '../../books/domain/book.dart';
import '../../books/presentation/book_visuals.dart';
import '../../checkin/application/checkin_service.dart';
import '../../devices/data/devices_repository.dart';
import '../../nfc/application/tag_router.dart';
import '../../../core/services/mqtt_service.dart';
import '../data/sessions_repository.dart';
import '../domain/reading_session.dart';

part 'reading_session_screen.dart';
part 'finish_reading_screen.dart';
part 'session_history_screen.dart';
part 'reading_session_widgets.dart';
