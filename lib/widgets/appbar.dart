import 'dart:developer' as developer;
import 'package:flutter/material.dart';
import 'package:pems/providers/channel_provider.dart';
import 'package:provider/provider.dart';

// A custom AppBar with a background image and a fixed height.
class CustomAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String? title;

  const CustomAppBar({super.key, this.title});

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight * 2);

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final String appBarTitle = title ?? Provider.of<ChannelProvider>(context).selectedChannel?.name ?? "PEMS";

    final double iconSize = (screenWidth * 0.09).clamp(30.0, 40.0);
    final double titleSize = (screenWidth * 0.05).clamp(18.0, 24.0);

    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0.0,
      toolbarHeight: preferredSize.height,
      titleSpacing: 0,
      centerTitle: false,
      automaticallyImplyLeading: false,
      title: Row(
        mainAxisAlignment: MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          IconButton(
            icon: Icon(
              Icons.menu,
              color: Colors.white,
              size: iconSize,
            ),
            onPressed: () {
              developer.log('AppBar menu icon tapped, opening drawer.');
              Scaffold.of(context).openDrawer();
            },
            padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.03),
            constraints: const BoxConstraints(),
            tooltip: 'Open navigation menu',
          ),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                developer.log('AppBar title tapped, opening drawer.');
                Scaffold.of(context).openDrawer();
              },
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  appBarTitle,
                  style: TextStyle(
                    color: Colors.white,
                    fontFamily: 'Poppins',
                    fontSize: titleSize,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ),
            ),
          ),
        ],
      ),
      flexibleSpace: Container(
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage('assets/appBar.png'),
            fit: BoxFit.fill,
          ),
        ),
      ),
    );
  }
}