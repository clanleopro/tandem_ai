import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:project_tandem/modules/engineer_dashboard/pages/tabs/assigned_clients.dart';

import '../../../core/constants/app_colors.dart';
import '../controllers/engineer_dashboard_controller.dart';
import '../models/engineer_dashboard_models.dart';
import '../widgets/engineer_header.dart';
import '../widgets/engineer_sidebar.dart';
import 'tabs/engineer_overview_tab.dart';
import 'tabs/my_profile_tab.dart';
import 'tabs/shared_reports_tab.dart';

class EngineerDashboardPage extends StatefulWidget {
  const EngineerDashboardPage({super.key});
  @override
  State<EngineerDashboardPage> createState() => _EngineerDashboardPageState();
}

class _EngineerDashboardPageState extends State<EngineerDashboardPage> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  late final EngineerDashboardController _controller;

  @override
  void initState() {
    super.initState();
    _controller = Get.isRegistered<EngineerDashboardController>()
        ? Get.find<EngineerDashboardController>()
        : Get.put(EngineerDashboardController());
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 1000;
        return Scaffold(
          key: _scaffoldKey,
          backgroundColor: AppColors.workspaceBackground,
          drawer: desktop
              ? null
              : Drawer(
                  child: EngineerSidebar(
                    onItemSelected: () {
                      if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
                        Navigator.of(context).pop();
                      }
                    },
                  ),
                ),
          body: Row(
            children: [
              if (desktop) const EngineerSidebar(),
              Expanded(
                child: Column(
                  children: [
                    EngineerHeader(
                      onOpenDrawer: desktop
                          ? null
                          : () => _scaffoldKey.currentState?.openDrawer(),
                    ),
                    Expanded(
                      child: Obx(
                        () => switch (_controller.currentTab.value) {
                          EngineerTab.overview => const EngineerOverviewTab(),
                          EngineerTab.assignedClients =>
                            const AssignedClientsTab(),
                          EngineerTab.sharedReports => const SharedReportsTab(),
                          EngineerTab.myProfile => const MyProfileTab(),
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
