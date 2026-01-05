# 🏪 Multi-Channel Sales Architecture
**Version**: 1.0  
**Date**: December 16, 2025  
**Status**: 🎯 Implementation Guide for Backend Team

---

## 📋 Executive Summary

This document outlines how to implement **"Single Inventory, Multi-Channel Sales"** architecture for the AppZap platform.

### ✅ **Key Question: Can Current Architecture Support This?**

**YES! Your current brand-based architecture is PERFECT for this use case.**

**Why it works:**
- ✅ Already brand-centric (not branch-centric)
- ✅ Products already have `brand_id` and `stock_quantity`
- ✅ Orders already track `source` field
- ✅ WebSocket already broadcasts brand-level events
- ✅ No unnecessary complexity of branch management

**What needs to be added:**
- Sales channel tracking (minor)
- Inventory transaction log (new)
- Real-time stock sync (enhancement)
- Multi-channel dashboard (new APIs)

---

## 🏗️ **Architecture Comparison**

### ❌ **Branch-Based Architecture (Traditional POS)**
```
Company
  └── Branch A (Physical Store)
      ├── Inventory (separate stock)
      ├── Staff
      └── POS Terminal
  └── Branch B (Online Store)
      ├── Inventory (separate stock)
      └── Website
  └── Branch C (Market Stall)
      ├── Inventory (separate stock)
      └── Mobile POS

Problem: Stock is separated, requires inter-branch transfers
```

### ✅ **Brand-Based Architecture (Your Approach - Better!)**
```
Brand
  ├── Single Inventory (one stock pool)
  │   └── Product A: 100 units
  │
  └── Multiple Sales Channels (all draw from same stock)
      ├── POS App (sells 2 units)
      ├── Facebook Shop (sells 3 units)
      ├── Instagram DM (sells 1 unit)
      ├── Website (sells 5 units)
      └── TikTok Shop (sells 4 units)

Result: Real-time stock sync, no transfers needed, simple!
```

---

## 🎯 **Use Case Scenarios**

### **Scenario 1: Small Merchant (Online + Market Stall)**
```
Merchant: Lao Fashion Boutique
├── Stock: 50 T-shirts (single inventory)
└── Sales Channels:
    ├── Facebook Page (sells 20 via chat)
    ├── Weekend Market (sells 15 via POS app)
    └── Instagram DM (sells 10 via chat)
    
Result: Inventory automatically syncs = 5 T-shirts left
```

### **Scenario 2: Growing Business (Multiple Channels)**
```
Merchant: Thai Cosmetics Brand
├── Stock: 200 lipsticks (single warehouse)
└── Sales Channels:
    ├── Physical Store (sells 50 via POS)
    ├── Website (sells 80 via online checkout)
    ├── Facebook Live (sells 40 via comments)
    ├── TikTok Shop (sells 20 via link)
    └── Lazada (sells 10 via API integration)
    
Result: Inventory = 0, auto-trigger restock alert
```

### **Scenario 3: Enterprise (Multi-Brand)**
```
User Account: Shop Owner
├── Brand A: Clothing (150 products, 3 channels)
├── Brand B: Accessories (80 products, 2 channels)
└── Brand C: Shoes (120 products, 4 channels)

Each brand: Independent inventory + channels
No cross-brand inventory sharing (correct!)
```

---

## 🗄️ **Database Schema Changes**

### **1. Sales Channels Table (NEW)**

Track all sales channels for each brand:

```sql
CREATE TABLE sales_channels (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  brand_id UUID NOT NULL REFERENCES brand_profiles(id) ON DELETE CASCADE,
  
  -- Channel identification
  channel_type VARCHAR(50) NOT NULL, 
    -- 'pos', 'facebook', 'instagram', 'website', 'tiktok', 'shopee', 'lazada', 'api'
  channel_name VARCHAR(255) NOT NULL,
  
  -- Channel configuration
  is_active BOOLEAN DEFAULT true,
  configuration JSONB DEFAULT '{}',
    -- Store channel-specific settings like:
    -- { "store_url": "...", "api_key": "...", "location": "..." }
  
  -- Metadata
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  
  CONSTRAINT unique_brand_channel UNIQUE(brand_id, channel_type, channel_name)
);

CREATE INDEX idx_sales_channels_brand ON sales_channels(brand_id);
CREATE INDEX idx_sales_channels_active ON sales_channels(brand_id, is_active) WHERE is_active = true;

-- Example data
INSERT INTO sales_channels (brand_id, channel_type, channel_name, configuration) VALUES
  ('brand-uuid', 'pos', 'Mobile POS', '{"device": "iPhone 12"}'),
  ('brand-uuid', 'facebook', 'My Fashion Page', '{"page_id": "fb-page-123"}'),
  ('brand-uuid', 'website', 'Official Store', '{"url": "shop.example.com/mybrand"}'),
  ('brand-uuid', 'instagram', '@myfashion_lao', '{"handle": "myfashion_lao"}');
```

---

### **2. Inventory Transactions Table (NEW - Critical!)**

**Why we need this:**
- Track every stock change (audit trail)
- Enable inventory reconciliation
- Support returns/refunds
- Generate stock reports
- Debug inventory issues

```sql
CREATE TABLE inventory_transactions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  product_id UUID NOT NULL REFERENCES products(id) ON DELETE CASCADE,
  brand_id UUID NOT NULL REFERENCES brand_profiles(id) ON DELETE CASCADE,
  
  -- Transaction details
  transaction_type VARCHAR(50) NOT NULL,
    -- 'sale', 'return', 'adjustment', 'restock', 'damage', 'transfer'
  quantity_change INT NOT NULL,
    -- Negative for outgoing (sales), positive for incoming (restock)
  quantity_before INT NOT NULL,
  quantity_after INT NOT NULL,
  
  -- Source tracking
  channel_id UUID REFERENCES sales_channels(id),
  order_id UUID REFERENCES orders(id),
  reference_type VARCHAR(50),
    -- 'order', 'manual_adjustment', 'pos_sale', 'stocktake', 'supplier_delivery'
  reference_id UUID,
  
  -- Metadata
  reason TEXT,
  performed_by UUID REFERENCES users(id),
  metadata JSONB DEFAULT '{}',
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  
  CONSTRAINT valid_quantity CHECK (quantity_after >= 0)
);

CREATE INDEX idx_inventory_transactions_product ON inventory_transactions(product_id);
CREATE INDEX idx_inventory_transactions_brand ON inventory_transactions(brand_id);
CREATE INDEX idx_inventory_transactions_channel ON inventory_transactions(channel_id);
CREATE INDEX idx_inventory_transactions_order ON inventory_transactions(order_id);
CREATE INDEX idx_inventory_transactions_date ON inventory_transactions(created_at DESC);

-- Example transaction
INSERT INTO inventory_transactions (
  product_id, brand_id, transaction_type, 
  quantity_change, quantity_before, quantity_after,
  channel_id, order_id, reason, performed_by
) VALUES (
  'product-uuid', 'brand-uuid', 'sale',
  -2, 100, 98,
  'pos-channel-uuid', 'order-uuid', 'Walk-in sale', 'user-uuid'
);
```

---

### **3. Update Products Table**

Add low stock alerts and multi-channel tracking:

```sql
ALTER TABLE products 
  -- Low stock alert
  ADD COLUMN low_stock_threshold INT DEFAULT 10,
  ADD COLUMN enable_stock_alerts BOOLEAN DEFAULT true,
  
  -- Stock tracking
  ADD COLUMN reserved_stock INT DEFAULT 0,
    -- Stock reserved for pending orders (not yet confirmed)
  ADD COLUMN available_stock INT GENERATED ALWAYS AS 
    (stock_quantity - COALESCE(reserved_stock, 0)) STORED,
    -- Computed field: actual available stock
  
  -- Multi-channel metadata
  ADD COLUMN last_sold_at TIMESTAMP WITH TIME ZONE,
  ADD COLUMN last_restocked_at TIMESTAMP WITH TIME ZONE;

-- Add indexes
CREATE INDEX idx_products_low_stock ON products(brand_id, available_stock) 
  WHERE available_stock <= low_stock_threshold;
CREATE INDEX idx_products_out_of_stock ON products(brand_id) 
  WHERE available_stock <= 0;
```

---

### **4. Update Orders Table**

Enhance order source tracking:

```sql
ALTER TABLE orders
  -- Enhanced channel tracking
  ADD COLUMN channel_id UUID REFERENCES sales_channels(id),
  ADD COLUMN channel_type VARCHAR(50),
    -- Denormalized for quick filtering: 'pos', 'facebook', 'website', etc.
  
  -- Stock reservation
  ADD COLUMN stock_reserved_at TIMESTAMP WITH TIME ZONE,
  ADD COLUMN stock_committed_at TIMESTAMP WITH TIME ZONE,
    -- Reserved: pending payment, Committed: payment confirmed
  
  -- POS-specific fields
  ADD COLUMN pos_metadata JSONB DEFAULT '{}';
    -- { "terminal_id": "...", "staff_id": "...", "cash_amount": 100, "change": 20 }

-- Update existing orders to populate channel_type from source
UPDATE orders SET channel_type = 
  CASE 
    WHEN source = 'facebook' THEN 'facebook'
    WHEN source = 'instagram' THEN 'instagram'
    WHEN source = 'manual' THEN 'pos'
    ELSE source
  END;

-- Add indexes
CREATE INDEX idx_orders_channel ON orders(brand_id, channel_type);
CREATE INDEX idx_orders_channel_date ON orders(brand_id, channel_id, created_at DESC);
```

---

### **5. Create Views for Easy Querying**

#### **a) Multi-Channel Sales Summary**
```sql
CREATE VIEW v_sales_by_channel AS
SELECT 
  o.brand_id,
  o.channel_type,
  sc.channel_name,
  DATE(o.created_at) as sale_date,
  COUNT(*) as order_count,
  SUM(o.total) as total_revenue,
  SUM(o.subtotal) as subtotal_revenue,
  AVG(o.total) as average_order_value
FROM orders o
LEFT JOIN sales_channels sc ON o.channel_id = sc.id
WHERE o.status NOT IN ('cancelled', 'refunded')
GROUP BY o.brand_id, o.channel_type, sc.channel_name, DATE(o.created_at);

-- Usage: SELECT * FROM v_sales_by_channel WHERE brand_id = '...' ORDER BY sale_date DESC;
```

#### **b) Real-Time Inventory Status**
```sql
CREATE VIEW v_inventory_status AS
SELECT 
  p.id as product_id,
  p.brand_id,
  p.name as product_name,
  p.sku,
  p.stock_quantity,
  p.reserved_stock,
  p.available_stock,
  p.low_stock_threshold,
  CASE 
    WHEN p.available_stock <= 0 THEN 'out_of_stock'
    WHEN p.available_stock <= p.low_stock_threshold THEN 'low_stock'
    ELSE 'in_stock'
  END as stock_status,
  p.last_sold_at,
  p.last_restocked_at,
  -- Last 7 days sales velocity
  (SELECT COUNT(*) FROM inventory_transactions it 
   WHERE it.product_id = p.id 
     AND it.transaction_type = 'sale' 
     AND it.created_at >= NOW() - INTERVAL '7 days') as sales_last_7_days,
  -- Calculate days until out of stock
  CASE 
    WHEN p.available_stock > 0 THEN
      p.available_stock / NULLIF((
        SELECT ABS(SUM(quantity_change))::FLOAT / 7 
        FROM inventory_transactions it
        WHERE it.product_id = p.id 
          AND it.transaction_type = 'sale'
          AND it.created_at >= NOW() - INTERVAL '7 days'
      ), 0)
    ELSE 0
  END as estimated_days_until_stockout
FROM products p
WHERE p.status = 'active';

-- Usage: SELECT * FROM v_inventory_status WHERE brand_id = '...' AND stock_status = 'low_stock';
```

#### **c) Channel Performance**
```sql
CREATE VIEW v_channel_performance AS
SELECT 
  sc.id as channel_id,
  sc.brand_id,
  sc.channel_type,
  sc.channel_name,
  sc.is_active,
  COUNT(DISTINCT o.id) as total_orders,
  COUNT(DISTINCT DATE(o.created_at)) as active_days,
  SUM(o.total) as total_revenue,
  AVG(o.total) as avg_order_value,
  MAX(o.created_at) as last_sale_at,
  -- Today's sales
  COUNT(DISTINCT o.id) FILTER (WHERE DATE(o.created_at) = CURRENT_DATE) as orders_today,
  SUM(o.total) FILTER (WHERE DATE(o.created_at) = CURRENT_DATE) as revenue_today
FROM sales_channels sc
LEFT JOIN orders o ON sc.id = o.channel_id 
  AND o.status NOT IN ('cancelled', 'refunded')
GROUP BY sc.id, sc.brand_id, sc.channel_type, sc.channel_name, sc.is_active;

-- Usage: SELECT * FROM v_channel_performance WHERE brand_id = '...' ORDER BY revenue_today DESC;
```

---

## 🔌 **API Endpoints (Backend Implementation)**

### **1. Sales Channels Management**

#### **GET `/api/v1/brands/:brand_id/channels`**
Get all sales channels for a brand

**Response:**
```json
{
  "data": [
    {
      "id": "uuid",
      "brand_id": "uuid",
      "channel_type": "pos",
      "channel_name": "Mobile POS",
      "is_active": true,
      "configuration": {
        "device": "iPhone 12",
        "location": "Market Stall"
      },
      "stats": {
        "total_orders": 145,
        "total_revenue": 45000,
        "orders_today": 8,
        "revenue_today": 2400,
        "last_sale_at": "2025-12-16T10:30:00Z"
      },
      "created_at": "2025-12-01T10:00:00Z"
    },
    {
      "id": "uuid",
      "brand_id": "uuid",
      "channel_type": "facebook",
      "channel_name": "My Fashion Page",
      "is_active": true,
      "configuration": {
        "page_id": "fb-page-123",
        "page_url": "facebook.com/myfashion"
      },
      "stats": {
        "total_orders": 320,
        "total_revenue": 125000,
        "orders_today": 15,
        "revenue_today": 5200,
        "last_sale_at": "2025-12-16T11:15:00Z"
      },
      "created_at": "2025-11-15T10:00:00Z"
    }
  ]
}
```

**Implementation:**
```go
// Handler
func (h *BrandHandler) GetSalesChannels(c *gin.Context) {
    brandID := c.Param("brand_id")
    
    var channels []SalesChannel
    err := h.db.Where("brand_id = ?", brandID).
        Order("created_at DESC").
        Find(&channels).Error
    
    if err != nil {
        c.JSON(500, ErrorResponse{Error: "Failed to fetch channels"})
        return
    }
    
    // Enrich with stats from v_channel_performance view
    for i := range channels {
        var stats ChannelStats
        h.db.Raw(`
            SELECT total_orders, total_revenue, orders_today, 
                   revenue_today, last_sale_at
            FROM v_channel_performance 
            WHERE channel_id = ?
        `, channels[i].ID).Scan(&stats)
        
        channels[i].Stats = stats
    }
    
    c.JSON(200, gin.H{"data": channels})
}
```

---

#### **POST `/api/v1/brands/:brand_id/channels`**
Create a new sales channel

**Request:**
```json
{
  "channel_type": "pos",
  "channel_name": "Market Stall POS",
  "configuration": {
    "location": "Weekend Market, Vientiane",
    "staff_name": "John Doe"
  }
}
```

**Response:**
```json
{
  "data": {
    "id": "uuid",
    "brand_id": "uuid",
    "channel_type": "pos",
    "channel_name": "Market Stall POS",
    "is_active": true,
    "configuration": { ... },
    "created_at": "2025-12-16T11:00:00Z"
  }
}
```

---

#### **PUT `/api/v1/brands/:brand_id/channels/:channel_id`**
Update sales channel (enable/disable, rename, etc.)

**Request:**
```json
{
  "is_active": false,
  "channel_name": "Old POS (Disabled)"
}
```

---

### **2. Inventory Management**

#### **GET `/api/v1/brands/:brand_id/inventory`**
Get inventory status with multi-channel insights

**Query Parameters:**
- `status` (optional): `all`, `in_stock`, `low_stock`, `out_of_stock`
- `channel_id` (optional): Filter by last sold channel
- `sort` (default: `name`): `name`, `stock`, `last_sold`, `velocity`
- `page`, `per_page`

**Response:**
```json
{
  "data": [
    {
      "product_id": "uuid",
      "name": "Blue T-Shirt",
      "sku": "TS-BLUE-001",
      "stock_quantity": 25,
      "reserved_stock": 3,
      "available_stock": 22,
      "low_stock_threshold": 10,
      "stock_status": "in_stock",
      "last_sold_at": "2025-12-16T10:30:00Z",
      "last_restocked_at": "2025-12-10T09:00:00Z",
      "sales_velocity": {
        "last_7_days": 18,
        "avg_per_day": 2.57,
        "estimated_days_until_stockout": 8
      },
      "sales_by_channel": [
        {"channel_type": "pos", "quantity_sold": 8},
        {"channel_type": "facebook", "quantity_sold": 7},
        {"channel_type": "website", "quantity_sold": 3}
      ]
    }
  ],
  "meta": {
    "total_products": 120,
    "in_stock": 95,
    "low_stock": 18,
    "out_of_stock": 7,
    "total_value": 245000
  }
}
```

**Implementation:**
```go
func (h *InventoryHandler) GetInventoryStatus(c *gin.Context) {
    brandID := c.Param("brand_id")
    status := c.DefaultQuery("status", "all")
    
    // Base query from view
    query := h.db.Table("v_inventory_status").
        Where("brand_id = ?", brandID)
    
    // Filter by status
    if status != "all" {
        query = query.Where("stock_status = ?", status)
    }
    
    var products []InventoryStatus
    query.Find(&products)
    
    // Enrich with channel breakdown
    for i := range products {
        var channelSales []ChannelSale
        h.db.Raw(`
            SELECT o.channel_type, SUM(oi.quantity) as quantity_sold
            FROM order_items oi
            JOIN orders o ON oi.order_id = o.id
            WHERE oi.product_id = ? 
              AND o.brand_id = ?
              AND o.created_at >= NOW() - INTERVAL '30 days'
            GROUP BY o.channel_type
        `, products[i].ProductID, brandID).Scan(&channelSales)
        
        products[i].SalesByChannel = channelSales
    }
    
    c.JSON(200, gin.H{"data": products, "meta": calculateMeta(products)})
}
```

---

#### **GET `/api/v1/brands/:brand_id/inventory/:product_id/transactions`**
Get inventory transaction history for a product

**Query Parameters:**
- `type` (optional): `sale`, `return`, `adjustment`, `restock`
- `channel_id` (optional): Filter by channel
- `from_date`, `to_date`
- `page`, `per_page`

**Response:**
```json
{
  "data": [
    {
      "id": "uuid",
      "transaction_type": "sale",
      "quantity_change": -2,
      "quantity_before": 100,
      "quantity_after": 98,
      "channel": {
        "id": "uuid",
        "type": "pos",
        "name": "Mobile POS"
      },
      "order_id": "uuid",
      "reason": "Walk-in sale",
      "performed_by": {
        "id": "uuid",
        "name": "John Doe"
      },
      "created_at": "2025-12-16T10:30:00Z"
    },
    {
      "id": "uuid",
      "transaction_type": "restock",
      "quantity_change": 50,
      "quantity_before": 50,
      "quantity_after": 100,
      "reason": "New shipment from supplier",
      "performed_by": {
        "id": "uuid",
        "name": "Admin User"
      },
      "created_at": "2025-12-15T14:00:00Z"
    }
  ],
  "meta": {
    "page": 1,
    "per_page": 20,
    "total": 145
  }
}
```

---

#### **POST `/api/v1/brands/:brand_id/inventory/:product_id/adjust`**
Manual inventory adjustment (stocktake, damage, etc.)

**Request:**
```json
{
  "adjustment_type": "stocktake",
  "new_quantity": 95,
  "reason": "Physical count found 5 missing items",
  "notes": "Possible shoplifting or miscount"
}
```

**Response:**
```json
{
  "data": {
    "transaction_id": "uuid",
    "product_id": "uuid",
    "quantity_before": 100,
    "quantity_after": 95,
    "quantity_change": -5,
    "transaction_type": "adjustment",
    "created_at": "2025-12-16T11:00:00Z"
  }
}
```

**Implementation:**
```go
func (h *InventoryHandler) AdjustInventory(c *gin.Context) {
    var req InventoryAdjustmentRequest
    if err := c.ShouldBindJSON(&req); err != nil {
        c.JSON(400, ErrorResponse{Error: "Invalid request"})
        return
    }
    
    productID := c.Param("product_id")
    brandID := c.Param("brand_id")
    userID := c.GetString("user_id")
    
    // Start transaction
    tx := h.db.Begin()
    
    // Get current stock
    var product Product
    tx.Where("id = ? AND brand_id = ?", productID, brandID).First(&product)
    
    quantityChange := req.NewQuantity - product.StockQuantity
    
    // Create transaction record
    transaction := InventoryTransaction{
        ProductID:       productID,
        BrandID:         brandID,
        TransactionType: "adjustment",
        QuantityChange:  quantityChange,
        QuantityBefore:  product.StockQuantity,
        QuantityAfter:   req.NewQuantity,
        Reason:          req.Reason,
        PerformedBy:     userID,
        Metadata:        map[string]interface{}{"notes": req.Notes},
    }
    tx.Create(&transaction)
    
    // Update product stock
    tx.Model(&product).Update("stock_quantity", req.NewQuantity)
    
    // Commit
    if err := tx.Commit().Error; err != nil {
        tx.Rollback()
        c.JSON(500, ErrorResponse{Error: "Failed to adjust inventory"})
        return
    }
    
    // Broadcast WebSocket event
    h.wsHub.BroadcastToBrand(brandID, WebSocketEvent{
        Type: "inventory_updated",
        Data: map[string]interface{}{
            "product_id": productID,
            "old_quantity": product.StockQuantity,
            "new_quantity": req.NewQuantity,
            "change": quantityChange,
        },
    })
    
    c.JSON(200, gin.H{"data": transaction})
}
```

---

### **3. Order Creation (Multi-Channel)**

#### **POST `/api/v1/brands/:brand_id/orders`**
Create order from any channel (POS, Manual, API)

**Request:**
```json
{
  "channel_id": "uuid",
  "channel_type": "pos",
  "customer_name": "John Doe",
  "customer_phone": "+85620123456",
  "items": [
    {
      "product_id": "uuid",
      "quantity": 2,
      "price": 25.00
    }
  ],
  "payment_method": "cash",
  "payment_status": "paid",
  "notes": "Walk-in customer",
  "pos_metadata": {
    "terminal_id": "POS-01",
    "staff_id": "uuid",
    "cash_received": 100,
    "change_given": 50
  }
}
```

**Response:**
```json
{
  "data": {
    "id": "uuid",
    "order_number": "ORD-20251216-0023",
    "brand_id": "uuid",
    "channel_id": "uuid",
    "channel_type": "pos",
    "status": "confirmed",
    "customer_name": "John Doe",
    "items": [...],
    "subtotal": 50.00,
    "delivery_fee": 0,
    "total": 50.00,
    "payment_method": "cash",
    "payment_status": "paid",
    "inventory_committed": true,
    "created_at": "2025-12-16T11:30:00Z"
  }
}
```

**Implementation (CRITICAL - Stock Deduction Logic):**
```go
func (h *OrderHandler) CreateOrder(c *gin.Context) {
    var req CreateOrderRequest
    if err := c.ShouldBindJSON(&req); err != nil {
        c.JSON(400, ErrorResponse{Error: "Invalid request"})
        return
    }
    
    brandID := c.Param("brand_id")
    userID := c.GetString("user_id")
    
    // Start transaction (IMPORTANT!)
    tx := h.db.Begin()
    defer func() {
        if r := recover(); r != nil {
            tx.Rollback()
        }
    }()
    
    // 1. Validate products and check stock availability
    var orderItems []OrderItem
    var inventoryTransactions []InventoryTransaction
    
    for _, item := range req.Items {
        var product Product
        err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).
            Where("id = ? AND brand_id = ?", item.ProductID, brandID).
            First(&product).Error
            
        if err != nil {
            tx.Rollback()
            c.JSON(404, ErrorResponse{Error: "Product not found"})
            return
        }
        
        // Check stock availability
        if product.StockQuantity < item.Quantity {
            tx.Rollback()
            c.JSON(400, ErrorResponse{
                Error: fmt.Sprintf("Insufficient stock for %s (available: %d, requested: %d)", 
                    product.Name, product.StockQuantity, item.Quantity),
            })
            return
        }
        
        // Calculate totals
        itemTotal := float64(item.Quantity) * item.Price
        
        orderItems = append(orderItems, OrderItem{
            ProductID:   item.ProductID,
            ProductName: product.Name,
            Quantity:    item.Quantity,
            Price:       item.Price,
            Total:       itemTotal,
        })
        
        // Prepare inventory transaction
        inventoryTransactions = append(inventoryTransactions, InventoryTransaction{
            ProductID:       item.ProductID,
            BrandID:         brandID,
            TransactionType: "sale",
            QuantityChange:  -item.Quantity,
            QuantityBefore:  product.StockQuantity,
            QuantityAfter:   product.StockQuantity - item.Quantity,
            ChannelID:       &req.ChannelID,
            ReferenceType:   "order",
            PerformedBy:     userID,
        })
    }
    
    // 2. Create order
    order := Order{
        ID:              uuid.New().String(),
        BrandID:         brandID,
        ChannelID:       &req.ChannelID,
        ChannelType:     req.ChannelType,
        Status:          "confirmed",
        CustomerName:    req.CustomerName,
        CustomerPhone:   req.CustomerPhone,
        Items:           orderItems,
        PaymentMethod:   req.PaymentMethod,
        PaymentStatus:   req.PaymentStatus,
        POSMetadata:     req.POSMetadata,
        StockCommittedAt: time.Now(),
    }
    
    // Calculate totals
    order.CalculateTotals()
    
    if err := tx.Create(&order).Error; err != nil {
        tx.Rollback()
        c.JSON(500, ErrorResponse{Error: "Failed to create order"})
        return
    }
    
    // 3. Update product stock and create inventory transactions
    for i, item := range req.Items {
        // Update stock
        err := tx.Model(&Product{}).
            Where("id = ? AND brand_id = ?", item.ProductID, brandID).
            UpdateColumn("stock_quantity", gorm.Expr("stock_quantity - ?", item.Quantity)).
            Error
            
        if err != nil {
            tx.Rollback()
            c.JSON(500, ErrorResponse{Error: "Failed to update inventory"})
            return
        }
        
        // Create transaction record
        inventoryTransactions[i].OrderID = &order.ID
        if err := tx.Create(&inventoryTransactions[i]).Error; err != nil {
            tx.Rollback()
            c.JSON(500, ErrorResponse{Error: "Failed to create transaction record"})
            return
        }
        
        // Update product last_sold_at
        tx.Model(&Product{}).
            Where("id = ?", item.ProductID).
            Update("last_sold_at", time.Now())
    }
    
    // 4. Commit transaction
    if err := tx.Commit().Error; err != nil {
        tx.Rollback()
        c.JSON(500, ErrorResponse{Error: "Failed to commit order"})
        return
    }
    
    // 5. Broadcast WebSocket events
    go func() {
        // Broadcast order created
        h.wsHub.BroadcastToBrand(brandID, WebSocketEvent{
            Type: "order_created",
            Data: order,
        })
        
        // Broadcast inventory updates for each product
        for _, trans := range inventoryTransactions {
            h.wsHub.BroadcastToBrand(brandID, WebSocketEvent{
                Type: "inventory_updated",
                Data: map[string]interface{}{
                    "product_id": trans.ProductID,
                    "old_quantity": trans.QuantityBefore,
                    "new_quantity": trans.QuantityAfter,
                    "change": trans.QuantityChange,
                    "reason": "order_created",
                    "order_id": order.ID,
                },
            })
        }
    }()
    
    c.JSON(201, gin.H{"data": order})
}
```

---

### **4. Analytics & Reports**

#### **GET `/api/v1/brands/:brand_id/analytics/multi-channel`**
Multi-channel sales analytics

**Query Parameters:**
- `from_date`, `to_date`
- `group_by`: `day`, `week`, `month`

**Response:**
```json
{
  "data": {
    "summary": {
      "total_orders": 450,
      "total_revenue": 325000,
      "avg_order_value": 722.22,
      "unique_customers": 280
    },
    "by_channel": [
      {
        "channel_type": "facebook",
        "channel_name": "My Fashion Page",
        "orders": 180,
        "revenue": 145000,
        "percentage": 44.6
      },
      {
        "channel_type": "pos",
        "channel_name": "Mobile POS",
        "orders": 150,
        "revenue": 98000,
        "percentage": 30.2
      },
      {
        "channel_type": "website",
        "channel_name": "Official Store",
        "orders": 90,
        "revenue": 65000,
        "percentage": 20.0
      },
      {
        "channel_type": "instagram",
        "channel_name": "@myfashion",
        "orders": 30,
        "revenue": 17000,
        "percentage": 5.2
      }
    ],
    "timeline": [
      {
        "date": "2025-12-16",
        "total_orders": 25,
        "total_revenue": 18500,
        "by_channel": {
          "facebook": 12000,
          "pos": 4500,
          "website": 2000
        }
      }
    ]
  }
}
```

---

## 🔌 **WebSocket Events (Real-Time Sync)**

### **New Events to Add:**

#### **1. Inventory Updated**
```json
{
  "type": "inventory_updated",
  "timestamp": "2025-12-16T11:30:00Z",
  "brand_id": "uuid",
  "data": {
    "product_id": "uuid",
    "product_name": "Blue T-Shirt",
    "old_quantity": 100,
    "new_quantity": 98,
    "change": -2,
    "reason": "order_created",
    "order_id": "uuid",
    "channel_type": "pos"
  }
}
```

**Frontend Action:**
- Update product list in real-time
- Show low stock alert if threshold reached
- Disable "Add to Cart" if out of stock

---

#### **2. Low Stock Alert**
```json
{
  "type": "low_stock_alert",
  "timestamp": "2025-12-16T11:30:00Z",
  "brand_id": "uuid",
  "data": {
    "product_id": "uuid",
    "product_name": "Blue T-Shirt",
    "current_stock": 8,
    "threshold": 10,
    "estimated_days_until_stockout": 3.2
  }
}
```

**Frontend Action:**
- Show notification: "⚠️ Blue T-Shirt is running low (8 left)"
- Add to restock list

---

#### **3. Out of Stock**
```json
{
  "type": "out_of_stock",
  "timestamp": "2025-12-16T11:30:00Z",
  "brand_id": "uuid",
  "data": {
    "product_id": "uuid",
    "product_name": "Blue T-Shirt",
    "last_sale_channel": "facebook"
  }
}
```

**Frontend Action:**
- Show notification: "❌ Blue T-Shirt is now out of stock"
- Mark as unavailable in product list
- Prevent new orders

---

## 🔒 **Concurrency & Race Condition Handling**

### **Problem: Multiple Channels Selling Same Product Simultaneously**

```
Scenario:
Product: Blue T-Shirt, Stock: 1 unit left

Time 10:30:00.000 - Customer A: Facebook order (1 unit)
Time 10:30:00.001 - Customer B: POS sale (1 unit)

Both requests arrive at the same time!
Without proper locking: Stock goes negative (-1) ❌
```

### **Solution: Database Row Locking**

```go
// ALWAYS use row-level locking when checking/updating stock
tx.Clauses(clause.Locking{Strength: "UPDATE"}).
    Where("id = ? AND brand_id = ?", productID, brandID).
    First(&product)

// This ensures:
// 1. Request A locks the row
// 2. Request B waits until A completes
// 3. Request B sees updated stock (0)
// 4. Request B fails with "insufficient stock"
// Result: Correct! ✅
```

### **Additional Safety: CHECK Constraints**

```sql
-- Already added in products table
ALTER TABLE products 
  ADD CONSTRAINT positive_stock CHECK (stock_quantity >= 0);

-- If somehow negative stock tries to save, database rejects it
```

---

## 📱 **Mobile App Changes Required**

### **1. Add Channel Selector in Order Creation**

```dart
// When creating POS order, select channel
DropdownButton<SalesChannel>(
  value: selectedChannel,
  hint: Text('Select Sales Channel'),
  items: channels.map((channel) {
    return DropdownMenuItem(
      value: channel,
      child: Row(
        children: [
          Icon(_getChannelIcon(channel.type)),
          SizedBox(width: 8),
          Text(channel.name),
        ],
      ),
    );
  }).toList(),
  onChanged: (channel) {
    setState(() {
      selectedChannel = channel;
    });
  },
)
```

### **2. Real-Time Inventory Updates**

```dart
// In ChatRealtimeProvider, add inventory event handler
void _handleInventoryUpdate(InventoryUpdateEvent event) {
  // Update product list
  final productIndex = state.products.indexWhere((p) => p.id == event.productId);
  if (productIndex != -1) {
    final updatedProducts = List<ProductModel>.from(state.products);
    updatedProducts[productIndex] = updatedProducts[productIndex].copyWith(
      stockQuantity: event.newQuantity,
    );
    
    state = state.copyWith(products: updatedProducts);
    
    // Show notification if low stock
    if (event.newQuantity <= event.threshold) {
      _showLowStockNotification(event.productName, event.newQuantity);
    }
  }
}
```

### **3. Multi-Channel Dashboard Widget**

```dart
class MultiChannelSalesCard extends StatelessWidget {
  final List<ChannelStats> channels;
  
  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(
        children: [
          Text('Sales by Channel', style: Theme.of(context).textTheme.headline6),
          SizedBox(height: 16),
          ...channels.map((channel) => ListTile(
            leading: Icon(_getChannelIcon(channel.type)),
            title: Text(channel.name),
            subtitle: Text('${channel.ordersToday} orders today'),
            trailing: Text('\$${channel.revenueToday.toStringAsFixed(2)}'),
          )),
        ],
      ),
    );
  }
}
```

---

## 🧪 **Testing Scenarios**

### **Test 1: Concurrent Sales (Race Condition)**
```
Setup:
- Product A: Stock = 1
- Two devices ready

Test:
1. Device 1 (POS): Create order with Product A × 1
2. Device 2 (Web): Create order with Product A × 1 (simultaneously)

Expected Result:
- One order succeeds ✅
- One order fails with "Insufficient stock" ✅
- Final stock: 0 ✅
- No negative stock ✅
```

### **Test 2: Multi-Channel Stock Sync**
```
Setup:
- Product B: Stock = 10
- Three channels active: POS, Facebook, Website

Test:
1. Sell 3 units via POS
2. Sell 4 units via Facebook
3. Sell 2 units via Website

Expected Result:
- All three channels see updated stock: 1 ✅
- Inventory transactions recorded: 3 entries ✅
- WebSocket events sent: 3 events ✅
- All devices show stock = 1 ✅
```

### **Test 3: Low Stock Alert**
```
Setup:
- Product C: Stock = 12, Threshold = 10

Test:
1. Sell 3 units via POS

Expected Result:
- Stock: 9 ✅
- Low stock alert sent via WebSocket ✅
- Mobile app shows warning ✅
- Dashboard shows in "Low Stock" list ✅
```

### **Test 4: Order Rollback on Failure**
```
Setup:
- Product D: Stock = 5
- Payment gateway fails

Test:
1. Create order with Product D × 2
2. Payment fails during processing

Expected Result:
- Order creation fails ✅
- Stock remains 5 (not deducted) ✅
- No inventory transaction created ✅
- Database transaction rolled back ✅
```

---

## 🚀 **Implementation Roadmap**

### **Phase 1: Database & Core Logic (Week 1)**
- [ ] Create `sales_channels` table
- [ ] Create `inventory_transactions` table
- [ ] Update `products` table (low stock fields)
- [ ] Update `orders` table (channel tracking)
- [ ] Create views (v_sales_by_channel, v_inventory_status, etc.)
- [ ] Migrate existing data
- [ ] Add database constraints and indexes

### **Phase 2: API Endpoints (Week 2)**
- [ ] Sales channels CRUD endpoints
- [ ] Enhanced inventory endpoints
- [ ] Multi-channel order creation
- [ ] Inventory adjustment endpoint
- [ ] Analytics endpoints
- [ ] Add row-level locking to order creation

### **Phase 3: Real-Time Sync (Week 3)**
- [ ] New WebSocket events (inventory_updated, low_stock_alert)
- [ ] Broadcast logic for multi-channel updates
- [ ] Test concurrent order handling
- [ ] Performance testing

### **Phase 4: Mobile App Updates (Week 4)**
- [ ] Channel selector UI
- [ ] Real-time inventory updates
- [ ] Low stock notifications
- [ ] Multi-channel dashboard
- [ ] Offline handling

### **Phase 5: Testing & Optimization (Week 5)**
- [ ] Load testing (concurrent orders)
- [ ] Race condition testing
- [ ] WebSocket stress testing
- [ ] End-to-end testing
- [ ] Bug fixes and optimization

---

## ⚠️ **Common Pitfalls to Avoid**

### **❌ DON'T: Update stock without transactions**
```go
// BAD: No audit trail
db.Model(&product).Update("stock_quantity", newQuantity)
```

### **✅ DO: Always create transaction record**
```go
// GOOD: Full audit trail
tx := db.Begin()
tx.Create(&inventoryTransaction)
tx.Model(&product).Update("stock_quantity", newQuantity)
tx.Commit()
```

---

### **❌ DON'T: Check stock without locking**
```go
// BAD: Race condition possible
db.Where("id = ?", productID).First(&product)
if product.Stock >= quantity {
    // Another request could sell in between!
    db.Model(&product).Update("stock_quantity", product.Stock - quantity)
}
```

### **✅ DO: Use row-level locking**
```go
// GOOD: Atomic operation
tx.Clauses(clause.Locking{Strength: "UPDATE"}).
    Where("id = ?", productID).
    First(&product)
```

---

### **❌ DON'T: Forget to broadcast WebSocket events**
```go
// BAD: Other devices won't know about stock change
createOrder(...)
// End of function
```

### **✅ DO: Broadcast after commit**
```go
// GOOD: Real-time sync across all devices
tx.Commit()
wsHub.BroadcastToBrand(brandID, InventoryUpdateEvent{...})
```

---

## 🎯 **Success Metrics**

### **Technical Metrics:**
- ✅ Zero negative stock incidents
- ✅ < 100ms inventory update latency
- ✅ 100% order-inventory transaction linkage
- ✅ < 1% failed order rate due to stock issues

### **Business Metrics:**
- ✅ Merchants can track sales across all channels
- ✅ Real-time stock visibility prevents overselling
- ✅ Inventory reports show channel performance
- ✅ Reduced manual inventory reconciliation time

---

## 📚 **Additional Resources**

### **For Backend Team:**
- Row-level locking: https://www.postgresql.org/docs/current/explicit-locking.html
- ACID transactions: https://en.wikipedia.org/wiki/ACID
- Optimistic vs Pessimistic locking: https://stackoverflow.com/questions/129329/optimistic-vs-pessimistic-locking

### **For Frontend Team:**
- Real-time inventory UI patterns
- Offline order queueing (when network is down)
- Optimistic UI updates

---

## ✅ **Summary**

### **Can your architecture handle multi-channel sales?**
**YES! ✅**

### **Is brand-based better than branch-based?**
**YES! ✅** For your use case (small-medium merchants)

### **What's the core concept?**
**Single Inventory → Multiple Channels → Real-time Sync**

### **What's the hardest part?**
**Concurrency control** (multiple channels selling simultaneously)
- Solution: Row-level locking + transactions ✅

### **What's the key to success?**
1. **Atomic operations** (inventory + transaction in single DB transaction)
2. **Real-time sync** (WebSocket events to all devices)
3. **Audit trail** (every stock change logged)
4. **Race condition handling** (row-level locking)

---

**This architecture will support your "Super App" vision and scale to 10,000+ merchants! 🚀**

---

**Questions for Backend Team?**
- Slack: #backend-team
- Document issues: File a ticket
- Implementation questions: Tag @backend-lead

**Document Version: 1.0**
**Last Updated: December 16, 2025**
**Status: ✅ Ready for Implementation**
