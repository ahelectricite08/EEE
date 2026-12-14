part of '../home_screen.dart';

mixin _HomeScreenLiveHelpersMixin on _HomeScreenController {
  @override
  void _showLiveStats(BuildContext context) =>
      showLivePublicStatsSheet(context);

  @override
  Future<void> _loadRole() async {
    final roles = await UserService.getCurrentRoles();
    if (!mounted) return;
    setState(() {
      _roles = roles;
      _userRole = UserService.primaryRole(roles);
    });
  }
}
