import 'package:flutter/material.dart';
import 'package:library_mobile/data/models/book_model.dart';
import 'package:library_mobile/data/models/event_model.dart';
import 'package:library_mobile/data/models/sample_model.dart';
import 'package:library_mobile/features/auth/login_view.dart';
import 'package:library_mobile/features/auth/register_view.dart';
import 'package:library_mobile/features/pegawai/views/pegawai_account_view.dart';
import 'package:library_mobile/features/pegawai/views/pegawai_main_view.dart';
import 'package:library_mobile/features/shared/catalog/views/catalog_view.dart';
import 'package:library_mobile/features/shared/detail/views/detail_view.dart';
import 'package:library_mobile/features/user/book_reservation/views/book_reservations_view.dart';
import 'package:library_mobile/features/user/events/views/event_detail_view.dart';
import 'package:library_mobile/features/user/events/views/events_view.dart';
import 'package:library_mobile/features/user/friends/views/friends_view.dart';
import 'package:library_mobile/features/user/home/views/home_view.dart';
import 'package:library_mobile/features/user/main/views/main_view.dart';
import 'package:library_mobile/features/user/map/views/map_view.dart';
import 'package:library_mobile/features/user/notifications/views/notifications_view.dart';
import 'package:library_mobile/features/user/profile/views/edit_profile_view.dart';
import 'package:library_mobile/features/user/profile/views/library_location_detail_view.dart';
import 'package:library_mobile/features/user/profile/views/reading_history_view.dart';
import 'package:library_mobile/features/user/reservation/views/reservation_view.dart';
import 'package:library_mobile/features/user/rooms/views/rooms_view.dart';
import 'package:library_mobile/features/user/saved/views/saved_view.dart';

class AppRoutes {
  AppRoutes._();

  static const String main = '/';
  static const String login = '/login';
  static const String register = '/register';
  static const String editProfile = '/edit-profile';
  static const String pegawai = '/pegawai';
  static const String pegawaiAccount = '/pegawai-account';
  static const String home = '/home';
  static const String catalog = '/catalog';
  static const String saved = '/saved';
  static const String detail = '/detail';
  static const String profile = '/profile';
  static const String rooms = '/rooms';
  static const String reservation = '/reservation';
  static const String bookReservations = '/book-reservations';
  static const String events = '/events';
  static const String eventDetail = '/event-detail';
  static const String map = '/map';
  static const String friends = '/friends';
  static const String notifications = '/notifications';
  static const String readingHistory = '/reading-history';
  static const String locationDetail = '/location-detail';

  // Handler rute bernama
  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case main:
        return MaterialPageRoute(
          builder: (_) => const MainView(),
          settings: settings,
        );

      case login:
        final notice = settings.arguments is String
            ? settings.arguments as String
            : null;
        return MaterialPageRoute(
          builder: (_) => LoginView(notice: notice),
          settings: settings,
        );

      case register:
        // Username yang baru didaftarkan dikirim balik ke halaman login
        return MaterialPageRoute<String>(
          builder: (_) => const RegisterView(),
          settings: settings,
        );

      case editProfile:
        return MaterialPageRoute(
          builder: (_) => const EditProfileView(),
          settings: settings,
        );

      case pegawai:
        return MaterialPageRoute(
          builder: (_) => const PegawaiMainView(),
          settings: settings,
        );

      case pegawaiAccount:
        return MaterialPageRoute(
          builder: (_) => const PegawaiAccountView(),
          settings: settings,
        );

      case home:
        return MaterialPageRoute(
          builder: (_) => const HomeView(),
          settings: settings,
        );

      case catalog:
        return MaterialPageRoute(
          builder: (_) => const CatalogView(),
          settings: settings,
        );

      case saved:
        return MaterialPageRoute(
          builder: (_) => const SavedView(),
          settings: settings,
        );

      case detail:
        final args = settings.arguments;
        return MaterialPageRoute(
          builder: (_) => DetailView(
            bookModel: args is BookModel ? args : null,
            book: args is SampleModel ? args : null,
          ),
          settings: settings,
        );

      case profile:
        return MaterialPageRoute(
          builder: (_) => const MainView(initialIndex: 3),
          settings: settings,
        );

      case rooms:
        return MaterialPageRoute(
          builder: (_) => const RoomsView(),
          settings: settings,
        );

      case bookReservations:
        return MaterialPageRoute(
          builder: (_) => const BookReservationsView(),
          settings: settings,
        );

      case reservation:
        return MaterialPageRoute(
          builder: (_) => const ReservationView(),
          settings: settings,
        );

      case events:
        return MaterialPageRoute(
          builder: (_) => const EventsView(),
          settings: settings,
        );

      case eventDetail:
        final event = settings.arguments as EventItem?;
        return MaterialPageRoute(
          builder: (_) => EventDetailView(event: event),
          settings: settings,
          
        );
        case map:
        return MaterialPageRoute(
          builder: (_) => const MapView(),
          settings: settings,
        );

      case friends:
        final initialTab = settings.arguments is int
            ? settings.arguments as int
            : 0;
        return MaterialPageRoute(
          builder: (_) => FriendsView(initialTab: initialTab),
          settings: settings,
        );

      case notifications:
        return MaterialPageRoute(
          builder: (_) => const NotificationsView(),
          settings: settings,
        );
        case readingHistory:
        return MaterialPageRoute(
          builder: (_) => const ReadingHistoryView(),
          settings: settings,
        );

      case locationDetail:
        return MaterialPageRoute(
          builder: (_) => const LibraryLocationDetailView(),
          settings: settings,
        );

      default:
        return MaterialPageRoute(
          builder: (_) => Scaffold(
            appBar: AppBar(title: const Text('Halaman Tidak Ditemukan')),
            body: Center(child: Text('Rute ${settings.name} tidak terdaftar.')),
          ),
        );
    }
  }
}
