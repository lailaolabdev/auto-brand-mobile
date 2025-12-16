# 🎯 FINAL DIAGNOSIS: Unread Badges Not Showing

## ❌ The Problem

Individual conversation unread badges are not displaying consistently because the **backend is not incrementing the `unread_count`** field when new customer messages arrive.

---

## 🔍 Analysis

### Frontend (Flutter) ✅ CORRECT
**File**: `lib/features/conversations/presentation/screens/conversations_screen.dart`

The UI correctly displays unread badges:
```dart
if (convo.unreadCount > 0)  // Line 254
  Container(
    // Red badge with number
    child: Text('${convo.unreadCount}'),
  )
```

**Model**: `conversation_model.dart`
- ✅ Correctly parses `unread_count` from API (line 96)
- ✅ Stores in `_unreadCount` field

### Backend (Go) ❌ INCOMPLETE

**File**: `internal/handlers/websocket_handler.go`

**What Works**:
```go
// ✅ Marks messages as read and sets unread_count to 0 (line 366)
db.Model(&conv).Updates(map[string]interface{}{
    "unread_count": 0,
    "last_read_at": now,
})
```

**What's Missing**:
- ❌ No code to **INCREMENT** `unread_count` when new customer messages arrive
- ❌ No database trigger or UPDATE statement in `webhook_worker.go`
- ❌ The `unread_count` field stays at 0 unless manually updated

---

## ✅ The Fix

### Backend Changes Required:

#### 1. Update `webhook_worker.go` (or wherever messages are saved)

When a new customer message is created:

```go
// After saving the message to database
if message.Sender == models.SenderCustomer {
    // Increment unread count for this conversation
    db.Model(&models.Conversation{}).
        Where("id = ?", message.ConversationID).
        Update("unread_count", gorm.Expr("unread_count + ?", 1))
    
    // Update last_message_at
    db.Model(&models.Conversation{}).
        Where("id = ?", message.ConversationID).
        Updates(map[string]interface{}{
            "last_message_at": message.CreatedAt,
            "last_customer_msg": message.CreatedAt,
        })
}
```

#### 2. Real-time Update via WebSocket

After incrementing, broadcast to connected clients:

```go
// Send unread count update event
wsHandler.Broadcast(&WebSocketMessage{
    Type: "unread_count_update",
    Data: fiber.Map{
        "conversation_id": message.ConversationID,
        "unread_count": newUnreadCount,
        "total_unread": totalBrandUnread,
    },
})
```

#### 3. Alternative: Calculate On-the-Fly (Performance Trade-off)

In `conversation_handler.go` `ListConversations()`:

```go
// Calculate unread count for each conversation
for i := range result {
    var unreadCount int64
    db.Model(&models.ConversationMessage{}).
        Where("conversation_id = ? AND sender = ? AND is_read = ?", 
            result[i].ID, models.SenderCustomer, false).
        Count(&unreadCount)
    
    result[i].UnreadCount = int(unreadCount)
}
```

**Trade-off**: Accurate but slower for large lists.

---

## 🎯 Recommended Solution

**Use BOTH approaches**:

1. **Increment on Save** (webhook_worker.go)
   - Fast, real-time
   - Maintains accurate count in database

2. **Re-calculate Periodically** (background job)
   - Fixes any drift/inconsistencies
   - Runs every hour or on demand

3. **Calculate on List** (only if needed)
   - Fallback for accuracy
   - Can be behind a flag

---

## 📋 Implementation Steps

### Step 1: Fix webhook_worker.go
- [x] Identify where new messages are saved
- [ ] Add `unread_count` increment logic
- [ ] Add `last_message_at` update
- [ ] Test with Facebook webhook

### Step 2: Update WebSocket Handler
- [ ] Broadcast unread count changes
- [ ] Update frontend listeners

### Step 3: Add Sync Job (Optional)
- [ ] Create hourly sync job
- [ ] Recalculate all unread counts
- [ ] Log discrepancies

### Step 4: Test
- [ ] Send test message from Facebook
- [ ] Verify unread count increments
- [ ] Verify badge appears in UI
- [ ] Mark as read in UI
- [ ] Verify badge disappears

---

## 🏆 Expected Result

### Before (Bug):
```
Conversations load → all show 0 unread → no badges display
```

### After (Fixed):
```
New message arrives → unread_count++  → badge shows "1", "2", etc.
Mark as read → unread_count = 0 → badge disappears
```

---

## 📊 Database State Check

Check current unread counts:
```sql
SELECT id, customer_name, unread_count, last_message_at 
FROM conversations 
WHERE brand_id = '2157376b-57ca-4e9c-bb8b-73565f9549cf'
ORDER BY last_message_at DESC;
```

Calculate actual unread:
```sql
SELECT 
    c.id,
    c.customer_name,
    c.unread_count as stored_unread,
    COUNT(cm.id) as actual_unread
FROM conversations c
LEFT JOIN conversation_messages cm 
    ON cm.conversation_id = c.id 
    AND cm.sender = 'customer' 
    AND cm.is_read = false
WHERE c.brand_id = '2157376b-57ca-4e9c-bb8b-73565f9549cf'
GROUP BY c.id, c.customer_name, c.unread_count;
```

This will show if `stored_unread` != `actual_unread`.

---

## ✅ Status

- [x] **Diagnosis Complete**
- [ ] **Backend Fix Applied**
- [ ] **Testing Complete**
- [ ] **Production Ready**
