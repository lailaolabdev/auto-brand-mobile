# Test Scenarios - Production Readiness
**Version**: 1.0.0  
**Date**: December 15, 2025  
**Agent**: Agent 3 (QA & Testing)

---

## 🎯 Testing Strategy

### Test Pyramid
```
        /\
       /  \
      / E2E \ ←── 10% (Critical user flows)
     /______\
    /        \
   / Integration\ ←── 30% (API + WebSocket)
  /______________\
 /                \
/   Unit Tests     \ ←── 60% (Business logic)
\__________________/
```

---

## 📋 Test Checklist Progress

| Category | Tests | Passed | Failed | Blocked |
|----------|-------|--------|--------|---------|
| **Unit Tests** | 120 | 0 | 0 | 0 |
| **Integration Tests** | 45 | 0 | 0 | 0 |
| **E2E Tests** | 15 | 0 | 0 | 0 |
| **Performance Tests** | 8 | 0 | 0 | 0 |
| **Security Tests** | 12 | 0 | 0 | 0 |
| **Total** | **200** | **0** | **0** | **0** |

---

## 🧪 Unit Tests

### Backend (Go)

#### Database Layer
- [ ] `page_brands` table CRUD operations
- [ ] Many-to-many relationship queries
- [ ] Primary brand flag enforcement (only one per page)
- [ ] Cascade delete (page deletion removes page_brands)
- [ ] Transaction rollback on error

#### API Handlers
- [ ] `GET /pages` returns pages with brands array
- [ ] `POST /pages/:id/brands` creates relationship
- [ ] `PUT /pages/:id/brands/:brand_id` updates is_primary
- [ ] `DELETE /pages/:id/brands/:brand_id` removes relationship
- [ ] Error handling for invalid page/brand IDs

#### WebSocket Service
- [ ] Event serialization matches contract
- [ ] `new_comment` includes all required fields
- [ ] `connected` event includes sync_required
- [ ] Token validation before connection
- [ ] Ping/pong heartbeat mechanism

### Frontend (Flutter)

#### Models
- [ ] `PageModel` parses brands array correctly
- [ ] `ConversationModel` handles page_id field
- [ ] `ChatEvent` parses all event types correctly
- [ ] `ConnectedEvent` parses sync_required flag

#### Services
- [ ] `ChatWebSocketService` reconnects on disconnect
- [ ] Token refresh on TOKEN_EXPIRED
- [ ] Message deduplication by message_id
- [ ] Heartbeat timeout detection

#### Providers
- [ ] `ChatRealtimeNotifier` updates state correctly
- [ ] `conversationMessagesProvider` filters by conversation_id
- [ ] `totalUnreadProvider` calculates correct count
- [ ] `isTypingProvider` handles multiple typers

---

## 🔗 Integration Tests

### REST API + Database

#### Test: Page-Brand Relationships
```
GIVEN: A page and 2 brands exist
WHEN: I associate both brands with the page
THEN: GET /pages/:id/brands returns 2 brands
AND: Only one brand has is_primary = true
```

#### Test: Conversation Filtering by Page
```
GIVEN: Brand has conversations on 2 different pages
WHEN: I call GET /conversations?page_id=page1
THEN: Only conversations from page1 are returned
```

#### Test: Pagination
```
GIVEN: 100 conversations exist
WHEN: I call GET /conversations?page=2&per_page=20
THEN: Response contains conversations 21-40
AND: meta.total = 100, meta.total_pages = 5
```

#### Test: Primary Brand Enforcement
```
GIVEN: Page has Brand A (primary) and Brand B
WHEN: I set Brand B as primary
THEN: Brand A is automatically set to is_primary = false
AND: Only Brand B has is_primary = true
```

---

### WebSocket + REST API

#### Test: Real-time Message Delivery
```
GIVEN: 2 clients connected to same conversation
WHEN: Client 1 sends POST /messages
THEN: Client 2 receives new_comment WebSocket event
AND: Event includes conversation_id, message_id, message
AND: Message appears in GET /messages response
```

#### Test: Sync on Reconnect
```
GIVEN: Client is offline for 5 minutes
AND: 3 new messages arrived during offline period
WHEN: Client reconnects
THEN: connected event has sync_required = true
AND: conversations_to_sync contains the conversation ID
WHEN: Client calls GET /conversations/:id/messages
THEN: All 3 missed messages are returned
```

#### Test: Unread Count Accuracy
```
GIVEN: 5 conversations with unread messages (3, 2, 1, 0, 4)
WHEN: Client calls GET /conversations/unread-summary
THEN: total_unread = 10
WHEN: New message arrives in conversation 1
THEN: WebSocket sends unread_count_update with total_unread = 11
AND: Conversation 1 unread_count = 4
```

---

## 🎭 End-to-End Tests

### E2E-001: Complete Chat Flow
```
GIVEN: User logged in with valid token
WHEN: User opens Chats tab
THEN: Conversation list loads successfully
AND: Unread badge shows correct count

WHEN: User taps on conversation with 3 unread
THEN: Conversation detail screen opens
AND: Messages load with "New messages" divider
AND: Unread count decreases to 0 after viewing

WHEN: User types a message
THEN: Typing indicator shows on other client
WHEN: User sends message
THEN: Message appears in conversation immediately
AND: Other client receives message in real-time
AND: Unread count on other client increases
```

### E2E-002: Multi-Page Brand Switching
```
GIVEN: Page is associated with 2 brands (Brand A, Brand B)
WHEN: User views conversations for Brand A
THEN: Only Brand A conversations are shown

WHEN: User switches to Brand B
THEN: Conversation list updates to Brand B conversations
AND: WebSocket re-subscribes to Brand B channels
AND: Unread count updates for Brand B
```

### E2E-003: Network Interruption Recovery
```
GIVEN: User is viewing a conversation
WHEN: Network disconnects
THEN: UI shows "Disconnected" indicator

WHEN: User types and sends message
THEN: Message is queued locally
AND: Sends when network reconnects
AND: No duplicate messages appear

WHEN: Network reconnects
THEN: WebSocket reconnects automatically
AND: Sync pulls missed messages
AND: UI updates with all messages in correct order
```

### E2E-004: Token Expiration Handling
```
GIVEN: User has been idle for 2 hours
WHEN: Access token expires
AND: WebSocket sends TOKEN_EXPIRED error
THEN: App automatically refreshes token
AND: Reconnects WebSocket with new token
AND: User sees no interruption in chat

WHEN: Refresh token also expired
THEN: User is redirected to login screen
AND: No crash or error occurs
```

### E2E-005: Concurrent Multi-Device
```
GIVEN: User logged in on 2 devices (Phone A, Phone B)
WHEN: Message arrives from customer
THEN: Both devices receive WebSocket event
AND: Both show unread badge

WHEN: User reads message on Phone A
THEN: Unread count decreases on Phone A
AND: Phone B also updates unread count (via WebSocket)
AND: Both devices show conversation as read
```

---

## ⚡ Performance Tests

### PERF-001: WebSocket Connection Scale
```
TEST: Connect 1000 concurrent WebSocket clients
EXPECTED: All connections succeed within 30 seconds
EXPECTED: Server memory usage < 2GB
EXPECTED: CPU usage < 70%
```

### PERF-002: Message Throughput
```
TEST: Send 1000 messages across 100 conversations
EXPECTED: All messages delivered within 10 seconds
EXPECTED: Average latency < 500ms
EXPECTED: p95 latency < 1s
EXPECTED: No messages dropped
```

### PERF-003: Database Query Performance
```
TEST: GET /conversations with 10,000 conversations
EXPECTED: Response time < 200ms
EXPECTED: Query time < 50ms
EXPECTED: Pagination works correctly

TEST: Complex join query (conversations + messages + users)
EXPECTED: Query time < 100ms with proper indexes
```

### PERF-004: Memory Leak Test
```
TEST: Run WebSocket connection for 24 hours
EXPECTED: Memory usage stable (no continuous growth)
EXPECTED: No goroutine leaks (Go)
EXPECTED: No stream controller leaks (Flutter)
```

### PERF-005: Reconnection Storm
```
TEST: 1000 clients disconnect and reconnect within 10 seconds
EXPECTED: All reconnect successfully
EXPECTED: Server remains responsive
EXPECTED: No message loss during reconnection
```

---

## 🔒 Security Tests

### SEC-001: Authentication
```
TEST: Connect WebSocket without token
EXPECTED: Connection rejected with 401

TEST: Connect with expired token
EXPECTED: Connection rejected, TOKEN_EXPIRED error sent

TEST: Connect with invalid token signature
EXPECTED: Connection rejected with 401
```

### SEC-002: Authorization
```
TEST: User A tries to access User B's conversations
EXPECTED: 403 Forbidden response

TEST: User tries to send message to conversation they don't own
EXPECTED: 403 Forbidden response
```

### SEC-003: Rate Limiting
```
TEST: Send 101 API requests in 1 minute
EXPECTED: Request 101 returns 429 Too Many Requests

TEST: Send 21 WebSocket messages in 1 minute
EXPECTED: 21st message rejected with RATE_LIMIT_EXCEEDED
```

### SEC-004: SQL Injection
```
TEST: Send conversation_id with SQL injection attempt
EXPECTED: Query safely escaped, no SQL executed
EXPECTED: Returns 400 Bad Request or no results
```

### SEC-005: XSS Prevention
```
TEST: Send message with <script> tags
EXPECTED: Message stored as plain text
EXPECTED: Frontend renders as text, not HTML
```

---

## 🐛 Edge Case Tests

### EDGE-001: Empty States
```
TEST: User with no conversations
EXPECTED: Shows empty state illustration
EXPECTED: No error or crash

TEST: Conversation with no messages
EXPECTED: Shows empty message state
EXPECTED: Can still send messages
```

### EDGE-002: Very Long Content
```
TEST: Send message with 10,000 characters
EXPECTED: Message truncated or rejected with clear error
EXPECTED: UI handles long messages gracefully

TEST: Conversation name with 500 characters
EXPECTED: UI truncates with ellipsis
EXPECTED: No layout overflow
```

### EDGE-003: Rapid Actions
```
TEST: User taps "Send" 10 times rapidly
EXPECTED: Only 1 message sent (debounced)
OR: All 10 messages sent without duplication

TEST: User switches pages 20 times in 5 seconds
EXPECTED: Final page state is correct
EXPECTED: No WebSocket subscription leaks
```

### EDGE-004: Offline Queue Limits
```
TEST: Send 100 messages while offline
EXPECTED: Only last 50 queued (or all if space allows)
EXPECTED: Clear user feedback about queue limit
```

### EDGE-005: Unicode & Emoji
```
TEST: Send message with emojis, Chinese, Arabic, RTL text
EXPECTED: All characters render correctly
EXPECTED: Message order preserved
EXPECTED: Text direction handled properly
```

---

## 📊 Test Data Setup

### Seed Data Required

```yaml
users:
  - id: user_1
    email: agent@example.com
    role: agent
  - id: user_2
    email: admin@example.com
    role: admin

brands:
  - id: brand_1
    name: Brand Alpha
  - id: brand_2
    name: Brand Beta

pages:
  - id: page_1
    name: Alpha Facebook Page
    page_id: fb_page_123
    brands: [brand_1, brand_2]  # Multi-brand
  - id: page_2
    name: Beta Facebook Page
    page_id: fb_page_456
    brands: [brand_1]

conversations:
  - id: conv_1
    brand_id: brand_1
    page_id: page_1
    customer_name: John Doe
    unread_count: 3
    messages: 50
  - id: conv_2
    brand_id: brand_2
    page_id: page_1
    customer_name: Jane Smith
    unread_count: 0
    messages: 120
```

---

## 🔧 Testing Tools

### Backend (Go)
- **Unit Tests**: `go test -v ./...`
- **Coverage**: `go test -cover -coverprofile=coverage.out`
- **Benchmarks**: `go test -bench=. -benchmem`
- **Race Detector**: `go test -race ./...`

### Frontend (Flutter)
- **Unit Tests**: `flutter test`
- **Widget Tests**: `flutter test test/widget_test.dart`
- **Integration Tests**: `flutter drive --target=test_driver/app.dart`
- **Coverage**: `flutter test --coverage`

### API Testing
- **Postman/Insomnia**: REST API manual testing
- **k6**: Load testing scripts
- **Artillery**: WebSocket load testing

### Monitoring
- **Prometheus + Grafana**: Metrics dashboard
- **Sentry**: Error tracking
- **DataDog**: APM and logs

---

## 📈 Success Metrics

| Metric | Target | Current | Status |
|--------|--------|---------|--------|
| Unit Test Coverage | >80% | 0% | 🔴 |
| Integration Test Coverage | >70% | 0% | 🔴 |
| E2E Test Coverage | 100% critical flows | 0% | 🔴 |
| API Response Time (p95) | <200ms | - | ⏳ |
| WebSocket Latency (p95) | <500ms | - | ⏳ |
| Uptime | >99.9% | - | ⏳ |
| Error Rate | <0.1% | - | ⏳ |

---

## 🚀 Test Execution Plan

### Phase 1: Unit Tests (Day 1-2)
- [ ] Backend unit tests
- [ ] Frontend unit tests
- [ ] Achieve >80% coverage

### Phase 2: Integration Tests (Day 3-4)
- [ ] REST API integration
- [ ] WebSocket integration
- [ ] Database integration

### Phase 3: E2E Tests (Day 5-6)
- [ ] Critical user flows
- [ ] Multi-device scenarios
- [ ] Network interruption tests

### Phase 4: Performance & Security (Day 7-8)
- [ ] Load testing
- [ ] Stress testing
- [ ] Security audit
- [ ] Penetration testing

### Phase 5: User Acceptance (Day 9-10)
- [ ] Internal team testing
- [ ] Beta user testing
- [ ] Bug fixes
- [ ] Final approval

---

## 📝 Bug Report Template

```markdown
### Bug ID: BUG-XXX
**Severity**: Critical / High / Medium / Low
**Priority**: P0 / P1 / P2 / P3

**Environment**: Production / Staging / Development
**Device**: iOS 17 / Android 14
**App Version**: 1.0.0

**Steps to Reproduce**:
1. Step 1
2. Step 2
3. Step 3

**Expected Result**:
What should happen

**Actual Result**:
What actually happened

**Logs/Screenshots**:
Attach relevant logs

**Assigned To**: Agent 1 / Agent 2
**Status**: Open / In Progress / Fixed / Closed
```

---

**Status**: 📄 Test Scenarios Defined - Ready for Execution
**Next Update**: After each test phase completion




