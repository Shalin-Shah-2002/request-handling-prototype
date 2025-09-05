import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/request_provider.dart';
import '../../services/websocket_service.dart';
import '../../widgets/common_ui.dart' as common_ui;
import '../../models/request.dart';
import '../login_screen.dart';

/// Home screen for receivers to view and process assigned requests
class ReceiverHomeScreen extends StatefulWidget {
  const ReceiverHomeScreen({Key? key}) : super(key: key);

  @override
  State<ReceiverHomeScreen> createState() => _ReceiverHomeScreenState();
}

class _ReceiverHomeScreenState extends State<ReceiverHomeScreen>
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
      
      // Fetch assigned requests
      await requestProvider.fetchAssignedRequests(authProvider.userId);
      
      // Fetch user statistics
      await requestProvider.fetchUserStats(authProvider.userId, 'receiver');
    }
  }

  /// Setup real-time updates
  void _setupRealTimeUpdates() {
    initRealTimeUpdates(
      onNewRequest: (request) {
        if (mounted) {
          common_ui.SnackBarHelper.showInfo(
            context, 
            'New request assigned: "${request.title}"'
          );
        }
      },
      onRequestUpdated: (request) {
        if (mounted) {
          common_ui.SnackBarHelper.showInfo(
            context, 
            'Request "${request.title}" has been updated'
          );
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

  /// Navigate to request detail screen for processing
  void _navigateToRequestDetail(Request request) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => _RequestProcessingScreen(request: request),
      ),
    ).then((_) {
      // Refresh requests after processing
      _handleRefresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Assigned Requests'),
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
          
          // User menu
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
                    leading: const Icon(Icons.admin_panel_settings),
                    title: Text(authProvider.userDisplayName),
                    subtitle: const Text('Receiver'),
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
                      'Assigned',
                      stats?['total']?.toString() ?? '0',
                      Icons.assignment_ind,
                    ),
                    _buildStatCard(
                      'Pending',
                      stats?['pending']?.toString() ?? '0',
                      Icons.schedule,
                      color: Colors.orange,
                    ),
                    _buildStatCard(
                      'Processed',
                      ((stats?['confirmed'] ?? 0) + (stats?['partially_fulfilled'] ?? 0)).toString(),
                      Icons.check_circle,
                      color: Colors.green,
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
            return const common_ui.LoadingWidget(message: 'Loading assigned requests...');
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

          final requests = requestProvider.assignedRequests;

          if (requests.isEmpty) {
            return common_ui.EmptyStateWidget(
              title: 'No Assigned Requests',
              subtitle: 'New requests will appear here when assigned to you',
              icon: Icons.assignment_outlined,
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
                // All assigned requests
                _buildRequestsList(requests, 'All Requests'),
                
                // Pending requests (need processing)
                _buildRequestsList(
                  requests.where((r) => r.isPending).toList(),
                  'Need Processing',
                ),
                
                // Processed requests
                _buildRequestsList(
                  requests.where((r) => r.isConfirmed || r.isPartiallyFulfilled).toList(),
                  'Processed',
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
            icon: Icon(Icons.pending_actions),
            label: 'Pending',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.done_all),
            label: 'Processed',
          ),
        ],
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
        subtitle: title.contains('Pending') 
            ? 'No requests waiting for processing'
            : title.contains('Processed')
                ? 'No completed requests yet'
                : 'No assigned requests yet',
        icon: title.contains('Pending') 
            ? Icons.pending_actions 
            : title.contains('Processed')
                ? Icons.done_all
                : Icons.assignment_outlined,
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: requests.length,
      itemBuilder: (context, index) {
        final request = requests[index];
        return common_ui.RequestCard(
          request: request,
          onTap: () => _navigateToRequestDetail(request),
          showAssignedTo: false, // Don't show assigned to self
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

/// Simple request processing screen for receivers
class _RequestProcessingScreen extends StatefulWidget {
  final Request request;

  const _RequestProcessingScreen({required this.request});

  @override
  State<_RequestProcessingScreen> createState() => _RequestProcessingScreenState();
}

class _RequestProcessingScreenState extends State<_RequestProcessingScreen> {
  bool _isProcessing = false;

  /// Update item status
  Future<void> _updateItemStatus(String itemId, String status, String? notes) async {
    setState(() {
      _isProcessing = true;
    });

    final requestProvider = context.read<RequestProvider>();
    final authProvider = context.read<AuthProvider>();

    final success = await requestProvider.updateItemStatus(
      requestId: widget.request.id,
      itemId: itemId,
      status: status,
      updatedBy: authProvider.userId,
      notes: notes,
    );

    setState(() {
      _isProcessing = false;
    });

    if (!mounted) return;

    if (success) {
      common_ui.SnackBarHelper.showSuccess(
        context, 
        'Item status updated successfully'
      );
      
      // If all items are processed, navigate back
      final updatedRequest = requestProvider.findRequestById(widget.request.id);
      if (updatedRequest?.isCompleted == true) {
        Navigator.pop(context);
      }
    } else {
      common_ui.SnackBarHelper.showError(
        context,
        requestProvider.errorMessage ?? 'Failed to update item status',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Process Request'),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
      ),
      body: Consumer<RequestProvider>(
        builder: (context, requestProvider, child) {
          // Get the latest version of the request
          final currentRequest = requestProvider.findRequestById(widget.request.id) ?? widget.request;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Request header
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                currentRequest.title,
                                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            common_ui.StatusChip(status: currentRequest.status),
                          ],
                        ),
                        if (currentRequest.description.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            currentRequest.description,
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Icon(Icons.person, size: 16, color: Colors.grey[600]),
                            const SizedBox(width: 4),
                            Text(
                              'Requested by: ${currentRequest.user.displayName}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Items section
                Text(
                  'Items to Process (${currentRequest.items.length})',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),

                // Items list
                ...currentRequest.items.map((item) {
                  return common_ui.ItemCard(
                    item: item,
                    canUpdate: item.isPending && !_isProcessing,
                    onStatusUpdate: (status, notes) {
                      _updateItemStatus(item.id, status, notes);
                    },
                  );
                }).toList(),

                const SizedBox(height: 24),

                // Progress summary
                if (currentRequest.items.isNotEmpty) ...[
                  Card(
                    color: Colors.blue[50],
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Processing Summary',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _buildProgressStat(
                                'Pending',
                                currentRequest.pendingItemsCount.toString(),
                                Colors.orange,
                              ),
                              _buildProgressStat(
                                'Available',
                                currentRequest.availableItemsCount.toString(),
                                Colors.green,
                              ),
                              _buildProgressStat(
                                'Unavailable',
                                currentRequest.notAvailableItemsCount.toString(),
                                Colors.red,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          LinearProgressIndicator(
                            value: currentRequest.progressPercentage,
                            backgroundColor: Colors.grey[300],
                            valueColor: AlwaysStoppedAnimation<Color>(
                              currentRequest.progressPercentage == 1.0
                                  ? Colors.green
                                  : Colors.blue,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${(currentRequest.progressPercentage * 100).toInt()}% processed',
                            style: Theme.of(context).textTheme.bodySmall,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],

                if (_isProcessing) ...[
                  const SizedBox(height: 16),
                  const Center(
                    child: CircularProgressIndicator(),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildProgressStat(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: color,
          ),
        ),
      ],
    );
  }
}
