const mongoose = require('mongoose');

/**
 * User Schema for the Request Workflow System
 * Supports two roles: 'endUser' and 'receiver'
 */
const userSchema = new mongoose.Schema({
  // Username for login identification
  username: {
    type: String,
    required: true,
    unique: true,
    trim: true,
    minlength: 3,
    maxlength: 50
  },
  
  // User role - either 'endUser' or 'receiver'
  role: {
    type: String,
    required: true,
    enum: ['endUser', 'receiver'],
    default: 'endUser'
  },
  
  // Display name for UI
  displayName: {
    type: String,
    required: true,
    trim: true,
    maxlength: 100
  },
  
  // Track when user was created
  createdAt: {
    type: Date,
    default: Date.now
  },
  
  // Track last login
  lastLogin: {
    type: Date,
    default: Date.now
  },
  
  // For receivers - track if they're currently active
  isActive: {
    type: Boolean,
    default: true
  }
}, {
  // Add timestamps for automatic createdAt and updatedAt
  timestamps: true,
  
  // Customize JSON output
  toJSON: {
    transform: function(doc, ret) {
      // Remove sensitive fields from JSON response
      delete ret.__v;
      return ret;
    }
  }
});

// Create indexes for better query performance
userSchema.index({ username: 1 });
userSchema.index({ role: 1 });
userSchema.index({ isActive: 1 });

// Instance method to check if user is a receiver
userSchema.methods.isReceiver = function() {
  return this.role === 'receiver';
};

// Instance method to check if user is an end user
userSchema.methods.isEndUser = function() {
  return this.role === 'endUser';
};

// Static method to find active receivers
userSchema.statics.findActiveReceivers = function() {
  return this.find({ role: 'receiver', isActive: true });
};

// Pre-save middleware to update lastLogin
userSchema.pre('save', function(next) {
  if (this.isNew || this.isModified('lastLogin')) {
    this.lastLogin = new Date();
  }
  next();
});

module.exports = mongoose.model('User', userSchema);
