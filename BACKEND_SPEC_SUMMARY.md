# 📋 Backend Changes Summary - For AI Coder

**Document:** `BACKEND_ASYNC_JOBS_SPEC.md`  
**Priority:** HIGH 🔴  
**Time Estimate:** 2-3 days  
**Difficulty:** Medium

---

## 🎯 **What Needs to Change**

The AI content generation is taking **30-180 seconds**, causing frontend timeouts. We need to make it **async** with **real-time progress updates**.

---

## 🔧 **Core Changes Required**

### **1. API Endpoint Changes**

#### **Modified: POST /brands/:id/content-plan**
**Before:**
```
POST → Wait 2 minutes → Return complete plan (201 Created)
```

**After:**
```
POST → Return immediately with job_id (202 Accepted)
```

**Response:**
```json
{
  "id": "plan-uuid",
  "status": "queued",
  "posts_count": 30,
  "estimated_duration_seconds": 120,
  "message": "Plan queued for generation"
}
```

#### **NEW: GET /brands/:id/content-plan/:plan_id**
Poll this for status updates.

**Responses:**
- **Queued:** `{ "status": "queued", "posts_generated": 0 }`
- **Generating:** `{ "status": "generating", "posts_generated": 13, "progress_percentage": 43 }`
- **Completed:** `{ "status": "completed", "posts_count": 30, ...full plan data }`
- **Failed:** `{ "status": "failed", "error_message": "..." }`

#### **NEW: GET /brands/:id/content-plans**
List all plans for brand (for Plans Dashboard).

**Response:**
```json
{
  "data": [
    { "id": "...", "status": "completed", "posts_count": 30 },
    { "id": "...", "status": "generating", "progress_percentage": 45 }
  ],
  "count": 2
}
```

---

### **2. Database Changes**

Add these fields to `content_plans` table:

```sql
ALTER TABLE content_plans ADD COLUMN status VARCHAR(20) DEFAULT 'queued';
ALTER TABLE content_plans ADD COLUMN posts_generated INTEGER DEFAULT 0;
ALTER TABLE content_plans ADD COLUMN progress_percentage INTEGER DEFAULT 0;
ALTER TABLE content_plans ADD COLUMN started_at TIMESTAMP;
ALTER TABLE content_plans ADD COLUMN completed_at TIMESTAMP;
ALTER TABLE content_plans ADD COLUMN failed_at TIMESTAMP;
ALTER TABLE content_plans ADD COLUMN error_message TEXT;
ALTER TABLE content_plans ADD COLUMN retry_count INTEGER DEFAULT 0;
```

**Status values:** `queued`, `generating`, `completed`, `failed`, `cancelled`

---

### **3. Background Worker**

Create a background worker that:
1. Checks for `status='queued'` plans every 5 seconds
2. Processes them one at a time (or 5 in parallel)
3. Updates progress after each post: `UPDATE content_plans SET posts_generated=X, progress_percentage=Y`
4. Marks as `completed` or `failed` when done

**Simple Implementation:**
```go
func StartWorker() {
    ticker := time.NewTicker(5 * time.Second)
    for range ticker.C {
        plan := FindNextQueuedPlan()
        if plan != nil {
            ProcessPlan(plan)
        }
    }
}

func ProcessPlan(plan *ContentPlan) {
    UpdateStatus(plan.ID, "generating")
    
    for i := 0; i < plan.PostsCount; i++ {
        GenerateSinglePost(plan)
        UpdateProgress(plan.ID, i+1)
    }
    
    UpdateStatus(plan.ID, "completed")
}
```

---

## 📊 **Status Flow**

```
queued → generating → completed ✅
   ↓          ↓
   ↓       failed ❌
```

---

## ⚡ **Optimization: Parallel Generation**

Instead of sequential (slow):
```
Post 1 → Post 2 → Post 3 → ... → Post 30 (120 seconds)
```

Do parallel (fast):
```
Post 1-5 (together)
Post 6-10 (together)
...
Post 26-30 (together)
(24 seconds total!)
```

Generate **5 posts at once** using goroutines/workers.

---

## 🔍 **Key Implementation Details**

### **Progress Calculation:**
```go
progressPct := (postsGenerated * 100) / totalPosts
estimatedRemaining := (elapsedTime / postsGenerated) * (totalPosts - postsGenerated)
```

### **Error Handling:**
- If AI fails → Retry up to 3 times
- Update `retry_count` field
- If max retries → Mark as `failed` with error message

### **Database Query (Find Next Job):**
```sql
SELECT * FROM content_plans 
WHERE status = 'queued'
ORDER BY created_at ASC
LIMIT 1
FOR UPDATE SKIP LOCKED; -- Prevents race conditions
```

---

## ✅ **Testing Checklist**

- [ ] POST /content-plan returns 202 immediately
- [ ] GET /content-plan/:id shows progress
- [ ] Worker processes queued plans
- [ ] Progress updates every few seconds
- [ ] Plan completes successfully
- [ ] Failed jobs retry automatically
- [ ] Multiple plans can be queued

---

## 📚 **Full Documentation**

See `BACKEND_ASYNC_JOBS_SPEC.md` for:
- Complete API specifications
- Detailed database schema
- Worker implementation code
- Error handling strategies
- Monitoring & alerts
- Testing guidelines
- Migration plan

---

## 🚀 **Implementation Order**

**Day 1:**
1. Update database (add new fields)
2. Modify POST endpoint (return 202 immediately)
3. Create GET status endpoint

**Day 2:**
4. Implement background worker
5. Add progress updates
6. Add error handling & retries

**Day 3:**
7. Add parallelization (5 posts at once)
8. Test thoroughly
9. Deploy

---

## 💬 **Questions to Ask AI Coder**

1. "Can you implement the async job pattern described in BACKEND_ASYNC_JOBS_SPEC.md?"
2. "Focus on Phase 1-3 first (database, API, worker)"
3. "Use the simple goroutine worker approach (Option 1) for now"
4. "Make sure to update progress after each post generation"
5. "Test with both small (7 posts) and large (90 posts) plans"

---

## 🎯 **Success Criteria**

After implementation:
- ✅ POST /content-plan responds in <1 second
- ✅ Frontend can poll and see "Generating 13/30 posts..."
- ✅ No timeout errors
- ✅ 30-post plan completes in <60 seconds
- ✅ 180-post plan completes successfully
- ✅ Failed jobs retry automatically

---

**Hand this summary + the full spec to your backend AI coder!** 🚀

