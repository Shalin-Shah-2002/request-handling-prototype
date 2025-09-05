import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/request_provider.dart';
import '../../services/websocket_service.dart';
import '../../widgets/common_ui.dart' as common_ui;
import '../../models/request.dart';
import '../login_screen.dart';
import 'create_request_screen.dart';
import 'request_detail_screen.dart';

/// Home screen for end users to view and manage their requests
class EndUserHomeScreen extends StatefulWidget {
  const EndUserHomeScreen({Key? key}) : super(key: key);

  @override
  State<EndUserHomeScreen> createState() => _EndUserHomeScreenState();
}

class _EndUserHomeScreenState extends State<EndUserHomeScreen>
    with RealTimeUpdatesMixin {
  final PageController _pageController = PageController();
  int _currentPageIndex = 0;
  bool _isConnected = false;

  @override
  void initState() {
    super.initState();
    _initializeScreen();
    _setupRealTimeUpdates();
  }

  @override
  void dispose() {
    _pageController.dispose();
    disposeRealTimeUpdates();
    super.dispose();
  }

  /// Initialize screen data
  Future<void> _initializeScreen() async {
    final authProvider = context.read<AuthProvider>();
    final requestProvider = context.read<RequestProvider>();

    if (authProvider.currentUser != null) {
      // Initialize request provider
      requestProvider.initialize(authProvider.currentUser!);
      
      // Fetch user's requests
      await requestProvider.fetchUserRequests(authProvider.userId);
      
      // Fetch user statistics
      await requestProvider.fetchUserStats(authProvider.userId, 'endUser');
    }
  }

  /// Setup real-time updates
  void _setupRealTimeUpdates() {
    initRealTimeUpdates(
      onRequestUpdated: (request) {
        if (mounted) {
          common_ui.SnackBarHelper.showInfo(context, 'Request "${request.title}" has been updated');
        }
      },
      onConnectionChanged: (connected) {
        setState(() {
          _isConnected = connected;
        });
      },
    );
    
    // Get initial connection status
    _isConnected = WebSocketService.instance.isConnected;
  }

  /// Handle logout
  Future<void> _handleLogout() async {
    final authProvider = context.read<AuthProvider>();
    final requestProvider = context.read<RequestProvider>();

    // Clear request data
    requestProvider.clearAllRequests();
    
    // Logout
    await authProvider.logout();

    if (!mounted) return;

    // Navigate to login screen
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => const LoginScreen()),
      (route) => false,
    );
  }

  /// Handle refresh
  Future<void> _handleRefresh() async {
    final authProvider = context.read<AuthProvider>();
    final requestProvider = context.read<RequestProvider>();

    if (authProvider.currentUser != null) {
      await requestProvider.refreshRequests(authProvider.currentUser!);
    }
  }

  /// Navigate to create request screen
  void _navigateToCreateRequest() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => const CreateRequestScreen(),
      ),
    );
  }

  /// Navigate to request detail screen
  void _navigateToRequestDetail(Request request) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => RequestDetailScreen(request: request),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Requests'),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          // Connection status
          Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: Center(
              child: common_ui.ConnectionStatusIndicator(
                isConnected: _isConnected,
                onTap: () async {
                  if (!_isConnected) {
                    await WebSocketService.instance.reconnect();
                  }
                },
              ),
            ),
          ),
          
          // Refresh button
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _handleRefresh,
            tooltip: 'Refresh',
          ),
          
          // Logout button
          PopupMenuButton<String>(
            icon: const Icon(Icons.account_circle),
            onSelected: (value) {
              if (value == 'logout') {
                _showLogoutDialog();
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'profile',
                child: Consumer<AuthProvider>(
                  builder: (context, authProvider, child) => ListTile(
                    leading: const Icon(Icons.person),
                    title: Text(authProvider.userDisplayName),
                    subtitle: Text('End User'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'logout',
                child: ListTile(
                  leading: Icon(Icons.logout, color: Colors.red),
                  title: Text('Logout', style: TextStyle(color: Colors.red)),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Consumer<RequestProvider>(
            builder: (context, requestProvider, child) {
              final stats = requestProvider.userStats;
              
              return Container(
                color: Theme.of(context).primaryColor,
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatCard(
                      'Total',
                      stats?['total']?.toString() ?? '0',
                      Icons.assignment,
                    ),
                    _buildStatCard(
                      'Pending',
                      stats?['pending']?.toString() ?? '0',
                      Icons.schedule,
                      color: Colors.orange,
                    ),
                    _buildStatCard(
                      'Confirmed',
                      stats?['confirmed']?.toString() ?? '0',
                      Icons.check_circle,
                      color: Colors.green,
                    ),
                    _buildStatCard(
                      'Partial',
                      stats?['partially_fulfilled']?.toString() ?? '0',
                      Icons.playlist_add_check,
                      color: Colors.blue,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
      
      body: Consumer<RequestProvider>(
        builder: (context, requestProvider, child) {
          if (requestProvider.isLoading) {
            return const common_ui.LoadingWidget(message: 'Loading your requests...');
          }

          if (requestProvider.errorMessage != null) {
            return common_ui.ErrorWidget(
              message: requestProvider.errorMessage!,
              onRetry: () {
                requestProvider.clearError();
                _handleRefresh();
              },
            );
          }

          final requests = requestProvider.userRequests;

          if (requests.isEmpty) {
            return common_ui.EmptyStateWidget(
              title: 'No Requests Yet',
              subtitle: 'Create your first request to get started',
              icon: Icons.assignment_outlined,
              actionText: 'Create Request',
              onAction: _navigateToCreateRequest,
            );
          }

          return RefreshIndicator(
            onRefresh: _handleRefresh,
            child: PageView(
              controller: _pageController,
              onPageChanged: (index) {
                setState(() {
                  _currentPageIndex = index;
                });
              },
              children: [
                // All requests tab
                _buildRequestsList(requests, 'All Requests'),
                
                // Pending requests tab
                _buildRequestsList(
                  requests.where((r) => r.isPending).toList(),
                  'Pending Requests',
                ),
                
                // Completed requests tab
                _buildRequestsList(
                  requests.where((r) => r.isConfirmed || r.isPartiallyFulfilled).toList(),
                  'Completed Requests',
                ),
              ],
            ),
          );
        },
      ),
      
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentPageIndex,
        onTap: (index) {
          setState(() {
            _currentPageIndex = index;
          });
          _pageController.animateToPage(
            index,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
          );
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.list),
            label: 'All',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.schedule),
            label: 'Pending',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.check_circle),
            label: 'Completed',
          ),
        ],
      ),
      
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _navigateToCreateRequest,
        icon: const Icon(Icons.add),
        label: const Text('New Request'),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
      ),
    );
  }

  /// Build stat card widget
  Widget _buildStatCard(String label, String value, IconData icon, {Color? color}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          color: color ?? Colors.white70,
          size: 20,
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  /// Build requests list
  Widget _buildRequestsList(List<Request> requests, String title) {
    if (requests.isEmpty) {
      return common_ui.EmptyStateWidget(
        title: 'No $title',
        subtitle: title == 'All Requests' 
            ? 'Create your first request to get started'
            : 'No requests in this category yet',
        icon: title.contains('Pending') 
            ? Icons.schedule 
            : title.contains('Completed')
                ? Icons.check_circle
                : Icons.assignment_outlined,
        actionText: title == 'All Requests' ? 'Create Request' : null,
        onAction: title == 'All Requests' ? _navigateToCreateRequest : null,
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.only(top: 8, bottom: 80), // Space for FAB
      itemCount: requests.length,
      itemBuilder: (context, index) {
        final request = requests[index];
        return common_ui.RequestCard(
          request: request,
          onTap: () => _navigateToRequestDetail(request),
          showAssignedTo: true,
        );
      },
    );
  }

  /// Show logout confirmation dialog
  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _handleLogout();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
  }
}
