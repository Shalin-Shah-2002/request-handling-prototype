# Request Handling Workflow - Backend API

A Node.js + Express + MongoDB backend for managing request workflows between end users and receivers.

## 📋 Features

- **Role-based Authentication**: Support for End Users and Receivers
- **Request Management**: Create, view, and update requests with multiple items
- **Item Status Tracking**: Available, Not Available, Pending states
- **Real-time Updates**: WebSocket support for live status updates
- **Automatic Assignment**: Auto-assign requests to available receivers
- **Status Calculation**: Automatic request status calculation (Pending, Confirmed, Partially Fulfilled)
- **Reassignment Logic**: Handle unavailable items with reassignment capability

## 🚀 Quick Start

### Prerequisites
- Node.js (v14 or higher)
- MongoDB (local installation or MongoDB Atlas)

### Installation

1. **Install Dependencies**
   ```bash
   cd backend
   npm install
   ```

2. **Configure Environment**
   Create a `.env` file or use the existing one:
   ```env
   MONGODB_URI=mongodb://localhost:27017/request_workflow
   PORT=3000
   NODE_ENV=development
   ```

3. **Start MongoDB**
   - **Local MongoDB**: Start your local MongoDB service
   - **MongoDB Atlas**: Update MONGODB_URI in .env with your Atlas connection string

4. **Run the Server**
   ```bash
   npm start
   # or for development with auto-restart:
   npm run dev
   ```

5. **Verify Installation**
   Open http://localhost:3000 to see API documentation

## 📚 API Endpoints

### Authentication
- `POST /api/auth/login` - User login (creates user if doesn't exist)
- `GET /api/auth/receivers` - Get active receivers
- `GET /api/auth/users` - Get all users

### Requests
- `POST /api/requests` - Create new request
- `GET /api/requests?role=endUser&id=userId` - Get user's requests
- `GET /api/requests?role=receiver&id=receiverId` - Get assigned requests
- `GET /api/requests/:id` - Get specific request
- `PATCH /api/requests/:id/items/:itemId` - Update item status
- `POST /api/requests/:id/reassign-unavailable` - Reassign unavailable items
- `GET /api/requests/stats/:userId?role=endUser|receiver` - Get user statistics

### Real-time
- WebSocket connection on same port for live updates
- Events: `request_created`, `request_updated`, `item_updated`

## 📊 Data Models

### User Model
```javascript
{
  username: String,      // Unique username
  role: String,         // 'endUser' or 'receiver'
  displayName: String,  // Display name for UI
  isActive: Boolean,    // For receivers - availability status
  createdAt: Date,
  lastLogin: Date
}
```

### Request Model
```javascript
{
  userId: ObjectId,           // Request creator
  assignedTo: ObjectId,       // Assigned receiver
  title: String,              // Request title
  description: String,        // Optional description
  status: String,             // 'pending', 'confirmed', 'partially_fulfilled', 'cancelled'
  priority: String,           // 'low', 'medium', 'high', 'urgent'
  items: [{
    name: String,             // Item name
    quantity: Number,         // Quantity needed
    status: String,           // 'pending', 'available', 'not_available'
    notes: String,            // Additional notes
    updatedBy: ObjectId,      // Who last updated this item
    lastUpdated: Date
  }],
  statusHistory: [...],       // Track all status changes
  createdAt: Date,
  updatedAt: Date,
  completedAt: Date
}
```

## 🔧 Configuration

### Environment Variables
- `MONGODB_URI`: MongoDB connection string
- `PORT`: Server port (default: 3000)
- `NODE_ENV`: Environment (development/production)

### MongoDB Setup
The server automatically creates indexes and handles database initialization.

## 🧪 Testing the API

### 1. Create Users
```bash
# Create an end user
curl -X POST http://localhost:3000/api/auth/login \
  -H "Content-Type: application/json" \
  -d '{"username": "john_doe", "role": "endUser"}'

# Create a receiver
curl -X POST http://localhost:3000/api/auth/login \
  -H "Content-Type: application/json" \
  -d '{"username": "jane_receiver", "role": "receiver"}'
```

### 2. Create a Request
```bash
curl -X POST http://localhost:3000/api/requests \
  -H "Content-Type: application/json" \
  -d '{
    "userId": "USER_ID_FROM_LOGIN",
    "title": "Office Supplies Request",
    "description": "Need supplies for Q1",
    "items": [
      {"name": "Printer Paper", "quantity": 5},
      {"name": "Pens", "quantity": 10},
      {"name": "Notebooks", "quantity": 3}
    ],
    "priority": "medium"
  }'
```

### 3. Update Item Status
```bash
curl -X PATCH http://localhost:3000/api/requests/REQUEST_ID/items/ITEM_ID \
  -H "Content-Type: application/json" \
  -d '{
    "status": "available",
    "updatedBy": "RECEIVER_ID",
    "notes": "In stock and ready"
  }'
```

## 🌐 Real-time Features

The server supports WebSocket connections for real-time updates:

```javascript
// Connect to WebSocket
const socket = io('http://localhost:3000');

// Join user-specific room
socket.emit('join', { userId: 'USER_ID', role: 'endUser' });

// Listen for updates
socket.on('request_updated', (data) => {
  console.log('Request updated:', data);
});

socket.on('item_updated', (data) => {
  console.log('Item updated:', data);
});
```

## 🔒 Security Considerations

For production deployment:
1. Use environment variables for sensitive data
2. Implement proper authentication (JWT tokens)
3. Add rate limiting
4. Use HTTPS
5. Validate and sanitize all inputs
6. Implement proper CORS policies

## 📝 Logs and Debugging

The server logs:
- All incoming requests
- Database connections
- WebSocket events
- Errors and exceptions

Use `NODE_ENV=development` for detailed error messages.

## 🚧 Future Enhancements

- JWT authentication
- Role-based permissions
- File upload support
- Email notifications
- Advanced filtering and search
- Audit logging
- Performance monitoring
