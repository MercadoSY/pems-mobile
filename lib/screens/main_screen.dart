import 'package:flutter/material.dart';
import 'package:pems/models/app_user.dart';
import 'package:pems/providers/channel_provider.dart';
import 'package:pems/providers/navigation_provider.dart';
import 'package:pems/screens/alertlogspage.dart';
import 'package:pems/screens/homepage.dart';
import 'package:pems/screens/settingspage.dart';
import 'package:pems/screens/summarypage.dart';
import 'package:pems/services/auth_service.dart';
import 'package:pems/widgets/appbar.dart';
import 'package:pems/widgets/sidebar.dart';
import 'package:provider/provider.dart';

// The main shell of the app, managing persistent navigation between pages.
class MainScreen extends StatelessWidget {
  const MainScreen({Key? key}) : super(key: key);

  // List of the main pages to be displayed.
  final List<Widget> _pages = const [
    HomePage(),
    SummaryPage(),
    AlertLogsPage(),
    SettingsPage(),
  ];

  // Determines the AppBar title based on the current user and selected page.
  String _getAppBarTitle(BuildContext context) {
    final navProvider = Provider.of<NavigationProvider>(context);
    final channelProvider = Provider.of<ChannelProvider>(context);
    final authService = Provider.of<AuthService>(context, listen: false);
    final AppUser? currentUser = authService.currentAppUser;

    final int currentIndex = navProvider.selectedIndex;

    // Page-specific titles
    if (currentIndex == 3) { // SettingsPage
      return "Settings";
    }

    if (currentIndex == 2) { // AlertLogsPage
      if (currentUser?.isAdmin == true) {
        return "All Branches";
      } else {
        // For non-admins, show the branch name of the selected house.
        return channelProvider.selectedChannel?.branchName ?? "Alerts";
      }
    }

    // Default title for other pages (Home, Summary)
    return channelProvider.selectedChannel?.name ?? "PEMS";
  }

  @override
  Widget build(BuildContext context) {
    final navProvider = Provider.of<NavigationProvider>(context);

    return WillPopScope(
      onWillPop: () async {
        // If not on the home page, navigate to home on back press.
        if (navProvider.selectedIndex != 0) {
          navProvider.setIndex(0);
          return false; // Prevents the app from exiting.
        }
        // If on the home page, allow the app to exit.
        return true;
      },
      child: Scaffold(
        appBar: CustomAppBar(
          title: _getAppBarTitle(context),
        ),
        drawer: const Sidebar(),
        body: Stack(
          children: _pages.asMap().entries.map((entry) {
            final int index = entry.key;
            final Widget page = entry.value;
            final bool isSelected = index == navProvider.selectedIndex;

            // Use IgnorePointer to prevent interaction with offstage widgets.
            return IgnorePointer(
              ignoring: !isSelected,
              // Animate the opacity for a smooth fade transition.
              child: AnimatedOpacity(
                opacity: isSelected ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeInOut,
                child: page,
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}