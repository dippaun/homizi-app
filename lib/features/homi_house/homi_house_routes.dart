import 'package:go_router/go_router.dart';
import 'package:homizi/core/routing/sign_in_gate.dart';
import 'package:homizi/features/homi_house/homi_house_chat_screen.dart';
import 'package:homizi/features/homi_house/homi_house_forms.dart';
import 'package:homizi/features/homi_house/homi_house_screen.dart';

/// Paths for the virtual Homi House.
abstract final class HomiHouseRoutes {
  static const mine = '/homi-house';
  static const create = '/homi-house/new';
  static const join = '/homi-house/join';
  static const done = '/homi-house/done';
  static const left = '/homi-house/done?left=1';
  static String view(String id) => '/homi-house/view/$id';
  static String chat(String id) => '/homi-house/chat/$id';
}

List<RouteBase> homiHouseRoutes() => [
  GoRoute(
    path: HomiHouseRoutes.mine,
    builder: (context, state) =>
        guardPrivateRoute(state, const HomiHouseScreen()),
  ),
  GoRoute(
    path: HomiHouseRoutes.create,
    builder: (context, state) =>
        guardPrivateRoute(state, const HomiHouseCreateScreen()),
  ),
  GoRoute(
    path: HomiHouseRoutes.join,
    builder: (context, state) =>
        guardPrivateRoute(state, const HomiHouseJoinScreen()),
  ),
  GoRoute(
    path: HomiHouseRoutes.done,
    builder: (context, state) => guardPrivateRoute(
      state,
      HomiHouseDoneScreen(
        made: state.uri.queryParameters['made'] == '1',
        joined: state.uri.queryParameters['joined'] == '1',
      ),
    ),
  ),
  GoRoute(
    path: '/homi-house/chat/:id',
    builder: (context, state) => guardPrivateRoute(
      state,
      HomiHouseChatScreen(houseId: state.pathParameters['id'] ?? ''),
    ),
  ),
  GoRoute(
    path: '/homi-house/view/:id',
    builder: (context, state) => guardPrivateRoute(
      state,
      HomiHouseScreen(houseId: state.pathParameters['id']),
    ),
  ),
];
