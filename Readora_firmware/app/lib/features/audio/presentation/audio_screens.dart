import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import 'package:readora/features/books/data/genres_repository.dart'
    show genresProvider;

import '../../../app/theme/tokens.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/strings/app_strings.dart';
import '../../../core/utils/vi_normalizer.dart';
import '../../auth/application/auth_providers.dart';
import '../../books/application/books_providers.dart';
import '../../books/domain/book.dart';
import '../../books/domain/book_genres.dart';
import '../../books/presentation/book_visuals.dart';
import '../../entries/data/entries_repository.dart';
import '../../entries/presentation/entries_screens.dart';
import '../../sessions/data/sessions_repository.dart';
import '../../sessions/domain/reading_session.dart';
import '../application/audio_controller.dart';
import '../data/audio_repository.dart';
import '../domain/audio_book_data.dart';

part 'discover_audio_screen.dart';
part 'local_audio_screen.dart';
part 'audio_player_screen.dart';
part 'audio_player_widgets.dart';
