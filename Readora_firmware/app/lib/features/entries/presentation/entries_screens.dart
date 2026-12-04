import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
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
import '../../sessions/data/sessions_repository.dart';
import '../../social/domain/community.dart';
import '../../offline/application/library_outbox.dart';
import '../../offline/presentation/pending_library_actions.dart';
import '../data/entries_repository.dart';
import '../data/recent_searches.dart';
import '../domain/entry_search_query.dart';

part 'notebook_and_search_screens.dart';
part 'entry_compose_screen.dart';
part 'entry_details_screen.dart';
part 'entry_widgets.dart';
