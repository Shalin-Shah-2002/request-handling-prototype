# Internship Task System

This project is a full-stack application consisting of a Node.js/Express backend and a Flutter frontend. The system allows users to create requests, which are then assigned to receivers. If no receiver is available, requests are marked as "Unassigned".

---

## Setup Instructions

### Backend (Node.js/Express)

1. **Install dependencies:**
   ```bash
   cd backend
   npm install
   ```

2. **Configure environment variables:**
   - Create a `.env` file in the `backend` directory.
   - Add your MongoDB connection string and any other required variables:
     ```
     MONGODB_URI=mongodb://localhost:27017/internship-task
     PORT=5000
     ```

3. **Run the backend server:**
   ```bash
   npm start
   ```
   The backend will run on `http://localhost:5000` by default.

---

### Frontend (Flutter)

1. **Install Flutter dependencies:**
   ```bash
   cd frontend
   flutter pub get
   ```

2. **Configure API endpoint:**
   - Update your Flutter app’s API base URL to match your backend (e.g., `http://localhost:5000`).

3. **Run the Flutter app:**
   ```bash
   flutter run
   ```

---

## System Design & Approach

- **User Roles:**  
  - **End User:** Can create requests for items.
  - **Receiver:** Handles assigned requests and updates item statuses.

- **Request Assignment:**  
  - When a request is created, the backend attempts to assign it to an available receiver.
  - If no receiver is available, the request is marked as "Unassigned" using a placeholder user object.

- **Status Tracking:**  
  - Each request and item maintains a status history for auditing.
  - Items can be marked as "available" or "not_available". Unavailable items can be reassigned to new requests.

- **API-Driven:**  
  - The backend exposes RESTful endpoints for all operations.
  - The frontend communicates with the backend via these APIs.

---

## API Endpoints

### Requests

- **POST `/requests`**  
  Create a new request.  
  **Body:**  
  ```json
  {
    "userId": "string",
    "title": "string",
    "description": "string (optional)",
    "items": [{ "name": "string", "quantity": 1, "notes": "string" }],
    "priority": "string (optional)",
    "dueDate": "string (optional)"
  }
  ```

- **GET `/requests`**  
  Get requests by role and user.  
  **Query:**  
  `?role=endUser|receiver&id=userId&status=pending|confirmed|partially_fulfilled&page=1&limit=10`

- **GET `/requests/:id`**  
  Get a specific request by ID.

- **PATCH `/requests/:id`**  
  Update request status or assign receiver.  
  **Body:**  
  ```json
  {
    "action": "assign" | "updateStatus",
    "receiverId": "string (if assigning)",
    "status": "string (if updating status)",
    "reason": "string (optional)",
    "updatedBy": "string"
  }
  ```

- **PATCH `/requests/:id/items/:itemId`**  
  Update individual item status.  
  **Body:**  
  ```json
  {
    "status": "available" | "not_available",
    "updatedBy": "string",
    "notes": "string (optional)"
  }
  ```

- **POST `/requests/:id/reassign-unavailable`**  
  Create new requests for items marked as not available.  
  **Body:**  
  ```json
  {
    "updatedBy": "string"
  }
  ```

- **GET `/requests/stats/:userId?role=endUser|receiver`**  
  Get request statistics for a user.

---

## Notes

- Requests are always assigned to a receiver if available, otherwise marked as "Unassigned".
- Make sure MongoDB is running and accessible before starting the backend.
- The frontend and backend must use the same API base URL for communication.

---

**For more details, see the code in `backend/routes/request.js`.**
