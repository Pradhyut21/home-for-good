import 'package:mapsreimagined/pages/dashboard_page.dart';
import 'package:mapsreimagined/pages/property_detail_page.dart';
import 'package:mapsreimagined/pages/room_detail_page.dart';
import 'package:mapsreimagined/pages/workspace_page.dart';
import 'package:mapsreimagined/pages/dataset_page.dart';
import 'package:mapsreimagined/pages/add_property_page.dart';
import 'package:mapsreimagined/pages/map_view_page.dart';
import 'package:mapsreimagined/pages/insights_page.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// GoRouter configuration for app navigation
///
/// This uses go_router for declarative routing, which provides:
/// - Type-safe navigation
/// - Deep linking support (web URLs, app links)
/// - Easy route parameters
/// - Navigation guards and redirects
///
/// To add a new route:
/// 1. Add a route constant to AppRoutes below
/// 2. Add a GoRoute to the routes list
/// 3. Navigate using context.go() or context.push()
/// 4. Use context.pop() to go back.
class AppRouter {
  static final GoRouter router = GoRouter(
    initialLocation: AppRoutes.home,
    routes: [
      GoRoute(
        path: AppRoutes.home,
        name: 'home',
        pageBuilder: (context, state) => const NoTransitionPage(child: DashboardPage()),
      ),
      GoRoute(
        path: '/property/:id',
        name: 'property_detail',
        pageBuilder: (context, state) {
          final id = state.pathParameters['id']!;
          return NoTransitionPage(child: PropertyDetailPage(propertyId: id));
        },
      ),
      GoRoute(
        path: '/property/:id/room/:roomId',
        name: 'room_detail',
        pageBuilder: (context, state) {
          final id = state.pathParameters['id']!;
          final roomId = state.pathParameters['roomId']!;
          return NoTransitionPage(child: RoomDetailPage(propertyId: id, roomId: roomId));
        },
      ),
      GoRoute(
        path: '/workspace',
        name: 'workspace',
        pageBuilder: (context, state) => const NoTransitionPage(child: WorkspacePage()),
      ),
      GoRoute(
        path: '/dataset',
        name: 'dataset',
        pageBuilder: (context, state) => const NoTransitionPage(child: DatasetPage()),
      ),
      GoRoute(
        path: '/add',
        name: 'add_property',
        pageBuilder: (context, state) => const NoTransitionPage(child: AddPropertyPage()),
      ),
      GoRoute(
        path: '/map',
        name: 'map_view',
        pageBuilder: (context, state) => const NoTransitionPage(child: MapViewPage()),
      ),
      GoRoute(
        path: '/insights',
        name: 'insights',
        pageBuilder: (context, state) => const NoTransitionPage(child: InsightsPage()),
      ),
    ],
  );
}

/// Route path constants
/// Use these instead of hard-coding route strings
class AppRoutes {
  static const String home = '/';
}
