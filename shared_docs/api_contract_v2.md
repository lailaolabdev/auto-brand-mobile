# API Contract V2 - Production Ready Specification
**Version**: 2.0.0  
**Date**: December 15, 2025  
**Status**: 🚧 In Progress

---

## 🎯 Overview

This contract defines the communication protocol between Flutter Mobile App and Go Backend API.

**Key Changes from V1:**
- ✅ Page-Brand relationship: 1:1 → Many:Many
- ✅ WebSocket events: Fixed missing fields
- ✅ Response format: Standardized across all endpoints
- ✅ Sync mechanism: Added offline message handling

---

## 🗄️ Database Schema Changes

### New Junction Table: `page_brands`

```sql
-- Many-to-Many relationship between pages and brands
CREATE TABLE page_brands (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  page_id UUID NOT NULL REFERENCES pages(id) ON DELETE CASCADE,
  brand_id UUID NOT NULL REFERENCES brands(id) ON DELETE CASCADE,
  is_primary BOOLEAN DEFAULT false,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  CONSTRAINT unique_page_brand UNIQUE(page_id, brand_id),
  CONSTRAINT single_primary_per_page UNIQUE(page_id, is_primary) WHERE is_primary = true
);

CREATE INDEX idx_page_brands_page_id ON page_brands(page_id);
CREATE INDEX idx_page_brands_brand_id ON page_brands(brand_id);
CREATE INDEX idx_page_brands_primary ON page_brands(page_id, is_primary) WHERE is_primary = true;
```

### Updated Tables

```sql
-- Remove brand_id from pages table (migration)
ALTER TABLE pages DROP COLUMN IF EXISTS brand_id;

-- Add page_id to conversations for filtering
ALTER TABLE conversations ADD COLUMN IF NOT EXISTS page_id UUID REFERENCES pages(id);
CREATE INDEX IF NOT EXISTS idx_conversations_page_id ON conversations(page_id);

-- Add indexes for performance
CREATE INDEX IF NOT EXISTS idx_conversations_brand_page ON conversations(brand_id, page_id);
CREATE INDEX IF NOT EXISTS idx_conversations_updated ON conversations(updated_at DESC);
```

---

## 📡 REST API Endpoints

### Standard Response Format

**Success Response:**
```json
{
  "data": <object|array>,
  "meta": {
    "page": 1,
    "per_page": 20,
    "total": 100,
    "total_pages": 5
  }
}
```

**Error Response:**
```json
{
  "error": {
    "code": "ERROR_CODE",
    "message": "Human readable message",
    "details": {},
    "timestamp": "2025-12-15T10:30:00Z"
  }
}
```

---

### 1️⃣ Pages Management

#### `GET /api/v1/pages`
**Description**: Get all Facebook pages with their associated brands

**Response:**
```json
{
  "data": [
    {
      "id": "uuid",
      "page_id": "facebook_page_id",
      "name": "My Facebook Page",
      "access_token": "encrypted_token",
      "brands": [
        {
          "id": "uuid",
          "name": "Brand Alpha",
          "is_primary": true,
          "created_at": "2025-12-15T10:00:00Z"
        },
        {
          "id": "uuid",
          "name": "Brand Beta",
          "is_primary": false,
          "created_at": "2025-12-15T11:00:00Z"
        }
      ],
      "created_at": "2025-12-01T10:00:00Z",
      "updated_at": "2025-12-15T10:00:00Z"
    }
  ]
}
```

---

#### `GET /api/v1/pages/:page_id/brands`
**Description**: Get all brands associated with a specific page

**Response:**
```json
{
  "data": [
    {
      "id": "uuid",
      "name": "Brand Name",
      "is_primary": true,
      "created_at": "2025-12-15T10:00:00Z"
    }
  ]
}
```

---

#### `POST /api/v1/pages/:page_id/brands`
**Description**: Associate a brand with a page

**Request:**
```json
{
  "brand_id": "uuid",
  "is_primary": false
}
```

**Response:**
```json
{
  "data": {
    "id": "uuid",
    "page_id": "uuid",
    "brand_id": "uuid",
    "is_primary": false,
    "created_at": "2025-12-15T10:00:00Z"
  }
}
```

---

#### `PUT /api/v1/pages/:page_id/brands/:brand_id`
**Description**: Update page-brand relationship (e.g., set as primary)

**Request:**
```json
{
  "is_primary": true
}
```

**Response:** Same as POST

---

#### `DELETE /api/v1/pages/:page_id/brands/:brand_id`
**Description**: Remove brand from page

**Response:**
```json
{
  "data": {
    "message": "Brand removed from page successfully"
  }
}
```

---

### 2️⃣ Conversations

#### `GET /api/v1/brands/current/conversations`
**Description**: Get conversations for current brand

**Query Parameters:**
- `page_id` (optional): Filter by specific page
- `state` (optional): `active`, `resolved`, `pending`
- `page` (default: 1): Page number
- `per_page` (default: 20, max: 100): Items per page
- `sort` (default: `updated_at`): Sort field
- `order` (default: `desc`): Sort order

**Response:**
```json
{
  "data": [
    {
      "id": "uuid",
      "customer_name": "John Doe",
      "customer_avatar": "https://...",
      "page_id": "uuid",
      "page_name": "My Facebook Page",
      "brand_id": "uuid",
      "brand_name": "Brand Alpha",
      "state": "active",
      "unread_count": 3,
      "latest_message": {
        "id": "uuid",
        "content": "Hello, I need help",
        "sender_type": "customer",
        "created_at": "2025-12-15T10:30:00Z"
      },
      "created_at": "2025-12-15T10:00:00Z",
      "updated_at": "2025-12-15T10:30:00Z"
    }
  ],
  "meta": {
    "page": 1,
    "per_page": 20,
    "total": 45,
    "total_pages": 3
  }
}
```

---

#### `GET /api/v1/brands/current/conversations/:id/messages`
**Description**: Get messages for a conversation

**Query Parameters:**
- `page` (default: 1)
- `per_page` (default: 50, max: 100)
- `before` (optional): Timestamp for pagination
- `after` (optional): Timestamp for pagination

**Response:**
```json
{
  "data": [
    {
      "id": "uuid",
      "conversation_id": "uuid",
      "content": "Hello, how can I help?",
      "sender_type": "brand",
      "sender": {
        "id": "uuid",
        "name": "Agent Smith",
        "avatar": "https://..."
      },
      "metadata": {
        "platform": "facebook",
        "message_id": "fb_message_id"
      },
      "created_at": "2025-12-15T10:30:00Z",
      "read_at": null
    }
  ],
  "meta": {
    "page": 1,
    "per_page": 50,
    "total": 120,
    "total_pages": 3,
    "has_more": true
  }
}
```

---

#### `POST /api/v1/brands/current/conversations/:id/messages`
**Description**: Send a message in a conversation

**Request:**
```json
{
  "content": "Thank you for reaching out!",
  "metadata": {
    "client_id": "uuid"  // For deduplication
  }
}
```

**Response:**
```json
{
  "data": {
    "id": "uuid",
    "conversation_id": "uuid",
    "content": "Thank you for reaching out!",
    "sender_type": "brand",
    "sender": {
      "id": "uuid",
      "name": "Agent Smith"
    },
    "created_at": "2025-12-15T10:35:00Z",
    "metadata": {
      "client_id": "uuid"
    }
  }
}
```

---

#### `GET /api/v1/brands/current/conversations/unread-summary`
**Description**: Get unread message counts

**Response:**
```json
{
  "data": {
    "total_unread": 15,
    "by_page": [
      {
        "page_id": "uuid",
        "page_name": "My Facebook Page",
        "unread_count": 10
      },
      {
        "page_id": "uuid",
        "page_name": "Another Page",
        "unread_count": 5
      }
    ]
  }
}
```

---

#### `POST /api/v1/brands/current/conversations/:id/read`
**Description**: Mark conversation as read

**Response:**
```json
{
  "data": {
    "conversation_id": "uuid",
    "read_at": "2025-12-15T10:40:00Z"
  }
}
```

---

## 🔌 WebSocket Protocol

### Connection

**URL**: `wss://api.example.com/ws?token=<access_token>`

**Query Parameters:**
- `token` (required): JWT access token

**Connection Lifecycle:**
```
Client                          Server
  |                               |
  |--- Connect ws?token=xxx ----->|
  |                               |
  |<----- connected event --------|
  |                               |
  |<--- subscribe_response -------|
  |                               |
  |<==== Real-time events ========|
  |                               |
  |--- ping (every 30s) --------->|
  |<--- pong ----------------------|
  |                               |
  |--- disconnect --------------->|
```

---

### Events: Client → Server

#### 1. Subscribe to Conversations
```json
{
  "action": "subscribe_conversations",
  "data": {
    "brand_id": "uuid",
    "page_ids": ["uuid1", "uuid2"]  // Optional: specific pages
  }
}
```

#### 2. Unsubscribe from Conversations
```json
{
  "action": "unsubscribe_conversations",
  "data": {
    "brand_id": "uuid"
  }
}
```

#### 3. Typing Indicator
```json
{
  "action": "typing",
  "data": {
    "conversation_id": "uuid",
    "is_typing": true
  }
}
```

#### 4. Mark as Read
```json
{
  "action": "mark_read",
  "data": {
    "conversation_id": "uuid",
    "message_id": "uuid"
  }
}
```

#### 5. Ping (Heartbeat)
```json
{
  "action": "ping"
}
```

---

### Events: Server → Client

#### 1. Connected ✅ (UPDATED)
```json
{
  "event": "connected",
  "data": {
    "user_id": "uuid",
    "connection_id": "uuid",
    "server_time": "2025-12-15T10:00:00Z",
    "sync_required": true,
    "conversations_to_sync": ["uuid1", "uuid2"],
    "missed_events_count": 5
  }
}
```

**When `sync_required = true`:**
- Client MUST call `GET /conversations/:id/messages?after=<last_known_timestamp>` for each conversation in `conversations_to_sync`

---

#### 2. Subscribe Response
```json
{
  "event": "subscribe_response",
  "data": {
    "action": "subscribe_conversations",
    "brand_id": "uuid",
    "status": "success",
    "subscribed_count": 45
  }
}
```

---

#### 3. New Message ✅ (FIXED)
**Aliases**: `new_comment`, `new_dm`, `customer_message`, `new_message`

```json
{
  "event": "new_comment",
  "data": {
    "conversation_id": "uuid",
    "message_id": "uuid",
    "message": "Hello, I need help with my order",
    "page_id": "uuid",
    "brand_id": "uuid",
    "sender": {
      "id": "fb_user_id",
      "name": "John Doe",
      "avatar": "https://..."
    },
    "timestamp": "2025-12-15T10:30:00Z",
    "metadata": {
      "platform": "facebook",
      "post_id": "fb_post_id"
    }
  }
}
```

**Required Fields:**
- ✅ `conversation_id` - To identify which conversation
- ✅ `message_id` - Unique message identifier for deduplication
- ✅ `message` - The actual message content (not "comment")
- ✅ `page_id` - For filtering by page
- ✅ `brand_id` - For filtering by brand

---

#### 4. AI Response
```json
{
  "event": "ai_response",
  "data": {
    "conversation_id": "uuid",
    "message_id": "uuid",
    "message": "AI generated response",
    "confidence": 0.95,
    "timestamp": "2025-12-15T10:30:05Z"
  }
}
```

---

#### 5. Typing Indicator
```json
{
  "event": "typing",
  "data": {
    "conversation_id": "uuid",
    "user_id": "uuid",
    "user_name": "Agent Smith",
    "is_typing": true,
    "timestamp": "2025-12-15T10:30:00Z"
  }
}
```

---

#### 6. Read Receipt
```json
{
  "event": "read_receipt",
  "data": {
    "conversation_id": "uuid",
    "message_id": "uuid",
    "user_id": "uuid",
    "read_at": "2025-12-15T10:30:00Z"
  }
}
```

---

#### 7. Unread Count Update
```json
{
  "event": "unread_count_update",
  "data": {
    "brand_id": "uuid",
    "total_unread": 12,
    "by_conversation": [
      {
        "conversation_id": "uuid",
        "unread_count": 3
      }
    ]
  }
}
```

---

#### 8. Conversation State Changed
```json
{
  "event": "conversation_state_changed",
  "data": {
    "conversation_id": "uuid",
    "old_state": "active",
    "new_state": "resolved",
    "changed_by": "uuid",
    "timestamp": "2025-12-15T10:30:00Z"
  }
}
```

---

#### 9. Error ✅ (STANDARDIZED)
```json
{
  "event": "error",
  "data": {
    "code": "TOKEN_EXPIRED",
    "message": "Access token has expired",
    "action": "refresh_token",
    "timestamp": "2025-12-15T10:30:00Z"
  }
}
```

**Error Codes:**
- `TOKEN_EXPIRED` - Client must refresh token and reconnect
- `INVALID_TOKEN` - Client must re-authenticate
- `RATE_LIMIT_EXCEEDED` - Client is sending too many requests
- `SUBSCRIPTION_FAILED` - Failed to subscribe to conversations
- `MESSAGE_SEND_FAILED` - Failed to send message

---

#### 10. Pong (Heartbeat Response)
```json
{
  "event": "pong",
  "data": {
    "timestamp": "2025-12-15T10:30:00Z"
  }
}
```

---

## 🔐 Authentication & Security

### JWT Token Format
```json
{
  "user_id": "uuid",
  "brand_id": "uuid",
  "exp": 1734264000,
  "iat": 1734260400,
  "roles": ["admin", "agent"]
}
```

### Token Refresh Flow
```
1. Client receives TOKEN_EXPIRED from WebSocket
2. Client calls POST /auth/refresh-token with refresh_token
3. Server returns new access_token
4. Client reconnects WebSocket with new token
5. Server sends connected event with sync_required=true
```

### Rate Limiting
- REST API: 100 requests/minute per user
- WebSocket: 20 messages/minute per connection
- Typing events: 1 per 2 seconds per conversation

---

## 📊 Performance Requirements

| Metric | Target | Critical |
|--------|--------|----------|
| Message Latency | <500ms | <1s |
| WebSocket Reconnect | <3s | <5s |
| API Response Time (p95) | <200ms | <500ms |
| Concurrent WebSocket Connections | 10,000 | 5,000 |
| Messages/Second | 1,000 | 500 |
| Database Query Time | <50ms | <100ms |

---

## 🧪 Testing Checklist

### REST API
- [ ] All endpoints return standardized response format
- [ ] Pagination works correctly
- [ ] Error responses include all required fields
- [ ] Rate limiting enforces limits
- [ ] Token expiration handled correctly

### WebSocket
- [ ] Connection succeeds with valid token
- [ ] Connection rejects invalid/expired token
- [ ] Reconnection with `sync_required` works
- [ ] All events include required fields
- [ ] Heartbeat keeps connection alive
- [ ] Graceful disconnect on server shutdown

### Many-to-Many Pages-Brands
- [ ] Can assign multiple brands to one page
- [ ] Can assign multiple pages to one brand
- [ ] Primary brand flag works correctly
- [ ] Conversation filtering by page works
- [ ] WebSocket events filtered by page/brand

---

## 📝 Migration Checklist

### Backend (Agent 2)
- [ ] Create `page_brands` table
- [ ] Migrate existing `pages.brand_id` → `page_brands`
- [ ] Update all API endpoints
- [ ] Fix WebSocket event formats
- [ ] Add sync logic on reconnect
- [ ] Update documentation

### Frontend (Agent 1)
- [ ] Update data models for many-to-many
- [ ] Update UI to show multiple brands per page
- [ ] Handle sync on reconnect
- [ ] Fix conversation list loading
- [ ] Add proper error handling

### Testing (Agent 3)
- [ ] Verify API contract compliance
- [ ] Test end-to-end flows
- [ ] Load test WebSocket connections
- [ ] Validate data migration

---

## 🚀 Deployment Strategy

### Phase 1: Database Migration (Maintenance Window)
```sql
-- Run migration script
-- Estimated time: 5-10 minutes
-- Rollback available
```

### Phase 2: Backend Deployment (Blue-Green)
- Deploy new backend version
- Run both versions in parallel
- Gradual traffic shift (10% → 50% → 100%)

### Phase 3: Frontend Deployment (Staged Rollout)
- Release to internal testers
- Release to 10% users
- Release to 100% users

### Phase 4: Monitoring & Rollback Plan
- Monitor error rates
- Monitor WebSocket connection health
- Monitor message delivery success rate
- Rollback if error rate > 5%

---

**Status**: 📄 Contract Created - Ready for Implementation
**Next Review**: After Sync Point 1




