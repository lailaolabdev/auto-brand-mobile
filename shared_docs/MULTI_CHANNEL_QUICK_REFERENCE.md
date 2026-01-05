# 🚀 Multi-Channel Sales - Quick Reference

**For Backend Team** | December 16, 2025

---

## ✅ **Can We Do This? YES!**

Your current brand-based architecture is **PERFECT** for multi-channel sales.

**Why:**
- ✅ Already brand-centric (not branch-based)
- ✅ Products have `brand_id` + `stock_quantity`
- ✅ Orders track `source` field
- ✅ Simple to extend (3 new tables + API enhancements)

---

## 🎯 **Core Concept**

```
Single Brand
  └── Single Inventory (100 T-Shirts)
      └── Multiple Sales Channels
          ├── POS (sells 20)
          ├── Facebook (sells 30)
          ├── Website (sells 25)
          └── Instagram (sells 15)
          
Result: 10 T-Shirts left (auto-synced across all channels)
```

---

## 📊 **Database Changes (3 New Tables)**

### **1. Sales Channels**
```sql
CREATE TABLE sales_channels (
  id UUID PRIMARY KEY,
  brand_id UUID NOT NULL,
  channel_type VARCHAR(50),  -- 'pos', 'facebook', 'website', etc.
  channel_name VARCHAR(255),
  is_active BOOLEAN DEFAULT true,
  configuration JSONB,
  created_at TIMESTAMP
);
```

### **2. Inventory Transactions** ⭐ CRITICAL
```sql
CREATE TABLE inventory_transactions (
  id UUID PRIMARY KEY,
  product_id UUID NOT NULL,
  brand_id UUID NOT NULL,
  transaction_type VARCHAR(50),  -- 'sale', 'return', 'restock', etc.
  quantity_change INT,           -- Negative for sales
  quantity_before INT,
  quantity_after INT,
  channel_id UUID,
  order_id UUID,
  reason TEXT,
  performed_by UUID,
  created_at TIMESTAMP
);
```

### **3. Product Table Updates**
```sql
ALTER TABLE products 
  ADD COLUMN low_stock_threshold INT DEFAULT 10,
  ADD COLUMN reserved_stock INT DEFAULT 0,
  ADD COLUMN available_stock INT,  -- Computed: stock - reserved
  ADD COLUMN last_sold_at TIMESTAMP,
  ADD COLUMN last_restocked_at TIMESTAMP;
```

---

## 🔒 **CRITICAL: Prevent Race Conditions**

### **Problem:**
```
Time 10:00:00 - Customer A buys last item (Facebook)
Time 10:00:00 - Customer B buys last item (POS)
Result without locking: -1 stock ❌
```

### **Solution: Row-Level Locking**
```go
// ALWAYS lock row when checking stock
tx.Clauses(clause.Locking{Strength: "UPDATE"}).
    Where("id = ?", productID).
    First(&product)

// Check stock
if product.StockQuantity < quantity {
    return error("insufficient stock")
}

// Update stock
tx.Model(&product).Update("stock_quantity", newQty)
tx.Commit()
```

**This ensures one request completes before the other starts!** ✅

---

## 📡 **New API Endpoints**

### **1. List Sales Channels**
```
GET /api/v1/brands/:id/channels
```

### **2. Create Order (Multi-Channel)**
```
POST /api/v1/brands/:id/orders
{
  "channel_id": "uuid",
  "channel_type": "pos",
  "items": [...],
  "payment_method": "cash"
}
```

### **3. Inventory Status**
```
GET /api/v1/brands/:id/inventory
Response: {
  "product_id": "...",
  "stock_quantity": 25,
  "available_stock": 22,
  "reserved_stock": 3,
  "stock_status": "in_stock",
  "sales_by_channel": [...]
}
```

### **4. Inventory Transactions History**
```
GET /api/v1/brands/:id/inventory/:product_id/transactions
```

### **5. Manual Stock Adjustment**
```
POST /api/v1/brands/:id/inventory/:product_id/adjust
{
  "new_quantity": 95,
  "reason": "Physical stocktake"
}
```

---

## 🔌 **New WebSocket Events**

### **1. Inventory Updated**
```json
{
  "type": "inventory_updated",
  "data": {
    "product_id": "uuid",
    "old_quantity": 100,
    "new_quantity": 98,
    "change": -2,
    "channel_type": "pos"
  }
}
```

### **2. Low Stock Alert**
```json
{
  "type": "low_stock_alert",
  "data": {
    "product_id": "uuid",
    "product_name": "T-Shirt",
    "current_stock": 8,
    "threshold": 10
  }
}
```

### **3. Out of Stock**
```json
{
  "type": "out_of_stock",
  "data": {
    "product_id": "uuid",
    "product_name": "T-Shirt"
  }
}
```

---

## ⚡ **Order Creation Logic (CRITICAL)**

```go
func CreateOrder(req CreateOrderRequest) {
    // 1. Start transaction
    tx := db.Begin()
    
    // 2. Lock products and check stock
    for _, item := range req.Items {
        var product Product
        tx.Clauses(clause.Locking{Strength: "UPDATE"}).
            Where("id = ?", item.ProductID).
            First(&product)
        
        if product.StockQuantity < item.Quantity {
            tx.Rollback()
            return error("Insufficient stock")
        }
    }
    
    // 3. Create order
    tx.Create(&order)
    
    // 4. Update stock + create transaction records
    for _, item := range req.Items {
        // Update stock
        tx.Model(&Product{}).
            Where("id = ?", item.ProductID).
            Update("stock_quantity", gorm.Expr("stock_quantity - ?", item.Quantity))
        
        // Create inventory transaction
        tx.Create(&InventoryTransaction{
            ProductID:      item.ProductID,
            TransactionType: "sale",
            QuantityChange: -item.Quantity,
            ChannelID:      req.ChannelID,
            OrderID:        order.ID,
        })
    }
    
    // 5. Commit
    tx.Commit()
    
    // 6. Broadcast WebSocket events
    wsHub.BroadcastToBrand(brandID, InventoryUpdateEvent{...})
}
```

---

## 🧪 **Testing Checklist**

- [ ] Two devices sell last item simultaneously → One succeeds, one fails ✅
- [ ] Stock never goes negative ✅
- [ ] Every order has inventory transaction record ✅
- [ ] WebSocket events broadcast to all devices ✅
- [ ] Low stock alert triggers at threshold ✅
- [ ] Out of stock prevents new orders ✅

---

## 📋 **Implementation Order**

### **Week 1: Database**
1. Create 3 new tables
2. Add product fields
3. Add indexes
4. Migrate existing data

### **Week 2: Core APIs**
1. Sales channels CRUD
2. Enhanced order creation (with locking!)
3. Inventory transactions API
4. Analytics endpoints

### **Week 3: Real-Time**
1. WebSocket events
2. Broadcasting logic
3. Concurrency testing

### **Week 4: Testing**
1. Race condition tests
2. Load testing
3. End-to-end testing

---

## ⚠️ **Common Mistakes to Avoid**

### ❌ **Don't:**
- Update stock without locking
- Update stock without transaction record
- Forget to broadcast WebSocket events
- Allow negative stock

### ✅ **Do:**
- Use row-level locking
- Create transaction record for every change
- Broadcast events after commit
- Add CHECK constraints

---

## 🎯 **Success = 4 Things**

1. **Atomic Operations** (stock + transaction in one DB transaction)
2. **Row Locking** (prevent race conditions)
3. **Audit Trail** (every change logged)
4. **Real-Time Sync** (WebSocket to all devices)

---

## 📚 **Full Documentation**

See: `MULTI_CHANNEL_SALES_ARCHITECTURE.md` (complete guide)

---

## 🚀 **Bottom Line**

✅ Current architecture supports this  
✅ Brand-based approach is correct (better than branch-based)  
✅ 3-5 weeks implementation  
✅ Will scale to 10,000+ merchants  

**This is the foundation for your Super App! 🎯**
