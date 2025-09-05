const express = require('express');
const User = require('../models/User');
const router = express.Router();

/**
 * POST /auth/login
 * Mock login endpoint - creates user if doesn't exist
 * Body: { username: string, role: 'endUser' | 'receiver' }
 * Returns: { success: boolean, user: UserObject, message: string }
 */
router.post('/login', async (req, res) => {
  try {
    const { username, role } = req.body;
    
    // Validate input
    if (!username || !role) {
      return res.status(400).json({
        success: false,
        message: 'Username and role are required'
      });
    }
    
    // Validate role
    if (!['endUser', 'receiver'].includes(role)) {
      return res.status(400).json({
        success: false,
        message: 'Role must be either "endUser" or "receiver"'
      });
    }
    
    // Check if user exists
    let user = await User.findOne({ username: username.toLowerCase() });
    
    if (user) {
      // User exists - verify role matches
      if (user.role !== role) {
        return res.status(400).json({
          success: false,
          message: `User exists with role "${user.role}", cannot login as "${role}"`
        });
      }
      
      // Update last login
      user.lastLogin = new Date();
      await user.save();
      
      return res.json({
        success: true,
        user: {
          id: user._id,
          username: user.username,
          role: user.role,
          displayName: user.displayName,
          lastLogin: user.lastLogin
        },
        message: 'Login successful'
      });
    } else {
      // Create new user
      const displayName = username.charAt(0).toUpperCase() + username.slice(1);
      
      user = new User({
        username: username.toLowerCase(),
        role: role,
        displayName: displayName,
        isActive: role === 'receiver' ? true : true
      });
      
      await user.save();
      
      return res.status(201).json({
        success: true,
        user: {
          id: user._id,
          username: user.username,
          role: user.role,
          displayName: user.displayName,
          lastLogin: user.lastLogin
        },
        message: 'User created and logged in successfully'
      });
    }
    
  } catch (error) {
    console.error('Login error:', error);
    res.status(500).json({
      success: false,
      message: 'Internal server error during login'
    });
  }
});

/**
 * POST /auth/logout
 * Logout endpoint (placeholder for future session management)
 * Body: { userId: string }
 * Returns: { success: boolean, message: string }
 */
router.post('/logout', async (req, res) => {
  try {
    const { userId } = req.body;
    
    if (!userId) {
      return res.status(400).json({
        success: false,
        message: 'User ID is required'
      });
    }
    
    // For now, just acknowledge logout
    // In a real app, you'd invalidate sessions/tokens here
    res.json({
      success: true,
      message: 'Logged out successfully'
    });
    
  } catch (error) {
    console.error('Logout error:', error);
    res.status(500).json({
      success: false,
      message: 'Internal server error during logout'
    });
  }
});

/**
 * GET /auth/users
 * Get all users (for admin purposes or receiver assignment)
 * Query: ?role=endUser|receiver (optional filter)
 * Returns: { success: boolean, users: UserObject[], count: number }
 */
router.get('/users', async (req, res) => {
  try {
    const { role } = req.query;
    
    // Build query filter
    let filter = {};
    if (role && ['endUser', 'receiver'].includes(role)) {
      filter.role = role;
    }
    
    // Get users
    const users = await User.find(filter)
      .select('-__v') // Exclude version field
      .sort({ createdAt: -1 });
    
    res.json({
      success: true,
      users: users.map(user => ({
        id: user._id,
        username: user.username,
        role: user.role,
        displayName: user.displayName,
        isActive: user.isActive,
        lastLogin: user.lastLogin,
        createdAt: user.createdAt
      })),
      count: users.length
    });
    
  } catch (error) {
    console.error('Get users error:', error);
    res.status(500).json({
      success: false,
      message: 'Internal server error fetching users'
    });
  }
});

/**
 * GET /auth/receivers
 * Get all active receivers for request assignment
 * Returns: { success: boolean, receivers: UserObject[], count: number }
 */
router.get('/receivers', async (req, res) => {
  try {
    const receivers = await User.findActiveReceivers()
      .select('_id username displayName lastLogin')
      .sort({ lastLogin: -1 });
    
    res.json({
      success: true,
      receivers: receivers.map(receiver => ({
        id: receiver._id,
        username: receiver.username,
        displayName: receiver.displayName,
        lastLogin: receiver.lastLogin
      })),
      count: receivers.length
    });
    
  } catch (error) {
    console.error('Get receivers error:', error);
    res.status(500).json({
      success: false,
      message: 'Internal server error fetching receivers'
    });
  }
});

/**
 * PATCH /auth/users/:id/status
 * Update user active status (for receivers)
 * Body: { isActive: boolean }
 * Returns: { success: boolean, user: UserObject, message: string }
 */
router.patch('/users/:id/status', async (req, res) => {
  try {
    const { id } = req.params;
    const { isActive } = req.body;
    
    if (typeof isActive !== 'boolean') {
      return res.status(400).json({
        success: false,
        message: 'isActive must be a boolean value'
      });
    }
    
    const user = await User.findById(id);
    if (!user) {
      return res.status(404).json({
        success: false,
        message: 'User not found'
      });
    }
    
    user.isActive = isActive;
    await user.save();
    
    res.json({
      success: true,
      user: {
        id: user._id,
        username: user.username,
        role: user.role,
        displayName: user.displayName,
        isActive: user.isActive
      },
      message: `User ${isActive ? 'activated' : 'deactivated'} successfully`
    });
    
  } catch (error) {
    console.error('Update user status error:', error);
    res.status(500).json({
      success: false,
      message: 'Internal server error updating user status'
    });
  }
});

module.exports = router;
