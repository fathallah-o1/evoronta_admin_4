import 'package:get/get.dart';
import 'package:iforenta_admin_2/controllers/admin_profile_controller.dart';
import 'package:iforenta_admin_2/controllers/driver_details_controller.dart';
import 'package:iforenta_admin_2/controllers/drivers_controller.dart';
import 'package:iforenta_admin_2/controllers/profile_controller.dart';
import 'package:iforenta_admin_2/controllers/receiver_items_controller.dart';
import 'package:iforenta_admin_2/controllers/staff_controller.dart';
import 'package:iforenta_admin_2/controllers/user_details_controller.dart';
import 'package:iforenta_admin_2/controllers/users_controller.dart';
import 'package:iforenta_admin_2/views/categories_view.dart';
import 'package:iforenta_admin_2/views/dashboard_view.dart';
import 'package:iforenta_admin_2/views/driver_details_view.dart';
import 'package:iforenta_admin_2/views/drivers_view.dart';
import 'package:iforenta_admin_2/views/gate/decide_gate.dart';
import 'package:iforenta_admin_2/views/general_info_view.dart';
import 'package:iforenta_admin_2/views/item_comments_view.dart';
import 'package:iforenta_admin_2/views/item_components_view.dart';
import 'package:iforenta_admin_2/views/items_view.dart';
import 'package:iforenta_admin_2/views/login_view.dart';
import 'package:iforenta_admin_2/views/offers_view.dart';
import 'package:iforenta_admin_2/views/orders_view.dart';
import 'package:iforenta_admin_2/views/profile_view.dart';
import 'package:iforenta_admin_2/views/receiver/receiver_assign_page.dart';
import 'package:iforenta_admin_2/views/receiver/receiver_home_view.dart';
import 'package:iforenta_admin_2/views/receiver/receiver_items_view.dart';
import 'package:iforenta_admin_2/views/staff_management_view.dart';
import 'package:iforenta_admin_2/views/user_details_view.dart';
import 'package:iforenta_admin_2/views/users_view.dart' show UsersView;
import '../../controllers/dashboard_controller.dart';
import '../../controllers/orders_controller.dart';
import '../../controllers/categories_controller.dart';
import '../../controllers/items_controller.dart';
import '../../controllers/offers_controller.dart';
import 'app_routes.dart';

class AppPages {
  static const initial = Routes.dashboard;

  static final pages = <GetPage>[
    GetPage(
      name: Routes.dashboard,
      page: () => const DashboardView(),
      binding: BindingsBuilder(() {
        Get.lazyPut<DashboardController>(() => DashboardController());
      }),
    ),
    GetPage(
      name: Routes.orders,
      page: () => const OrdersView(),
      binding: BindingsBuilder(() {
        Get.lazyPut<OrdersController>(() => OrdersController());
      }),
    ),
    GetPage(
      name: Routes.categories,
      page: () => const CategoriesView(),
      binding: BindingsBuilder(() {
        Get.lazyPut<CategoriesController>(() => CategoriesController());
      }),
    ),
    GetPage(
      name: Routes.items,
      page: () => ItemsView(),
      binding: BindingsBuilder(() {
        Get.lazyPut<ItemsController>(() => ItemsController());
      }),
    ),
    GetPage(
      name: Routes.offers,
      page: () => const OffersView(),
      binding: BindingsBuilder(() {
        Get.lazyPut<OffersController>(() => OffersController());
      }),
    ),

    // صفحة تعليقات الصنف
GetPage(
  name: Routes.itemComments,
  page: () {
    final args = Get.arguments;
    final int itemId;
    if (args is int) {
      itemId = args;
    } else if (args is Map && (args['itemId'] is int || args['itemId'] is String)) {
      itemId = int.tryParse('${args['itemId']}') ?? 0;
    } else {
      itemId = 0;
    }
    return ItemCommentsView(itemId: itemId);
  },
),

    // صفحة تعليقات الصنف


    GetPage(
      name: Routes.profile,
      page: () => const ProfileView(),
      binding: BindingsBuilder(() {
        Get.lazyPut<ProfileController>(() => ProfileController());
      }),
    ),
    GetPage(
      name: Routes.users,
      page: () => const UsersView(),
      binding: BindingsBuilder(() {
        Get.lazyPut<UsersController>(() => UsersController());
      }),
    ),
    GetPage(
      name: Routes.drivers,
      page: () => const DriversView(),
      binding: BindingsBuilder(() {
        Get.lazyPut<DriversController>(() => DriversController());
      }),
    ),
    GetPage(name: Routes.login, page: () => const LoginView()),
    GetPage(
      name: Routes.decide,
      page: () => const DecideGate(), // يقرر حسب الجلسة/الدور
    ),
    GetPage(name: Routes.receiverHome, page: () => const ReceiverHomeView()),
    GetPage(
      name: Routes.receiverassign,
      page: () => const ReceiverAssignPage(),
    ),
    GetPage(
      name: '/users/details',
      page: () => const UserDetailsView(),
      binding: BindingsBuilder(() {
        // استلام البارامترات من previous page
        final args = Get.parameters; // أو Get.arguments
        final userId =
            int.tryParse(args['id'] ?? '${Get.arguments?['id'] ?? 0}') ?? 0;
        final initialName = args['name'] ?? Get.arguments?['name'];
        final initialPhone = args['phone'] ?? Get.arguments?['phone'];
        Get.put(
          UserDetailsController(
            userId,
            initialName: initialName,
            initialPhone: initialPhone,
          ),
        );
      }),
    ),
    GetPage(
      name: '/drivers/details',
      page: () => const DriverDetailsView(),
      binding: BindingsBuilder(() {
        final p = Get.parameters;
        final id = int.tryParse(p['id'] ?? '0') ?? 0;
        Get.put(
          DriverDetailsController(
            id,
            initialName: p['name'],
            initialPhone: p['phone'],
          ),
        );
      }),
    ),
    GetPage(
      name: '/admin/staff',
      page: () => const StaffManagementView(),
      binding: BindingsBuilder(() {
        Get.put(StaffController());
      }),
    ),
    GetPage(
      name: '/profile/general',
      page: () => const GeneralInfoView(),
      binding: BindingsBuilder(() {
        Get.put(AdminProfileController());
      }),
    ),

    GetPage(
      name: Routes.itemComponents,
      page: () => const ItemComponentsView(),
    ),
    GetPage(
      name: '/receiver/items',
      page: () => const ReceiverItemsView(),
      binding: BindingsBuilder(() {
        Get.lazyPut<ReceiverItemsController>(() => ReceiverItemsController());
      }),
    ),
  ];
}
