import 'package:flutter/material.dart';

class HeaderComponent extends StatelessWidget {
  final VoidCallback onMenuPressed;
  final VoidCallback onLogoutPressed;

  const HeaderComponent({
    super.key,
    required this.onMenuPressed,
    required this.onLogoutPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 16,
      left: 10,
      right: 10,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: IconButton(
              onPressed: onMenuPressed,
              icon: const Icon(Icons.menu, color: Colors.black, size: 20),
              tooltip: 'Menu',
            ),
          ),

          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: IconButton(
              onPressed: onLogoutPressed,
              icon: const Icon(Icons.logout, color: Colors.red, size: 20),
              tooltip: 'Logout',
            ),
          ),
        ],
      ),
    );
  }
}
