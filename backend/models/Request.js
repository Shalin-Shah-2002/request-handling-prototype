const mongoose = require('mongoose');

/**
 * Item Schema - represents individual items in a request
 */
const itemSchema = new mongoose.Schema({
  // Item name/description
  name: {
    type: String,
    required: true,
    trim: true,
    maxlength: 200
  },
  
  // Item status: 'pending', 'available', 'not_available'
  status: {
    type: String,
    enum: ['pending', 'available', 'not_available'],
    default: 'pending'
  },
  
  // Quantity requested
  quantity: {
    type: Number,
    default: 1,
    min: 1
  },
  
  // Additional notes for the item
  notes: {
    type: String,
    maxlength: 500,
    default: ''
  },
  
  // When this item was last updated
  lastUpdated: {
    type: Date,
    default: Date.now
  },
  
  // Which receiver updated this item (if any)
  updatedBy: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    default: null
  }
}, {
  _id: true // Each item gets its own ID for easy tracking
});

/**
 * Request Schema - main request entity
 */
const requestSchema = new mongoose.Schema({
  // User who created this request
  userId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    required: true
  },
  
  // Receiver assigned to handle this request
  assignedTo: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    default: null
  },
  
  // Array of items in this request
  items: [itemSchema],
  
  // Overall request status: 'pending', 'confirmed', 'partially_fulfilled', 'cancelled'
  status: {
    type: String,
    enum: ['pending', 'confirmed', 'partially_fulfilled', 'cancelled'],
    default: 'pending'
  },
  
  // Request title/description
  title: {
    type: String,
    required: true,
    trim: true,
    maxlength: 200
  },
  
  // Additional request notes
  description: {
    type: String,
    maxlength: 1000,
    default: ''
  },
  
  // Priority level
  priority: {
    type: String,
    enum: ['low', 'medium', 'high', 'urgent'],
    default: 'medium'
  },
  
  // When user needs this request fulfilled
  dueDate: {
    type: Date,
    default: null
  },
  
  // Track status changes
  statusHistory: [{
    status: {
      type: String,
      required: true
    },
    changedAt: {
      type: Date,
      default: Date.now
    },
    changedBy: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User'
    },
    reason: {
      type: String,
      maxlength: 500
    }
  }],
  
  // When request was completed (all items processed)
  completedAt: {
    type: Date,
    default: null
  }
}, {
  timestamps: true, // Adds createdAt and updatedAt automatically
  
  toJSON: {
    transform: function(doc, ret) {
      delete ret.__v;
      return ret;
    }
  }
});

// Indexes for better query performance
requestSchema.index({ userId: 1, status: 1 });
requestSchema.index({ assignedTo: 1, status: 1 });
requestSchema.index({ createdAt: -1 });
requestSchema.index({ status: 1 });
requestSchema.index({ priority: 1 });

// Virtual to get pending items count
requestSchema.virtual('pendingItemsCount').get(function() {
  return this.items.filter(item => item.status === 'pending').length;
});

// Virtual to get available items count
requestSchema.virtual('availableItemsCount').get(function() {
  return this.items.filter(item => item.status === 'available').length;
});

// Virtual to get unavailable items count
requestSchema.virtual('unavailableItemsCount').get(function() {
  return this.items.filter(item => item.status === 'not_available').length;
});

// Method to calculate and update overall request status
requestSchema.methods.calculateStatus = function() {
  const totalItems = this.items.length;
  const availableItems = this.items.filter(item => item.status === 'available').length;
  const processedItems = this.items.filter(item => item.status !== 'pending').length;
  
  if (totalItems === 0) {
    this.status = 'pending';
  } else if (processedItems === 0) {
    this.status = 'pending';
  } else if (availableItems === totalItems) {
    this.status = 'confirmed';
    this.completedAt = new Date();
  } else if (processedItems === totalItems) {
    this.status = 'partially_fulfilled';
    this.completedAt = new Date();
  } else {
    this.status = 'pending'; // Some items still pending
  }
  
  return this.status;
};

// Method to add status history entry
requestSchema.methods.addStatusHistory = function(newStatus, changedBy, reason = '') {
  this.statusHistory.push({
    status: newStatus,
    changedAt: new Date(),
    changedBy: changedBy,
    reason: reason
  });
};

// Method to assign to a receiver
requestSchema.methods.assignToReceiver = function(receiverId) {
  this.assignedTo = receiverId;
  this.addStatusHistory('pending', receiverId, 'Request assigned to receiver');
};

// Method to update item status
requestSchema.methods.updateItemStatus = function(itemId, newStatus, updatedBy, notes = '') {
  const item = this.items.id(itemId);
  if (item) {
    item.status = newStatus;
    item.lastUpdated = new Date();
    item.updatedBy = updatedBy;
    if (notes) {
      item.notes = notes;
    }
    
    // Recalculate overall status
    const oldStatus = this.status;
    const newOverallStatus = this.calculateStatus();
    
    // Add status history if overall status changed
    if (oldStatus !== newOverallStatus) {
      this.addStatusHistory(newOverallStatus, updatedBy, `Item "${item.name}" marked as ${newStatus}`);
    }
    
    return true;
  }
  return false;
};

// Static method to find requests needing reassignment
requestSchema.statics.findRequestsNeedingReassignment = function() {
  return this.find({
    status: 'partially_fulfilled',
    'items.status': 'not_available'
  }).populate('userId assignedTo');
};

// Pre-save middleware to ensure status is calculated
requestSchema.pre('save', function(next) {
  if (this.isModified('items')) {
    this.calculateStatus();
  }
  next();
});

module.exports = mongoose.model('Request', requestSchema);
