const express = require('express');
const Request = require('../models/Request');
const User = require('../models/User');
const router = express.Router();

/**
 * Helper function to assign request to an available receiver
 */
async function assignToReceiver(request) {
  try {
    const activeReceivers = await User.findActiveReceivers();
    if (activeReceivers.length > 0) {
      // Simple round-robin assignment (you could implement more sophisticated logic)
      const randomReceiver = activeReceivers[Math.floor(Math.random() * activeReceivers.length)];
      request.assignToReceiver(randomReceiver._id);
    } else {
      // Set assignedTo to a placeholder user if no receiver is found
      // You can use a special user ID or a string. Here, we use a string 'unassigned'.
      request.assignedTo = null; // fallback, will be replaced below
    }
  } catch (error) {
    console.error('Error assigning receiver:', error);
    request.assignedTo = null; // fallback, will be replaced below
  }
  // If still null, set to a placeholder object
  if (!request.assignedTo) {
    // Option 1: Use a special string (frontend should handle this)
    // request.assignedTo = 'unassigned';
    // Option 2: Use a placeholder user object (recommended for population)
    request.assignedTo = {
      _id: 'unassigned',
      username: 'unassigned',
      displayName: 'Unassigned',
      role: 'receiver',
    };
  }
}

/**
 * POST /requests
 * Create a new request
 * Body: { userId: string, title: string, description?: string, items: Array<{name, quantity?, notes?}>, priority?: string, dueDate?: string }
 * Returns: { success: boolean, request: RequestObject, message: string }
 */
router.post('/', async (req, res) => {
  try {
    const { userId, title, description, items, priority, dueDate } = req.body;
    
    // Validate required fields
    if (!userId || !title || !items || !Array.isArray(items) || items.length === 0) {
      return res.status(400).json({
        success: false,
        message: 'userId, title, and items array are required'
      });
    }
    
    // Validate user exists
    const user = await User.findById(userId);
    if (!user) {
      return res.status(404).json({
        success: false,
        message: 'User not found'
      });
    }
    
    // Validate items
    for (const item of items) {
      if (!item.name || typeof item.name !== 'string') {
        return res.status(400).json({
          success: false,
          message: 'Each item must have a valid name'
        });
      }
    }
    
    // Create new request
    const newRequest = new Request({
      userId: userId,
      title: title.trim(),
      description: description ? description.trim() : '',
      priority: priority || 'medium',
      dueDate: dueDate ? new Date(dueDate) : null,
      items: items.map(item => ({
        name: item.name.trim(),
        quantity: item.quantity || 1,
        notes: item.notes ? item.notes.trim() : '',
        status: 'pending'
      }))
    });
    
    // Add initial status history
    newRequest.addStatusHistory('pending', userId, 'Request created');
    
    // Try to assign to a receiver
    await assignToReceiver(newRequest);
    
    // Save request
    await newRequest.save();
    
    // Populate user and assignedTo fields for response
    await newRequest.populate(['userId', 'assignedTo']);
    
    res.status(201).json({
      success: true,
      request: newRequest,
      message: 'Request created successfully'
    });
    
  } catch (error) {
    console.error('Create request error:', error);
    res.status(500).json({
      success: false,
      message: 'Internal server error creating request'
    });
  }
});

/**
 * GET /requests
 * Get requests based on role and user ID
 * Query: ?role=endUser|receiver&id=userId&status=pending|confirmed|partially_fulfilled&page=1&limit=10
 * Returns: { success: boolean, requests: RequestObject[], pagination: Object, count: number }
 */
router.get('/', async (req, res) => {
  try {
    const { role, id, status, page = 1, limit = 10 } = req.query;
    
    // Validate required parameters
    if (!role || !id) {
      return res.status(400).json({
        success: false,
        message: 'role and id parameters are required'
      });
    }
    
    if (!['endUser', 'receiver'].includes(role)) {
      return res.status(400).json({
        success: false,
        message: 'role must be either "endUser" or "receiver"'
      });
    }
    
    // Build query filter
    let filter = {};
    
    if (role === 'endUser') {
      filter.userId = id;
    } else if (role === 'receiver') {
      filter.assignedTo = id;
    }
    
    // Add status filter if provided
    if (status && ['pending', 'confirmed', 'partially_fulfilled', 'cancelled'].includes(status)) {
      filter.status = status;
    }
    
    // Calculate pagination
    const pageNum = parseInt(page) || 1;
    const limitNum = parseInt(limit) || 10;
    const skip = (pageNum - 1) * limitNum;
    
    // Get total count for pagination
    const totalCount = await Request.countDocuments(filter);
    
    // Get requests with pagination
    const requests = await Request.find(filter)
      .populate('userId', 'username displayName role')
      .populate('assignedTo', 'username displayName')
      .populate('items.updatedBy', 'username displayName')
      .sort({ createdAt: -1 })
      .skip(skip)
      .limit(limitNum);
    
    // Calculate pagination info
    const totalPages = Math.ceil(totalCount / limitNum);
    const hasNextPage = pageNum < totalPages;
    const hasPrevPage = pageNum > 1;
    
    res.json({
      success: true,
      requests: requests,
      pagination: {
        currentPage: pageNum,
        totalPages: totalPages,
        totalCount: totalCount,
        limit: limitNum,
        hasNextPage: hasNextPage,
        hasPrevPage: hasPrevPage
      },
      count: requests.length
    });
    
  } catch (error) {
    console.error('Get requests error:', error);
    res.status(500).json({
      success: false,
      message: 'Internal server error fetching requests'
    });
  }
});

/**
 * GET /requests/:id
 * Get a specific request by ID
 * Returns: { success: boolean, request: RequestObject, message?: string }
 */
router.get('/:id', async (req, res) => {
  try {
    const { id } = req.params;
    
    const request = await Request.findById(id)
      .populate('userId', 'username displayName role')
      .populate('assignedTo', 'username displayName')
      .populate('items.updatedBy', 'username displayName')
      .populate('statusHistory.changedBy', 'username displayName');
    
    if (!request) {
      return res.status(404).json({
        success: false,
        message: 'Request not found'
      });
    }
    
    res.json({
      success: true,
      request: request
    });
    
  } catch (error) {
    console.error('Get request error:', error);
    res.status(500).json({
      success: false,
      message: 'Internal server error fetching request'
    });
  }
});

/**
 * PATCH /requests/:id
 * Update request status or assign receiver
 * Body: { action: 'assign' | 'updateStatus', receiverId?: string, status?: string, reason?: string, updatedBy: string }
 * Returns: { success: boolean, request: RequestObject, message: string }
 */
router.patch('/:id', async (req, res) => {
  try {
    const { id } = req.params;
    const { action, receiverId, status, reason, updatedBy } = req.body;
    
    const request = await Request.findById(id);
    if (!request) {
      return res.status(404).json({
        success: false,
        message: 'Request not found'
      });
    }
    
    if (action === 'assign' && receiverId) {
      // Assign request to a receiver
      const receiver = await User.findById(receiverId);
      if (!receiver || receiver.role !== 'receiver') {
        return res.status(400).json({
          success: false,
          message: 'Invalid receiver ID'
        });
      }
      
      request.assignToReceiver(receiverId);
      await request.save();
      
      await request.populate(['userId', 'assignedTo']);
      
      return res.json({
        success: true,
        request: request,
        message: 'Request assigned successfully'
      });
      
    } else if (action === 'updateStatus' && status) {
      // Update overall request status
      const oldStatus = request.status;
      request.status = status;
      
      if (updatedBy) {
        request.addStatusHistory(status, updatedBy, reason || 'Status updated');
      }
      
      if (status === 'cancelled') {
        request.completedAt = new Date();
      }
      
      await request.save();
      await request.populate(['userId', 'assignedTo']);
      
      return res.json({
        success: true,
        request: request,
        message: `Request status updated from ${oldStatus} to ${status}`
      });
      
    } else {
      return res.status(400).json({
        success: false,
        message: 'Invalid action or missing required fields'
      });
    }
    
  } catch (error) {
    console.error('Update request error:', error);
    res.status(500).json({
      success: false,
      message: 'Internal server error updating request'
    });
  }
});

/**
 * PATCH /requests/:id/items/:itemId
 * Update individual item status (Available / Not Available)
 * Body: { status: 'available' | 'not_available', updatedBy: string, notes?: string }
 * Returns: { success: boolean, request: RequestObject, message: string }
 */
router.patch('/:id/items/:itemId', async (req, res) => {
  try {
    const { id, itemId } = req.params;
    const { status, updatedBy, notes } = req.body;
    
    // Validate input
    if (!status || !['available', 'not_available'].includes(status)) {
      return res.status(400).json({
        success: false,
        message: 'status must be either "available" or "not_available"'
      });
    }
    
    if (!updatedBy) {
      return res.status(400).json({
        success: false,
        message: 'updatedBy is required'
      });
    }
    
    // Find request
    const request = await Request.findById(id);
    if (!request) {
      return res.status(404).json({
        success: false,
        message: 'Request not found'
      });
    }
    
    // Verify updater is a receiver
    const updater = await User.findById(updatedBy);
    if (!updater || updater.role !== 'receiver') {
      return res.status(403).json({
        success: false,
        message: 'Only receivers can update item status'
      });
    }
    
    // Update item status
    const itemUpdated = request.updateItemStatus(itemId, status, updatedBy, notes);
    
    if (!itemUpdated) {
      return res.status(404).json({
        success: false,
        message: 'Item not found in request'
      });
    }
    
    // Save request
    await request.save();
    
    // Populate for response
    await request.populate(['userId', 'assignedTo', 'items.updatedBy']);
    
    // Check if we need to create new requests for unavailable items
    if (status === 'not_available' && request.status === 'partially_fulfilled') {
      // In a real system, you might create new requests for unavailable items
      // For now, we'll just log this for demonstration
      console.log(`Item ${itemId} marked as not available. Consider reassigning.`);
    }
    
    res.json({
      success: true,
      request: request,
      message: `Item status updated to ${status}`
    });
    
  } catch (error) {
    console.error('Update item status error:', error);
    res.status(500).json({
      success: false,
      message: 'Internal server error updating item status'
    });
  }
});

/**
 * POST /requests/:id/reassign-unavailable
 * Create new requests for items marked as not available
 * Body: { updatedBy: string }
 * Returns: { success: boolean, newRequests: RequestObject[], message: string }
 */
router.post('/:id/reassign-unavailable', async (req, res) => {
  try {
    const { id } = req.params;
    const { updatedBy } = req.body;
    
    const request = await Request.findById(id).populate('userId');
    if (!request) {
      return res.status(404).json({
        success: false,
        message: 'Request not found'
      });
    }
    
    // Find unavailable items
    const unavailableItems = request.items.filter(item => item.status === 'not_available');
    
    if (unavailableItems.length === 0) {
      return res.status(400).json({
        success: false,
        message: 'No unavailable items to reassign'
      });
    }
    
    const newRequests = [];
    
    // Create new request for unavailable items
    if (unavailableItems.length > 0) {
      const newRequest = new Request({
        userId: request.userId._id,
        title: `${request.title} - Reassigned Items`,
        description: `Items reassigned from request #${request._id} due to unavailability`,
        priority: request.priority,
        items: unavailableItems.map(item => ({
          name: item.name,
          quantity: item.quantity,
          notes: `Reassigned: ${item.notes}`,
          status: 'pending'
        }))
      });
      
      newRequest.addStatusHistory('pending', updatedBy, 'Request created from reassigned items');
      
      // Try to assign to a different receiver
      await assignToReceiver(newRequest);
      
      await newRequest.save();
      await newRequest.populate(['userId', 'assignedTo']);
      
      newRequests.push(newRequest);
    }
    
    res.json({
      success: true,
      newRequests: newRequests,
      message: `${unavailableItems.length} unavailable items reassigned to new request(s)`
    });
    
  } catch (error) {
    console.error('Reassign unavailable items error:', error);
    res.status(500).json({
      success: false,
      message: 'Internal server error reassigning items'
    });
  }
});

/**
 * GET /requests/stats/:userId
 * Get request statistics for a user
 * Returns: { success: boolean, stats: Object }
 */
router.get('/stats/:userId', async (req, res) => {
  try {
    const { userId } = req.params;
    const { role } = req.query;
    
    let filter = {};
    if (role === 'endUser') {
      filter.userId = userId;
    } else if (role === 'receiver') {
      filter.assignedTo = userId;
    } else {
      return res.status(400).json({
        success: false,
        message: 'role parameter is required'
      });
    }
    
    const stats = await Request.aggregate([
      { $match: filter },
      {
        $group: {
          _id: '$status',
          count: { $sum: 1 }
        }
      }
    ]);
    
    // Format stats
    const formattedStats = {
      pending: 0,
      confirmed: 0,
      partially_fulfilled: 0,
      cancelled: 0,
      total: 0
    };
    
    stats.forEach(stat => {
      formattedStats[stat._id] = stat.count;
      formattedStats.total += stat.count;
    });
    
    res.json({
      success: true,
      stats: formattedStats
    });
    
  } catch (error) {
    console.error('Get stats error:', error);
    res.status(500).json({
      success: false,
      message: 'Internal server error fetching stats'
    });
  }
});

module.exports = router;
