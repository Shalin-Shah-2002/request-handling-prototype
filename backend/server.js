const express = require('express');
const mongoose = require('mongoose');
const cors = require('cors');
const http = require('http');
const socketIo = require('socket.io');
require('dotenv').config();

// Import routes
const authRoutes = require('./routes/auth');
const requestRoutes = require('./routes/request');

// Initialize Express app
const app = express();
const server = http.createServer(app);

// Initialize Socket.IO for real-time updates
const io = socketIo(server, {
  cors: {
    origin: "*", // In production, specify your Flutter app's domain
    methods: ["GET", "POST", "PATCH", "DELETE"]
  }
});

// Configuration
const PORT = process.env.PORT || 3000;
const MONGODB_URI = process.env.MONGODB_URI || 'mongodb://localhost:27017/request_workflow';

// Middleware
app.use(cors({
  origin: "*", // In production, specify your Flutter app's domain
  credentials: true
}));

app.use(express.json({ limit: '10mb' }));
app.use(express.urlencoded({ extended: true, limit: '10mb' }));

// Request logging middleware
app.use((req, res, next) => {
  console.log(`${new Date().toISOString()} - ${req.method} ${req.path}`);
  next();
});

// Connect to MongoDB
mongoose.connect(MONGODB_URI, {
  useNewUrlParser: true,
  useUnifiedTopology: true,
})
.then(() => {
  console.log('✅ Connected to MongoDB');
  console.log(`📍 Database: ${MONGODB_URI}`);
})
.catch((error) => {
  console.error('❌ MongoDB connection error:', error);
  process.exit(1);
});

// Socket.IO connection handling
io.on('connection', (socket) => {
  console.log(`🔌 Client connected: ${socket.id}`);
  
  // Join user to their specific room for targeted updates
  socket.on('join', (data) => {
    const { userId, role } = data;
    if (userId && role) {
      socket.join(`user_${userId}`);
      socket.join(`role_${role}`);
      console.log(`👤 User ${userId} (${role}) joined rooms`);
    }
  });
  
  // Handle user leaving rooms
  socket.on('leave', (data) => {
    const { userId, role } = data;
    if (userId && role) {
      socket.leave(`user_${userId}`);
      socket.leave(`role_${role}`);
      console.log(`👋 User ${userId} (${role}) left rooms`);
    }
  });
  
  // Handle disconnection
  socket.on('disconnect', () => {
    console.log(`🔌 Client disconnected: ${socket.id}`);
  });
});

// Make io accessible to routes
app.use((req, res, next) => {
  req.io = io;
  next();
});

// API Routes
app.use('/api/auth', authRoutes);
app.use('/api/requests', requestRoutes);

// Health check endpoint
app.get('/api/health', (req, res) => {
  res.json({
    success: true,
    message: 'Request Workflow API is running',
    timestamp: new Date().toISOString(),
    uptime: process.uptime(),
    environment: process.env.NODE_ENV || 'development'
  });
});

// Root endpoint with API documentation
app.get('/', (req, res) => {
  res.json({
    message: 'Request Handling Workflow API',
    version: '1.0.0',
    documentation: {
      auth: {
        login: 'POST /api/auth/login',
        logout: 'POST /api/auth/logout',
        users: 'GET /api/auth/users',
        receivers: 'GET /api/auth/receivers'
      },
      requests: {
        create: 'POST /api/requests',
        getAll: 'GET /api/requests?role=endUser|receiver&id=userId',
        getById: 'GET /api/requests/:id',
        update: 'PATCH /api/requests/:id',
        updateItem: 'PATCH /api/requests/:id/items/:itemId',
        reassign: 'POST /api/requests/:id/reassign-unavailable',
        stats: 'GET /api/requests/stats/:userId?role=endUser|receiver'
      },
      realtime: {
        connect: 'WebSocket connection on same port',
        events: ['request_created', 'request_updated', 'item_updated']
      }
    }
  });
});

// 404 handler
app.use('*', (req, res) => {
  res.status(404).json({
    success: false,
    message: 'Endpoint not found',
    path: req.originalUrl,
    method: req.method,
    timestamp: new Date().toISOString()
  });
});

// Global error handler
app.use((error, req, res, next) => {
  console.error('❌ Global error:', error);
  
  // Handle mongoose validation errors
  if (error.name === 'ValidationError') {
    const errors = Object.values(error.errors).map(err => err.message);
    return res.status(400).json({
      success: false,
      message: 'Validation Error',
      errors: errors
    });
  }
  
  // Handle mongoose cast errors (invalid ObjectId)
  if (error.name === 'CastError') {
    return res.status(400).json({
      success: false,
      message: 'Invalid ID format'
    });
  }
  
  // Handle duplicate key errors
  if (error.code === 11000) {
    const field = Object.keys(error.keyValue)[0];
    return res.status(400).json({
      success: false,
      message: `${field} already exists`
    });
  }
  
  // Default error response
  res.status(500).json({
    success: false,
    message: 'Internal server error',
    ...(process.env.NODE_ENV === 'development' && { error: error.message })
  });
});

// Helper function to emit real-time updates
function emitRealTimeUpdate(eventType, data) {
  if (!io) return;
  
  try {
    switch (eventType) {
      case 'request_created':
        // Notify all receivers about new request
        io.to('role_receiver').emit('new_request', data);
        // Notify the creator
        if (data.userId) {
          io.to(`user_${data.userId}`).emit('request_created', data);
        }
        break;
        
      case 'request_updated':
        // Notify the request owner
        if (data.userId) {
          io.to(`user_${data.userId}`).emit('request_updated', data);
        }
        // Notify the assigned receiver
        if (data.assignedTo) {
          io.to(`user_${data.assignedTo}`).emit('request_updated', data);
        }
        break;
        
      case 'item_updated':
        // Notify the request owner
        if (data.userId) {
          io.to(`user_${data.userId}`).emit('item_updated', data);
        }
        // Notify the assigned receiver
        if (data.assignedTo) {
          io.to(`user_${data.assignedTo}`).emit('item_updated', data);
        }
        break;
        
      default:
        console.log(`Unknown event type: ${eventType}`);
    }
  } catch (error) {
    console.error('Error emitting real-time update:', error);
  }
}

// Make emitRealTimeUpdate available globally
global.emitRealTimeUpdate = emitRealTimeUpdate;

// Graceful shutdown
process.on('SIGINT', async () => {
  console.log('\n🛑 Shutting down server...');
  
  try {
    await mongoose.connection.close();
    console.log('📦 MongoDB connection closed');
    
    server.close(() => {
      console.log('🌐 HTTP server closed');
      process.exit(0);
    });
  } catch (error) {
    console.error('❌ Error during shutdown:', error);
    process.exit(1);
  }
});

// Start server
server.listen(PORT, () => {
  console.log('\n🚀 Server started successfully!');
  console.log(`📍 Server running on: http://localhost:${PORT}`);
  console.log(`🔗 API Documentation: http://localhost:${PORT}/`);
  console.log(`💫 WebSocket enabled for real-time updates`);
  console.log(`🕒 Started at: ${new Date().toISOString()}`);
  console.log('\n📋 Available endpoints:');
  console.log('   POST /api/auth/login - User login');
  console.log('   GET  /api/auth/receivers - Get active receivers');
  console.log('   POST /api/requests - Create new request');
  console.log('   GET  /api/requests - Get requests by role');
  console.log('   PATCH /api/requests/:id/items/:itemId - Update item status');
  console.log('   GET  /api/health - Health check\n');
});

module.exports = { app, server, io };
