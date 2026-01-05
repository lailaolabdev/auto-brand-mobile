# 🏗️ Multi-Channel Sales Architecture - Visual Diagrams

**Backend Team Reference** | December 16, 2025

---

## 📊 **System Architecture Overview**

```
┌─────────────────────────────────────────────────────────────────┐
│                         USER ACCOUNT                             │
│                      (maxbookpro@email.com)                     │
└────────────────────────┬────────────────────────────────────────┘
                         │
                         │ owns
                         ▼
        ┌────────────────────────────────────────┐
        │            BRAND A                      │
        │        (Lao Fashion Shop)              │
        └────────────────────────────────────────┘
                         │
        ┌────────────────┼─────────────────┬──────────────┐
        │                │                 │              │
        ▼                ▼                 ▼              ▼
┌──────────────┐ ┌──────────────┐ ┌──────────────┐ ┌──────────────┐
│   Products   │ │   Channels   │ │    Orders    │ │  Inventory   │
│              │ │              │ │              │ │ Transactions │
└──────────────┘ └──────────────┘ └──────────────┘ └──────────────┘
│                │                │                │
│ • T-Shirt    │ │ • POS App    │ │ • Order #1   │ │ • Sale: -2   │
│   Stock: 100 │ │ • Facebook   │ │   (POS)      │ │ • Restock:+50│
│              │ │ • Website    │ │ • Order #2   │ │ • Return: +1 │
│ • Jeans      │ │ • Instagram  │ │   (Facebook) │ │              │
│   Stock: 50  │ │              │ │              │ │              │
└──────────────┘ └──────────────┘ └──────────────┘ └──────────────┘
```

---

## 🔄 **Order Flow (Multi-Channel)**

```
┌─────────────┐
│  Customer   │
│  Orders     │
└──────┬──────┘
       │
       │ Can come from ANY channel
       │
   ┌───┴────┬─────────┬──────────┬──────────┐
   │        │         │          │          │
   ▼        ▼         ▼          ▼          ▼
┌─────┐ ┌─────┐ ┌─────────┐ ┌──────┐ ┌─────────┐
│ POS │ │ FB  │ │ Website │ │ IG   │ │ TikTok  │
│ App │ │Page │ │         │ │ DM   │ │ Shop    │
└──┬──┘ └──┬──┘ └────┬────┘ └───┬──┘ └────┬────┘
   │       │         │          │         │
   └───────┴─────────┴──────────┴─────────┘
                     │
                     │ All routes to same API
                     ▼
        ┌────────────────────────────┐
        │   POST /api/v1/orders      │
        │   {                        │
        │     channel_id: "uuid",    │
        │     channel_type: "pos",   │
        │     items: [...]           │
        │   }                        │
        └────────────┬───────────────┘
                     │
                     ▼
        ┌────────────────────────────┐
        │   Backend API              │
        │   1. Lock inventory rows   │
        │   2. Check stock           │
        │   3. Create order          │
        │   4. Deduct stock          │
        │   5. Log transaction       │
        │   6. Commit                │
        └────────────┬───────────────┘
                     │
         ┌───────────┼───────────┐
         │           │           │
         ▼           ▼           ▼
    ┌────────┐  ┌────────┐  ┌─────────┐
    │Database│  │WebSocket│ │Receipts │
    │Updated │  │Broadcast│ │ Sent    │
    └────────┘  └────┬───┘  └─────────┘
                     │
        ┌────────────┼────────────┐
        │            │            │
        ▼            ▼            ▼
    ┌─────┐      ┌─────┐     ┌─────┐
    │POS  │      │Other│     │Web  │
    │App  │      │POS  │     │App  │
    │     │      │Devices    │     │
    └─────┘      └─────┘     └─────┘
    
    All devices see updated stock in real-time! ✅
```

---

## 🔒 **Race Condition Prevention**

### **Without Locking (BAD ❌)**

```
Time: 10:00:00.000
Stock: 1 T-Shirt

┌─────────────────┐              ┌─────────────────┐
│  Device A (POS) │              │Device B (Web)   │
└────────┬────────┘              └────────┬────────┘
         │                                │
         │ 1. Read stock = 1              │ 1. Read stock = 1
         │                                │
         │ 2. Check: 1 >= 1 ✓             │ 2. Check: 1 >= 1 ✓
         │                                │
         │ 3. Update: 1 - 1 = 0           │ 3. Update: 1 - 1 = 0
         │                                │
         └────────┬────────────────────────┘
                  │
                  ▼
         💥 RACE CONDITION! 💥
         Both succeed, stock goes negative
         Database shows: 0 - 1 = -1 ❌
```

### **With Row Locking (GOOD ✅)**

```
Time: 10:00:00.000
Stock: 1 T-Shirt

┌─────────────────┐              ┌─────────────────┐
│  Device A (POS) │              │Device B (Web)   │
└────────┬────────┘              └────────┬────────┘
         │                                │
         │ 1. Lock row + Read stock = 1   │ 1. Wait... (row locked)
         │    🔒 LOCKED                    │    ⏳
         │                                │
         │ 2. Check: 1 >= 1 ✓             │    ⏳ Still waiting
         │                                │
         │ 3. Update: 1 - 1 = 0           │    ⏳ Still waiting
         │                                │
         │ 4. Commit + Unlock             │    ⏳ Still waiting
         │    🔓 UNLOCKED                  │
         │                                │ 2. Lock row + Read stock = 0
         │                                │    🔒 LOCKED
         │                                │
         │                                │ 3. Check: 0 >= 1 ✗
         │                                │
         │                                │ 4. Return error
         │                                │    "Insufficient stock"
         │                                │    🔓 UNLOCKED
         │                                │
         └────────┬────────────────────────┘
                  │
                  ▼
         ✅ ONE SUCCEEDS, ONE FAILS
         Database shows: 0 ✅
         No negative stock! ✅
```

---

## 📊 **Database Transaction Flow**

```
┌──────────────────────────────────────────────────────────┐
│              Order Creation Transaction                   │
└──────────────────────────────────────────────────────────┘

START TRANSACTION
    │
    ├─ Step 1: Lock Product Rows
    │   │
    │   └─> SELECT * FROM products 
    │       WHERE id IN (...)
    │       FOR UPDATE  🔒
    │
    ├─ Step 2: Validate Stock
    │   │
    │   ├─> Product A: Stock = 100, Need = 2 ✅
    │   └─> Product B: Stock = 5, Need = 10 ❌
    │
    │   If ANY product insufficient:
    │   └─> ROLLBACK ❌
    │       EXIT
    │
    ├─ Step 3: Create Order Record
    │   │
    │   └─> INSERT INTO orders (
    │       brand_id, channel_id, 
    │       customer_name, total, ...
    │       ) VALUES (...)
    │
    ├─ Step 4: Update Product Stock
    │   │
    │   ├─> UPDATE products 
    │   │   SET stock_quantity = stock_quantity - 2
    │   │   WHERE id = 'product-a'
    │   │
    │   └─> UPDATE products 
    │       SET last_sold_at = NOW()
    │       WHERE id = 'product-a'
    │
    ├─ Step 5: Create Inventory Transactions
    │   │
    │   └─> INSERT INTO inventory_transactions (
    │       product_id, transaction_type, 
    │       quantity_change, quantity_before,
    │       quantity_after, channel_id, order_id
    │       ) VALUES (
    │       'product-a', 'sale', -2, 100, 98,
    │       'channel-pos', 'order-123'
    │       )
    │
COMMIT ✅
    │
    └─ Step 6: Broadcast WebSocket Events
        │
        ├─> Event: order_created
        └─> Event: inventory_updated
```

---

## 🌐 **Real-Time Sync Flow**

```
Order Created on Device A
         │
         ▼
  Backend Commits
         │
         ├─────────────┬─────────────┬─────────────┐
         │             │             │             │
         ▼             ▼             ▼             ▼
   WebSocket     WebSocket     WebSocket     WebSocket
   Device A      Device B      Device C      Device D
   (POS)         (POS)         (Web)         (Mobile)
         │             │             │             │
         ▼             ▼             ▼             ▼
   Update UI     Update UI     Update UI     Update UI
   Stock: 98     Stock: 98     Stock: 98     Stock: 98
         │             │             │             │
         └─────────────┴─────────────┴─────────────┘
                       │
                       ▼
          All devices synchronized ✅
          
Latency: < 500ms (typically 50-100ms)
```

---

## 📦 **Inventory Transaction Log**

```
Product: Blue T-Shirt (ID: abc-123)

┌─────────────────────────────────────────────────────────────────┐
│                    Transaction History                          │
├─────────┬──────┬────────┬────────┬────────┬──────────┬─────────┤
│  Date   │ Type │ Change │ Before │ After  │ Channel  │ Ref     │
├─────────┼──────┼────────┼────────┼────────┼──────────┼─────────┤
│ Dec 16  │Restock│  +100 │    0   │  100   │  Manual  │ INV-001 │
│ 10:00   │      │        │        │        │          │         │
├─────────┼──────┼────────┼────────┼────────┼──────────┼─────────┤
│ Dec 16  │ Sale │   -2   │  100   │   98   │   POS    │ ORD-023 │
│ 10:30   │      │        │        │        │          │         │
├─────────┼──────┼────────┼────────┼────────┼──────────┼─────────┤
│ Dec 16  │ Sale │   -3   │   98   │   95   │ Facebook │ ORD-024 │
│ 11:15   │      │        │        │        │          │         │
├─────────┼──────┼────────┼────────┼────────┼──────────┼─────────┤
│ Dec 16  │Return│   +1   │   95   │   96   │   POS    │ ORD-023 │
│ 14:20   │      │        │        │        │          │         │
├─────────┼──────┼────────┼────────┼────────┼──────────┼─────────┤
│ Dec 16  │Adjust│   -1   │   96   │   95   │  Manual  │ Missing │
│ 18:00   │      │        │        │        │          │ item    │
└─────────┴──────┴────────┴────────┴────────┴──────────┴─────────┘

Benefits:
✅ Full audit trail
✅ Can explain any stock discrepancy
✅ Track channel performance
✅ Support refunds/returns
✅ Regulatory compliance
```

---

## 📈 **Multi-Channel Dashboard Data Flow**

```
┌─────────────────────────────────────────────────────────────┐
│                    Dashboard Request                         │
│   GET /api/v1/brands/abc/analytics/multi-channel            │
└──────────────────────────┬──────────────────────────────────┘
                           │
                           ▼
              ┌────────────────────────┐
              │  Query Views (Fast!)   │
              │                        │
              │  v_sales_by_channel    │
              │  v_channel_performance │
              │  v_inventory_status    │
              └────────┬───────────────┘
                       │
         ┌─────────────┼─────────────┬─────────────┐
         │             │             │             │
         ▼             ▼             ▼             ▼
    ┌────────┐   ┌─────────┐   ┌─────────┐   ┌─────────┐
    │  POS   │   │Facebook │   │ Website │   │Instagram│
    │        │   │         │   │         │   │         │
    │$12,000 │   │ $25,000 │   │ $18,000 │   │ $8,000  │
    │40 orders   │85 orders│   │62 orders│   │30 orders│
    └────────┘   └─────────┘   └─────────┘   └─────────┘
         │             │             │             │
         └─────────────┴─────────────┴─────────────┘
                       │
                       ▼
              ┌────────────────┐
              │  JSON Response │
              │  {             │
              │    total: 63K  │
              │    by_channel  │
              │  }             │
              └────────────────┘
```

---

## 🔄 **Stock Adjustment Flow**

```
Merchant discovers stock discrepancy
         │
         ▼
  Physical count: 95 items
  System shows: 100 items
         │
         ▼
  POST /api/v1/inventory/:product_id/adjust
  {
    "new_quantity": 95,
    "reason": "Physical stocktake - 5 items missing"
  }
         │
         ▼
  ┌─────────────────────────┐
  │ Backend Process:        │
  │ 1. Lock product row     │
  │ 2. Read current: 100    │
  │ 3. Calculate change: -5 │
  │ 4. Create transaction:  │
  │    type: "adjustment"   │
  │    change: -5           │
  │    before: 100          │
  │    after: 95            │
  │ 5. Update product: 95   │
  │ 6. Commit               │
  └─────────┬───────────────┘
            │
            ▼
  Broadcast: inventory_updated
            │
    ┌───────┴───────┐
    │               │
    ▼               ▼
  All Devices   Audit Log
  Updated       Created
  
  Result: Stock corrected, full audit trail ✅
```

---

## 🎯 **Multi-Brand Architecture**

```
┌──────────────────────────────────────────────────────────────┐
│                   User Account (Owner)                       │
└──────────────────────────┬───────────────────────────────────┘
                           │
           ┌───────────────┼───────────────┬──────────────┐
           │               │               │              │
           ▼               ▼               ▼              ▼
    ┌──────────┐    ┌──────────┐    ┌──────────┐   ┌──────────┐
    │ Brand A  │    │ Brand B  │    │ Brand C  │   │ Brand D  │
    │ Fashion  │    │Cosmetics │    │  Food    │   │  Shoes   │
    └─────┬────┘    └─────┬────┘    └─────┬────┘   └─────┬────┘
          │               │               │              │
          │               │               │              │
    ┌─────┴────┐    ┌─────┴────┐    ┌─────┴────┐   ┌─────┴────┐
    │Inventory │    │Inventory │    │Inventory │   │Inventory │
    │100 items │    │ 50 items │    │ 30 items │   │ 80 items │
    └─────┬────┘    └─────┬────┘    └─────┬────┘   └─────┬────┘
          │               │               │              │
    ┌─────┴─────┐   ┌─────┴─────┐   ┌─────┴─────┐  ┌─────┴─────┐
    │3 Channels │   │2 Channels │   │4 Channels │  │2 Channels │
    │• POS      │   │• Facebook │   │• POS      │  │• Website  │
    │• Facebook │   │• Instagram│   │• Website  │  │• Shopee   │
    │• Website  │   │           │   │• Facebook │  │           │
    │           │   │           │   │• TikTok   │  │           │
    └───────────┘   └───────────┘   └───────────┘  └───────────┘

Key: Each brand = Independent inventory + channels
     No cross-brand stock sharing (correct!) ✅
```

---

## 🧪 **Testing Scenario**

```
Test: Concurrent Sales (2 devices, 1 item left)

Device A (POS)                    Device B (Website)
     │                                  │
     │ T=0ms                            │ T=0ms
     ├─ Click "Complete Sale"           ├─ Click "Place Order"
     │                                  │
     │ T=10ms                           │ T=11ms
     ├─ API Request Received            ├─ API Request Received
     │                                  │
     │ T=15ms                           │ T=16ms
     ├─ Lock Row + Read Stock=1         │ Wait (row locked) ⏳
     │  🔒 LOCKED                        │
     │                                  │
     │ T=20ms                           │ Still waiting ⏳
     ├─ Check: 1 >= 1 ✅                │
     │                                  │
     │ T=25ms                           │ Still waiting ⏳
     ├─ Update Stock: 1 - 1 = 0         │
     │                                  │
     │ T=30ms                           │ Still waiting ⏳
     ├─ Create Transaction              │
     │                                  │
     │ T=35ms                           │ T=35ms
     ├─ Commit + Unlock                 ├─ Lock Row + Read Stock=0
     │  🔓 UNLOCKED                      │  🔒 LOCKED
     │                                  │
     │ T=40ms                           │ T=36ms
     ├─ Return Success ✅               ├─ Check: 0 >= 1 ❌
     │                                  │
     │                                  │ T=37ms
     │                                  ├─ Rollback
     │                                  │  🔓 UNLOCKED
     │                                  │
     │                                  │ T=38ms
     │                                  ├─ Return Error ❌
     │                                  │  "Insufficient stock"
     │                                  │
     └──────────────────────────────────┴────────────────────
                        │
                        ▼
                  Result: ✅
                  - Device A: Success
                  - Device B: Failed gracefully
                  - Final Stock: 0 (correct)
                  - No negative stock!
```

---

## 📊 **Performance Metrics**

```
┌──────────────────────────────────────────────────────────┐
│                 Performance Targets                       │
├──────────────────────┬───────────────┬───────────────────┤
│ Metric               │ Target        │ Critical          │
├──────────────────────┼───────────────┼───────────────────┤
│ Order Creation       │ < 200ms       │ < 500ms           │
│ Inventory Update     │ < 50ms        │ < 100ms           │
│ WebSocket Broadcast  │ < 100ms       │ < 300ms           │
│ API Response (p95)   │ < 200ms       │ < 500ms           │
│ Concurrent Orders    │ 100/sec       │ 50/sec            │
│ Database Query       │ < 50ms        │ < 100ms           │
└──────────────────────┴───────────────┴───────────────────┘
```

---

## 🎯 **Summary Diagram**

```
Single Inventory (Brand-Based) ✅
        │
        ├─────┬─────┬─────┬─────┬─────┐
        │     │     │     │     │     │
        ▼     ▼     ▼     ▼     ▼     ▼
       POS   FB   Web   IG   TT  Shopee
        │     │     │     │     │     │
        └─────┴─────┴─────┴─────┴─────┘
                    │
                    ▼
            Real-time sync
                    │
        ┌───────────┼───────────┐
        │           │           │
        ▼           ▼           ▼
    Devices    WebSocket   Database
    Updated    Events      Logs
    
    = Zero overselling
    = Full audit trail
    = Multi-channel visibility
    = Scalable architecture
```

---

**All diagrams ready for implementation!** 🚀

See full technical spec: `MULTI_CHANNEL_SALES_ARCHITECTURE.md`
