import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/request_provider.dart';
import '../../models/request.dart';
import '../../widgets/common_ui.dart' as common_ui;

/// Detailed view of a request with all infor                        common_ui.ItemCard(item: item),on and actions
class RequestDetailScreen extends StatefulWidget {
  final Request request;

  const RequestDetailScreen({
    Key? key,
    required this.request,
  }) : super(key: key);

  @override
  State<RequestDetailScreen> createState() => _RequestDetailScreenState();
}

class _RequestDetailScreenState extends State<RequestDetailScreen> {
  late Request _request;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _request = widget.request;
    _loadRequestDetails();
  }

  /// Load latest request details
  Future<void> _loadRequestDetails() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final requestProvider = context.read<RequestProvider>();
      final authProvider = context.read<AuthProvider>();
      
      // Refresh all user requests to get the latest data
      if (authProvider.currentUser != null) {
        await requestProvider.fetchUserRequests(authProvider.currentUser!.id);
        
        // Find the updated request in the list
        final updatedRequest = requestProvider.userRequests
            .firstWhere((r) => r.id == _request.id, orElse: () => _request);
        
        if (mounted) {
          setState(() {
            _request = updatedRequest;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load request details: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  /// Cancel the request (if user is the creator and status allows)
  Future<void> _cancelRequest() async {
    final authProvider = context.read<AuthProvider>();
    if (_request.user.id != authProvider.currentUser?.id) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You can only cancel your own requests'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (!_request.isPending) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Only pending requests can be cancelled'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Request'),
        content: const Text('Are you sure you want to cancel this request? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('No'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Yes, Cancel'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        final requestProvider = context.read<RequestProvider>();
        await requestProvider.updateRequestStatus(
          requestId: _request.id,
          status: 'cancelled',
          updatedBy: authProvider.currentUser!.id,
          reason: 'Cancelled by user',
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Request cancelled successfully'),
              backgroundColor: Colors.green,
            ),
          );
          Navigator.of(context).pop(); // Go back to list
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to cancel request: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final canCancel = _request.user.id == authProvider.currentUser?.id && _request.isPending;

    return Scaffold(
      appBar: AppBar(
        title: Text(_request.title),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: common_ui.LoadingWidget(),
            )
          else ...[
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _loadRequestDetails,
              tooltip: 'Refresh',
            ),
            if (canCancel)
              IconButton(
                icon: const Icon(Icons.cancel),
                onPressed: _cancelRequest,
                tooltip: 'Cancel Request',
                color: Colors.red,
              ),
          ],
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadRequestDetails,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Request header info
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        common_ui.StatusChip(status: _request.status),
                        Text(
                          'Priority: ${_request.priority.toUpperCase()}',
                          style: TextStyle(
                            color: _getPriorityColor(_request.priority),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _request.title,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    if (_request.description.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        _request.description,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(
                          Icons.person,
                          size: 16,
                          color: Colors.grey[600],
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Created by: ${_request.user.username}',
                          style: TextStyle(color: Colors.grey[600]),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.access_time,
                          size: 16,
                          color: Colors.grey[600],
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Created: ${_formatDateTime(_request.createdAt)}',
                          style: TextStyle(color: Colors.grey[600]),
                        ),
                      ],
                    ),
                    if (_request.updatedAt != _request.createdAt) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.update,
                            size: 16,
                            color: Colors.grey[600],
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Updated: ${_formatDateTime(_request.updatedAt)}',
                            style: TextStyle(color: Colors.grey[600]),
                          ),
                        ],
                      ),
                    ],
                    if (_request.assignedTo != null) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.assignment_ind,
                            size: 16,
                            color: Colors.grey[600],
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Assigned to: ${_request.assignedTo!.username}',
                            style: TextStyle(color: Colors.grey[600]),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Items section
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.inventory_2,
                          color: Theme.of(context).primaryColor,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Items (${_request.items.length})',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_request.items.isEmpty)
                      Text(
                        'No items in this request',
                        style: TextStyle(color: Colors.grey[600]),
                      )
                    else
                      ...List.generate(_request.items.length, (index) {
                        final item = _request.items[index];
                        return common_ui.ItemCard(item: item);
                      }),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Progress summary
            if (_request.items.isNotEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.trending_up,
                            color: Theme.of(context).primaryColor,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Progress Summary',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _buildProgressSummary(),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Build progress summary widget
  Widget _buildProgressSummary() {
    final totalItems = _request.items.length;
    final pendingItems = _request.items.where((item) => item.isPending).length;
    final availableItems = _request.items.where((item) => item.isAvailable).length;
    final notAvailableItems = _request.items.where((item) => item.isNotAvailable).length;

    return Column(
      children: [
        _buildProgressRow('Total Items', totalItems, Colors.blue),
        _buildProgressRow('Pending', pendingItems, Colors.orange),
        _buildProgressRow('Available', availableItems, Colors.green),
        _buildProgressRow('Not Available', notAvailableItems, Colors.red),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: totalItems > 0 ? (availableItems + notAvailableItems) / totalItems : 0,
          backgroundColor: Colors.grey[300],
          valueColor: AlwaysStoppedAnimation<Color>(
            availableItems > notAvailableItems ? Colors.green : Colors.orange,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Progress: ${totalItems > 0 ? ((availableItems + notAvailableItems) / totalItems * 100).toStringAsFixed(1) : 0}%',
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey[600],
          ),
        ),
      ],
    );
  }

  /// Build progress row widget
  Widget _buildProgressRow(String label, int count, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(label),
            ],
          ),
          Text(
            count.toString(),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  /// Get priority color
  Color _getPriorityColor(String priority) {
    switch (priority.toLowerCase()) {
      case 'urgent':
        return Colors.red;
      case 'high':
        return Colors.orange;
      case 'medium':
        return Colors.blue;
      case 'low':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  /// Format DateTime for display
  String _formatDateTime(DateTime dateTime) {
    return '${dateTime.day}/${dateTime.month}/${dateTime.year} ${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
  }
}
