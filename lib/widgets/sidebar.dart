import 'package:flutter/material.dart';
import 'package:marquee/marquee.dart';
import 'package:pems/constants.dart';
import 'package:pems/models/channel_config.dart';
import 'package:pems/providers/channel_provider.dart';
import 'package:pems/providers/navigation_provider.dart';
import 'package:provider/provider.dart';

// The main sidebar widget for navigation and channel selection.
class Sidebar extends StatelessWidget {
  const Sidebar({Key? key}) : super(key: key);

  // Handles the selection of a poultry house (coop).
  void _onCoopSelected(BuildContext context, ChannelConfig coop) async {
    final channelProvider = Provider.of<ChannelProvider>(context, listen: false);
    if (Scaffold.of(context).isDrawerOpen) Navigator.pop(context);

    if (channelProvider.selectedChannel?.docId == coop.docId && channelProvider.selectedChannel?.branchName == coop.branchName) {
      return;
    }
    await channelProvider.changeSelectedChannel(coop);
  }

  @override
  Widget build(BuildContext context) {
    final channelProvider = Provider.of<ChannelProvider>(context);
    final ChannelConfig? selectedCoop = channelProvider.selectedChannel;
    final Map<String, List<ChannelConfig>> coopsByBranch = channelProvider.channelsByBranch;
    final branchNames = coopsByBranch.keys.toList()..sort();
    final screenWidth = MediaQuery.of(context).size.width;
    final isTablet = screenWidth > 600;
    final double scaleFactor = isTablet ? 1.2 : 1.0;

    return Drawer(
      backgroundColor: Colors.white,
      child: Column(
        children: <Widget>[
          SizedBox(
            height: 140 * scaleFactor,
            child: DrawerHeader(
              decoration: const BoxDecoration(color: Colors.white),
              padding: EdgeInsets.fromLTRB(16, 20 * scaleFactor, 16, 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    onTap: () => Navigator.pop(context),
                    customBorder: const CircleBorder(),
                    child: Container(
                      width: 40 * scaleFactor,
                      height: 40 * scaleFactor,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: AppColor.PRIMARY.withOpacity(0.9)),
                      child: Icon(Icons.keyboard_arrow_left_rounded, color: Colors.white, size: 36 * scaleFactor),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: channelProvider.isLoading
                ? const Center(child: CircularProgressIndicator(color: AppColor.PRIMARY))
                : coopsByBranch.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Text("No poultry houses found for your account.", textAlign: TextAlign.center, style: TextStyle(fontSize: 16 * scaleFactor, color: Colors.grey.shade600)),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 12.0),
                        itemCount: branchNames.length,
                        itemBuilder: (context, index) {
                          final branchName = branchNames[index];
                          final coopsInBranch = coopsByBranch[branchName]!;
                          final bool isCurrentlySelectedBranch = coopsInBranch.any((coop) => coop.docId == selectedCoop?.docId && coop.branchName == selectedCoop?.branchName);

                          return _BranchExpansionTile(
                            key: ValueKey(branchName),
                            branchName: branchName,
                            coopsInBranch: coopsInBranch,
                            selectedCoop: selectedCoop,
                            initiallyExpanded: isCurrentlySelectedBranch,
                            onCoopSelected: _onCoopSelected,
                            scaleFactor: scaleFactor,
                          );
                        },
                      ),
          ),
          const Divider(thickness: 1, height: 1, indent: 16, endIndent: 16, color: Colors.black12),
          Padding(
            padding: const EdgeInsets.fromLTRB(12.0, 12.0, 12.0, 24.0),
            child: ListTile(
              leading: Icon(Icons.settings_outlined, color: AppColor.PRIMARY, size: 28 * scaleFactor),
              title: Text('Settings', style: TextStyle(fontSize: 16 * scaleFactor, color: Colors.black.withOpacity(0.8), fontWeight: FontWeight.w500)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.0)),
              onTap: () {
                Navigator.pop(context); // Close the drawer first
                Provider.of<NavigationProvider>(context, listen: false).setIndex(3);
              },
              contentPadding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
            ),
          ),
        ],
      ),
    );
  }
}

// A custom stateful widget for a branch tile with expansion animation.
class _BranchExpansionTile extends StatefulWidget {
  final String branchName;
  final List<ChannelConfig> coopsInBranch;
  final ChannelConfig? selectedCoop;
  final bool initiallyExpanded;
  final void Function(BuildContext, ChannelConfig) onCoopSelected;
  final double scaleFactor;

  const _BranchExpansionTile({
    Key? key,
    required this.branchName,
    required this.coopsInBranch,
    this.selectedCoop,
    required this.initiallyExpanded,
    required this.onCoopSelected,
    required this.scaleFactor,
  }) : super(key: key);

  @override
  _BranchExpansionTileState createState() => _BranchExpansionTileState();
}

class _BranchExpansionTileState extends State<_BranchExpansionTile> {
  late bool _isExpanded;

  @override
  void initState() {
    super.initState();
    _isExpanded = widget.initiallyExpanded;
  }

  @override
  void didUpdateWidget(covariant _BranchExpansionTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedCoop != oldWidget.selectedCoop) {
      if (widget.initiallyExpanded != _isExpanded) {
        setState(() => _isExpanded = widget.initiallyExpanded);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isSelectedBranch = widget.initiallyExpanded;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6.0),
      color: isSelectedBranch ? AppColor.PRIMARY.withOpacity(0.1) : Colors.grey.shade50,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: isSelectedBranch ? AppColor.PRIMARY.withOpacity(0.6) : Colors.grey.shade200, width: isSelectedBranch ? 1.5 : 1.0),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            onTap: () => setState(() => _isExpanded = !_isExpanded),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
            leading: Icon(Icons.location_on_outlined, color: AppColor.PRIMARY, size: 26 * widget.scaleFactor),
            title: Text(widget.branchName, style: TextStyle(fontSize: 16 * widget.scaleFactor, fontWeight: isSelectedBranch ? FontWeight.w800 : FontWeight.w600, color: Colors.black87)),
            trailing: Icon(_isExpanded ? Icons.expand_less : Icons.expand_more, color: isSelectedBranch ? AppColor.PRIMARY : Colors.grey.shade700),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.fastOutSlowIn,
            child: _isExpanded ? _buildCoopList() : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  // Builds the list of poultry houses inside the expandable tile.
  Widget _buildCoopList() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        children: widget.coopsInBranch.map((coop) {
          final bool isSelected = coop.docId == widget.selectedCoop?.docId && coop.branchName == widget.selectedCoop?.branchName;
          final bool hasSensor = coop.hasSensor;

          return Padding(
            padding: const EdgeInsets.only(top: 4.0),
            child: Material(
              color: isSelected ? AppColor.PRIMARY.withOpacity(0.2) : Colors.transparent,
              borderRadius: BorderRadius.circular(10.0),
              child: ListTile(
                onTap: hasSensor ? () => widget.onCoopSelected(context, coop) : null,
                enabled: hasSensor,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.0)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 0),
                leading: Icon(
                  Icons.home_work_outlined,
                  color: isSelected ? AppColor.PRIMARY : (hasSensor ? Colors.grey.shade700 : Colors.grey.shade400),
                  size: 24 * widget.scaleFactor,
                ),
                title: _buildMarqueeTitle(coop.name, isSelected, hasSensor),
                subtitle: hasSensor ? null : Text("(No sensor)", style: TextStyle(fontSize: 12 * widget.scaleFactor, color: Colors.grey.shade600)),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // Builds a title that scrolls if the text overflows.
  Widget _buildMarqueeTitle(String text, bool isSelected, bool hasSensor) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final style = TextStyle(
          fontSize: 15 * widget.scaleFactor,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          color: isSelected ? AppColor.PRIMARY : (hasSensor ? Colors.black.withOpacity(0.75) : Colors.grey.shade500),
        );

        final textPainter = TextPainter(text: TextSpan(text: text, style: style), maxLines: 1, textDirection: TextDirection.ltr)..layout();
        final isOverflowing = textPainter.width > constraints.maxWidth;

        if (isOverflowing) {
          return SizedBox(
            height: textPainter.height,
            child: Marquee(
              text: text,
              style: style,
              velocity: 35.0,
              pauseAfterRound: const Duration(seconds: 2),
              blankSpace: 30.0,
            ),
          );
        } else {
          return Text(text, style: style, overflow: TextOverflow.ellipsis);
        }
      },
    );
  }
}