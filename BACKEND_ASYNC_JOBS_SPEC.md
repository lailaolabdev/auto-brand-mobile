# 🔧 Backend Specification: Async Content Plan Generation

**Version:** 1.0  
**Priority:** HIGH 🔴  
**Estimated Time:** 2-3 days  
**Status:** Ready for Implementation

---

## 📋 **Table of Contents**

1. [Problem Overview](#problem-overview)
2. [Solution Architecture](#solution-architecture)
3. [API Changes Required](#api-changes-required)
4. [Database Schema Changes](#database-schema-changes)
5. [Background Job Implementation](#background-job-implementation)
6. [Status Management](#status-management)
7. [Error Handling](#error-handling)
8. [Implementation Steps](#implementation-steps)
9. [Testing Checklist](#testing-checklist)
10. [Migration Plan](#migration-plan)

---

## 🎯 **Problem Overview**

### **Current Issue:**
```
POST /brands/:id/content-plan
├─ Frontend sends request
├─ Backend generates 7-180 posts (takes 30-180 seconds)
├─ Frontend times out after 30 seconds ❌
└─ User sees error even if generation succeeds
```

### **Impact:**
- ❌ Frontend timeout errors (>30 seconds)
- ❌ Poor user experience (no progress feedback)
- ❌ Can't generate large plans (90+ posts)
- ❌ Users retry, creating duplicates

### **Goal:**
```
POST /brands/:id/content-plan (instant response)
├─ Returns job_id immediately (<1 second)
├─ Background worker generates posts
├─ Frontend polls for status
└─ User sees real-time progress ✅
```

---

## 🏗️ **Solution Architecture**

### **High-Level Flow:**

```
┌─────────────┐         ┌─────────────┐         ┌─────────────┐
│   Frontend  │         │   Backend   │         │ Background  │
│             │         │     API     │         │   Worker    │
└─────────────┘         └─────────────┘         └─────────────┘
       │                       │                       │
       │ 1. POST /content-plan │                       │
       │──────────────────────>│                       │
       │                       │                       │
       │   2. Create job       │                       │
       │   Status: "queued"    │                       │
       │<──────────────────────│                       │
       │   job_id: "uuid"      │                       │
       │   (<1 second)         │                       │
       │                       │                       │
       │                       │ 3. Queue job          │
       │                       │──────────────────────>│
       │                       │                       │
       │                       │                  4. Process job
       │                       │                  Generate posts
       │                       │                  Update status
       │                       │                       │
       │ 5. GET /content-plan/:id (poll every 2s)     │
       │──────────────────────>│                       │
       │                       │ 6. Check status       │
       │   Status: "generating"│                       │
       │   Progress: 45%       │                       │
       │<──────────────────────│                       │
       │                       │                       │
       │ 7. Poll again...      │                       │
       │──────────────────────>│                       │
       │   Status: "completed" │                       │
       │   posts_count: 30     │                       │
       │<──────────────────────│                       │
       │                       │                       │
```

---

## 🔌 **API Changes Required**

### **1. Modified: Create Content Plan (Instant Response)**

**Before (Synchronous - BAD ❌):**
```go
POST /brands/:id/content-plan
// Waits 30-180 seconds generating posts
Response 201: {
  "id": "plan-uuid",
  "posts_count": 30,
  "start_date": "...",
  "end_date": "...",
  "status": "completed", // Already done
  ...all plan data
}
```

**After (Asynchronous - GOOD ✅):**
```go
POST /brands/:id/content-plan
// Returns immediately (<1 second)
Response 202 Accepted: {
  "id": "plan-uuid",
  "brand_id": "brand-uuid",
  "status": "queued", // or "generating" if started immediately
  "posts_count": 30,
  "estimated_duration_seconds": 120,
  "start_date": "2025-11-28T00:00:00Z",
  "end_date": "2025-12-27T23:59:59Z",
  "created_at": "2025-11-27T15:00:00Z",
  "message": "Content plan queued for generation. Poll status endpoint for updates."
}
```

**Status Code Change:**
- ❌ Old: `201 Created` (implies complete)
- ✅ New: `202 Accepted` (implies processing)

**Request Body (Unchanged):**
```json
{
  "goals": ["increase_awareness", "drive_sales"],
  "content_themes": ["product_highlights", "brand_story"],
  "target_audience": "Young professionals, 25-35",
  "posting_times": ["09:00", "15:00", "21:00"],
  "duration": "1_month",
  "posts_count": 30
}
```

---

### **2. NEW: Get Content Plan Status**

**Purpose:** Frontend polls this to check generation progress

**Endpoint:** `GET /brands/:id/content-plan/:plan_id`

**Response (Queued):**
```json
{
  "id": "plan-uuid",
  "brand_id": "brand-uuid",
  "status": "queued",
  "posts_count": 30,
  "posts_generated": 0,
  "progress_percentage": 0,
  "estimated_seconds_remaining": 120,
  "created_at": "2025-11-27T15:00:00Z",
  "updated_at": "2025-11-27T15:00:00Z",
  "message": "Your plan is queued for generation"
}
```

**Response (Generating):**
```json
{
  "id": "plan-uuid",
  "brand_id": "brand-uuid",
  "status": "generating",
  "posts_count": 30,
  "posts_generated": 13,
  "progress_percentage": 43,
  "current_theme": "product_highlights",
  "estimated_seconds_remaining": 68,
  "created_at": "2025-11-27T15:00:00Z",
  "updated_at": "2025-11-27T15:01:35Z",
  "started_at": "2025-11-27T15:00:05Z",
  "message": "Generating post 13 of 30..."
}
```

**Response (Completed):**
```json
{
  "id": "plan-uuid",
  "brand_id": "brand-uuid",
  "user_id": "user-uuid",
  "status": "completed",
  "posts_count": 30,
  "posts_generated": 30,
  "progress_percentage": 100,
  "duration": "1_month",
  "start_date": "2025-11-28T00:00:00Z",
  "end_date": "2025-12-27T23:59:59Z",
  "goals": ["increase_awareness", "drive_sales"],
  "content_themes": ["product_highlights", "brand_story"],
  "target_audience": "Young professionals, 25-35",
  "posting_times": ["09:00", "15:00", "21:00"],
  "content_mix": {
    "product_highlights": 15,
    "brand_story": 10,
    "customer_stories": 5
  },
  "created_at": "2025-11-27T15:00:00Z",
  "updated_at": "2025-11-27T15:02:45Z",
  "started_at": "2025-11-27T15:00:05Z",
  "completed_at": "2025-11-27T15:02:45Z",
  "generation_duration_seconds": 160,
  "message": "Content plan completed successfully"
}
```

**Response (Failed):**
```json
{
  "id": "plan-uuid",
  "brand_id": "brand-uuid",
  "status": "failed",
  "posts_count": 30,
  "posts_generated": 8,
  "progress_percentage": 27,
  "error_message": "AI service unavailable after 3 retries",
  "error_code": "AI_SERVICE_ERROR",
  "created_at": "2025-11-27T15:00:00Z",
  "updated_at": "2025-11-27T15:01:30Z",
  "started_at": "2025-11-27T15:00:05Z",
  "failed_at": "2025-11-27T15:01:30Z",
  "message": "Content generation failed. Please try again."
}
```

**Status Codes:**
- `200 OK` - Plan found, status returned
- `404 Not Found` - Plan doesn't exist
- `401 Unauthorized` - Invalid token
- `403 Forbidden` - Plan belongs to different user

---

### **3. NEW (Optional): Cancel Content Plan Generation**

**Endpoint:** `DELETE /brands/:id/content-plan/:plan_id`

**Purpose:** Allow user to cancel in-progress generation

**Behavior:**
- If status is "queued" or "generating" → Cancel job
- If status is "completed" → Delete plan and all posts
- Update job status to "cancelled"

**Response:** `204 No Content`

**Use Case:**
- User accidentally started wrong configuration
- User wants to change settings
- User made mistake

---

### **4. NEW: List Content Plans for Brand**

**Endpoint:** `GET /brands/:id/content-plans`

**Purpose:** Get all plans for a brand (for Plans Dashboard)

**Query Parameters:**
- `status` (optional) - Filter by: "queued", "generating", "completed", "failed", "cancelled"
- `limit` (optional) - Default 50
- `offset` (optional) - For pagination

**Response:**
```json
{
  "data": [
    {
      "id": "plan-uuid-1",
      "brand_id": "brand-uuid",
      "status": "completed",
      "posts_count": 30,
      "start_date": "2025-11-01T00:00:00Z",
      "end_date": "2025-11-30T23:59:59Z",
      "created_at": "2025-10-28T10:00:00Z",
      "completed_at": "2025-10-28T10:03:00Z"
    },
    {
      "id": "plan-uuid-2",
      "brand_id": "brand-uuid",
      "status": "generating",
      "posts_count": 90,
      "posts_generated": 45,
      "progress_percentage": 50,
      "start_date": "2025-12-01T00:00:00Z",
      "end_date": "2026-02-28T23:59:59Z",
      "created_at": "2025-11-27T15:00:00Z",
      "started_at": "2025-11-27T15:00:05Z"
    }
  ],
  "count": 2,
  "total": 5
}
```

---

## 🗄️ **Database Schema Changes**

### **1. Add New Fields to `content_plans` Table**

```sql
ALTER TABLE content_plans ADD COLUMN IF NOT EXISTS status VARCHAR(20) DEFAULT 'queued';
ALTER TABLE content_plans ADD COLUMN IF NOT EXISTS posts_generated INTEGER DEFAULT 0;
ALTER TABLE content_plans ADD COLUMN IF NOT EXISTS progress_percentage INTEGER DEFAULT 0;
ALTER TABLE content_plans ADD COLUMN IF NOT EXISTS current_theme VARCHAR(100);
ALTER TABLE content_plans ADD COLUMN IF NOT EXISTS estimated_seconds_remaining INTEGER;
ALTER TABLE content_plans ADD COLUMN IF NOT EXISTS started_at TIMESTAMP;
ALTER TABLE content_plans ADD COLUMN IF NOT EXISTS completed_at TIMESTAMP;
ALTER TABLE content_plans ADD COLUMN IF NOT EXISTS failed_at TIMESTAMP;
ALTER TABLE content_plans ADD COLUMN IF NOT EXISTS generation_duration_seconds INTEGER;
ALTER TABLE content_plans ADD COLUMN IF NOT EXISTS error_message TEXT;
ALTER TABLE content_plans ADD COLUMN IF NOT EXISTS error_code VARCHAR(50);
ALTER TABLE content_plans ADD COLUMN IF NOT EXISTS retry_count INTEGER DEFAULT 0;
ALTER TABLE content_plans ADD COLUMN IF NOT EXISTS max_retries INTEGER DEFAULT 3;
```

**Field Descriptions:**

| Field | Type | Purpose | Values |
|-------|------|---------|--------|
| `status` | VARCHAR(20) | Current job status | queued, generating, completed, failed, cancelled |
| `posts_generated` | INTEGER | How many posts created so far | 0 to posts_count |
| `progress_percentage` | INTEGER | Progress 0-100% | Calculated: (posts_generated / posts_count) * 100 |
| `current_theme` | VARCHAR(100) | Which theme currently generating | product_highlights, brand_story, etc. |
| `estimated_seconds_remaining` | INTEGER | ETA for completion | Based on avg time per post |
| `started_at` | TIMESTAMP | When job started processing | NULL until worker picks it up |
| `completed_at` | TIMESTAMP | When job finished successfully | NULL unless status=completed |
| `failed_at` | TIMESTAMP | When job failed | NULL unless status=failed |
| `generation_duration_seconds` | INTEGER | Total time taken | completed_at - started_at |
| `error_message` | TEXT | Error details if failed | For debugging |
| `error_code` | VARCHAR(50) | Error category | AI_SERVICE_ERROR, TIMEOUT, etc. |
| `retry_count` | INTEGER | How many times retried | Increment on failure |
| `max_retries` | INTEGER | Maximum retry attempts | Default 3 |

**Indexes (For Performance):**
```sql
CREATE INDEX idx_content_plans_status ON content_plans(status);
CREATE INDEX idx_content_plans_brand_status ON content_plans(brand_id, status);
CREATE INDEX idx_content_plans_created ON content_plans(created_at DESC);
```

---

### **2. Create Job Queue Table (If Using Database Queue)**

**Option A: Use existing table with status field** (Recommended for simplicity)
- Just use the `content_plans` table with status field
- Worker queries: `SELECT * FROM content_plans WHERE status = 'queued' ORDER BY created_at ASC LIMIT 1`

**Option B: Separate job queue table** (Recommended for scale)
```sql
CREATE TABLE content_plan_jobs (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  content_plan_id UUID NOT NULL REFERENCES content_plans(id) ON DELETE CASCADE,
  status VARCHAR(20) DEFAULT 'queued',
  priority INTEGER DEFAULT 0,
  scheduled_at TIMESTAMP DEFAULT NOW(),
  started_at TIMESTAMP,
  completed_at TIMESTAMP,
  worker_id VARCHAR(100),
  retry_count INTEGER DEFAULT 0,
  error_message TEXT,
  created_at TIMESTAMP DEFAULT NOW(),
  updated_at TIMESTAMP DEFAULT NOW()
);

CREATE INDEX idx_jobs_status_priority ON content_plan_jobs(status, priority DESC, created_at ASC);
CREATE INDEX idx_jobs_plan ON content_plan_jobs(content_plan_id);
```

**Use Case:**
- Allows job prioritization
- Easier to implement job queue logic
- Can have multiple workers
- Better for future scalability

**My Recommendation:** Start with **Option A** (simpler), migrate to **Option B** if you need scale.

---

## ⚙️ **Background Job Implementation**

### **Architecture Options**

#### **Option 1: Simple Goroutine Worker (Recommended for Start)**

```go
// Start worker when server starts
func main() {
    // ... server setup ...
    
    // Start background worker
    go StartContentPlanWorker()
    
    // ... start server ...
}

func StartContentPlanWorker() {
    ticker := time.NewTicker(5 * time.Second) // Check every 5 seconds
    defer ticker.Stop()
    
    for range ticker.C {
        ProcessNextQueuedPlan()
    }
}

func ProcessNextQueuedPlan() {
    // 1. Find next queued plan
    plan := FindNextQueuedPlan()
    if plan == nil {
        return // Nothing to process
    }
    
    // 2. Mark as generating
    UpdatePlanStatus(plan.ID, "generating")
    
    // 3. Generate posts
    err := GeneratePostsForPlan(plan)
    
    // 4. Update status
    if err != nil {
        UpdatePlanStatus(plan.ID, "failed")
        LogError(plan.ID, err)
    } else {
        UpdatePlanStatus(plan.ID, "completed")
    }
}
```

**Pros:**
- ✅ Simple to implement
- ✅ No external dependencies
- ✅ Works for single-server setup

**Cons:**
- ❌ Only one worker
- ❌ Not scalable to multiple servers
- ❌ Jobs lost if server restarts

---

#### **Option 2: Message Queue (Recommended for Production)**

**Using Redis + Bull/Asynq:**

```go
import "github.com/hibiken/asynq"

// Create task
func EnqueueContentPlanGeneration(planID string) error {
    task := asynq.NewTask("content-plan:generate", []byte(planID))
    _, err := client.Enqueue(task, asynq.MaxRetry(3))
    return err
}

// Worker processes tasks
func HandleContentPlanGeneration(ctx context.Context, task *asynq.Task) error {
    planID := string(task.Payload())
    return GeneratePostsForPlan(planID)
}
```

**Pros:**
- ✅ Persistent queue (survives restarts)
- ✅ Multiple workers
- ✅ Automatic retries
- ✅ Production-ready

**Cons:**
- ❌ Requires Redis
- ❌ More complex setup

**Recommendation:** Start with **Option 1**, migrate to **Option 2** when you have multiple servers.

---

### **Post Generation Logic (With Progress Updates)**

```go
func GeneratePostsForPlan(plan *ContentPlan) error {
    startTime := time.Now()
    
    // Update: Started
    UpdatePlanFields(plan.ID, map[string]interface{}{
        "status": "generating",
        "started_at": startTime,
    })
    
    // Calculate posts per theme
    postsPerTheme := DistributePostsAcrossThemes(plan)
    
    totalPosts := plan.PostsCount
    generatedCount := 0
    
    // Generate posts for each theme
    for theme, count := range postsPerTheme {
        // Update current theme
        UpdatePlanField(plan.ID, "current_theme", theme)
        
        // Generate posts for this theme
        posts := []Post{}
        for i := 0; i < count; i++ {
            // Generate single post (with AI)
            post, err := GenerateSinglePost(plan, theme, i)
            if err != nil {
                return HandleGenerationError(plan.ID, err, generatedCount)
            }
            posts = append(posts, post)
            
            // Update progress
            generatedCount++
            progressPct := (generatedCount * 100) / totalPosts
            estimatedRemaining := EstimateTimeRemaining(startTime, generatedCount, totalPosts)
            
            UpdatePlanFields(plan.ID, map[string]interface{}{
                "posts_generated": generatedCount,
                "progress_percentage": progressPct,
                "estimated_seconds_remaining": estimatedRemaining,
                "updated_at": time.Now(),
            })
            
            // Small delay to avoid rate limits (if applicable)
            time.Sleep(100 * time.Millisecond)
        }
        
        // Save all posts for this theme
        err := BatchInsertPosts(posts)
        if err != nil {
            return HandleGenerationError(plan.ID, err, generatedCount)
        }
    }
    
    // Mark as completed
    duration := time.Since(startTime).Seconds()
    UpdatePlanFields(plan.ID, map[string]interface{}{
        "status": "completed",
        "completed_at": time.Now(),
        "generation_duration_seconds": int(duration),
        "estimated_seconds_remaining": 0,
    })
    
    return nil
}

func EstimateTimeRemaining(startTime time.Time, completed, total int) int {
    if completed == 0 {
        return 0
    }
    elapsed := time.Since(startTime).Seconds()
    avgPerPost := elapsed / float64(completed)
    remaining := total - completed
    return int(avgPerPost * float64(remaining))
}
```

---

### **Optimization: Parallel Generation**

```go
func GeneratePostsForPlanParallel(plan *ContentPlan) error {
    // ... setup ...
    
    // Create worker pool
    const numWorkers = 5 // Generate 5 posts at once
    jobs := make(chan PostJob, plan.PostsCount)
    results := make(chan PostResult, plan.PostsCount)
    
    // Start workers
    for w := 0; w < numWorkers; w++ {
        go postGenerationWorker(jobs, results)
    }
    
    // Send jobs
    for i := 0; i < plan.PostsCount; i++ {
        jobs <- PostJob{
            PlanID: plan.ID,
            Index: i,
            Theme: SelectTheme(i, postsPerTheme),
        }
    }
    close(jobs)
    
    // Collect results and update progress
    for i := 0; i < plan.PostsCount; i++ {
        result := <-results
        if result.Error != nil {
            return HandleGenerationError(plan.ID, result.Error, i)
        }
        
        // Update progress
        progressPct := ((i + 1) * 100) / plan.PostsCount
        UpdatePlanFields(plan.ID, map[string]interface{}{
            "posts_generated": i + 1,
            "progress_percentage": progressPct,
        })
    }
    
    // ... mark completed ...
}
```

**Speed Improvement:**
- Sequential: 30 posts × 4 sec/post = 120 seconds
- Parallel (5 workers): 30 posts ÷ 5 × 4 sec = 24 seconds
- **5x faster!** 🚀

---

## 📊 **Status Management**

### **Status Transitions**

```
queued → generating → completed ✅
   ↓          ↓
   ↓      → failed ❌
   ↓
→ cancelled ⛔
```

**Valid Transitions:**
- `queued` → `generating` (worker starts)
- `queued` → `cancelled` (user cancels)
- `generating` → `completed` (success)
- `generating` → `failed` (error)
- `generating` → `cancelled` (user cancels mid-process)
- `failed` → `queued` (retry)

**Invalid Transitions:**
- `completed` → anything (final state)
- `cancelled` → anything (final state)

---

### **Status Query Examples**

```sql
-- Get all active jobs (for monitoring)
SELECT * FROM content_plans 
WHERE status IN ('queued', 'generating')
ORDER BY created_at ASC;

-- Get next job to process
SELECT * FROM content_plans 
WHERE status = 'queued'
ORDER BY created_at ASC
LIMIT 1
FOR UPDATE SKIP LOCKED; -- Prevents race conditions

-- Get failed jobs for retry
SELECT * FROM content_plans
WHERE status = 'failed'
  AND retry_count < max_retries
ORDER BY created_at ASC;

-- Get plans for dashboard
SELECT * FROM content_plans
WHERE brand_id = $1
  AND status IN ('completed', 'generating')
ORDER BY created_at DESC;
```

---

## ⚠️ **Error Handling**

### **Error Types & Handling**

| Error Type | Code | Action | User Message |
|------------|------|--------|--------------|
| AI Service Down | `AI_SERVICE_ERROR` | Retry 3 times | "AI service unavailable. Will retry automatically." |
| AI Rate Limited | `AI_RATE_LIMIT` | Retry with backoff | "Temporarily rate limited. Retrying..." |
| Invalid Parameters | `VALIDATION_ERROR` | Mark failed, don't retry | "Invalid plan configuration. Please try again." |
| Database Error | `DB_ERROR` | Retry 3 times | "Database error. Will retry automatically." |
| Timeout | `TIMEOUT_ERROR` | Retry once | "Generation timed out. Retrying..." |

### **Retry Logic**

```go
func HandleGenerationError(planID string, err error, postsGenerated int) error {
    plan := GetPlan(planID)
    
    errorCode := ClassifyError(err)
    shouldRetry := errorCode != "VALIDATION_ERROR" && plan.RetryCount < plan.MaxRetries
    
    if shouldRetry {
        // Increment retry count
        UpdatePlanFields(planID, map[string]interface{}{
            "retry_count": plan.RetryCount + 1,
            "status": "queued", // Re-queue
            "error_message": err.Error(),
            "error_code": errorCode,
        })
        
        // Log for monitoring
        log.Printf("Retrying plan %s (attempt %d/%d): %v", 
            planID, plan.RetryCount + 1, plan.MaxRetries, err)
        
        return nil
    } else {
        // Mark as failed
        UpdatePlanFields(planID, map[string]interface{}{
            "status": "failed",
            "failed_at": time.Now(),
            "posts_generated": postsGenerated,
            "error_message": err.Error(),
            "error_code": errorCode,
        })
        
        // Notify user (optional: send push notification)
        NotifyPlanFailed(planID)
        
        return err
    }
}
```

---

## 📝 **Implementation Steps**

### **Phase 1: Database & Models (Day 1)**

1. ✅ **Update database schema**
   - Add new fields to `content_plans` table
   - Create indexes
   - Test migrations

2. ✅ **Update models**
   - Add new fields to `ContentPlan` struct
   - Update JSON tags
   - Add validation

3. ✅ **Create helper functions**
   - `UpdatePlanStatus(planID, status)`
   - `UpdatePlanFields(planID, fields)`
   - `UpdatePlanProgress(planID, generated, percentage)`

---

### **Phase 2: API Changes (Day 1-2)**

4. ✅ **Modify POST /content-plan**
   - Create plan record with status="queued"
   - Return 202 Accepted (not 201 Created)
   - Don't wait for generation
   - Queue job immediately

5. ✅ **Create GET /content-plan/:id**
   - Return current status
   - Return progress info
   - Return error info if failed

6. ✅ **Create GET /content-plans**
   - List all plans for brand
   - Support filtering by status
   - Support pagination

7. ✅ **Create DELETE /content-plan/:id** (optional)
   - Cancel if queued/generating
   - Delete if completed

---

### **Phase 3: Background Worker (Day 2)**

8. ✅ **Implement simple worker**
   - Goroutine that checks every 5 seconds
   - Finds next queued plan
   - Processes it
   - Updates status

9. ✅ **Add progress updates**
   - Update `posts_generated` after each post
   - Calculate `progress_percentage`
   - Estimate `estimated_seconds_remaining`

10. ✅ **Optimize with parallelization**
    - Generate 5 posts at once
    - Reduces total time by 5x

---

### **Phase 4: Error Handling & Monitoring (Day 2-3)**

11. ✅ **Implement retry logic**
    - Retry failed jobs up to 3 times
    - Exponential backoff
    - Different handling per error type

12. ✅ **Add monitoring**
    - Log all job starts/completions
    - Track average generation time
    - Alert on high failure rate

13. ✅ **Add health check endpoint**
    - `GET /health/workers`
    - Show active jobs count
    - Show avg generation time

---

### **Phase 5: Testing (Day 3)**

14. ✅ **Test happy path**
    - Create plan → Status queued
    - Poll status → Shows progress
    - Plan completes → Status completed

15. ✅ **Test error scenarios**
    - AI service down → Retries work
    - Timeout → Retries work
    - Invalid config → Fails immediately

16. ✅ **Load testing**
    - Multiple plans at once
    - Large plans (180 posts)
    - Verify no race conditions

---

## ✅ **Testing Checklist**

### **Unit Tests**

- [ ] `CreateContentPlan` returns 202 with job_id
- [ ] `GetContentPlanStatus` returns correct status
- [ ] `UpdatePlanProgress` increments correctly
- [ ] `EstimateTimeRemaining` calculates accurately
- [ ] Retry logic works for transient errors
- [ ] No retry for validation errors

### **Integration Tests**

- [ ] Full flow: Create → Generate → Complete
- [ ] Multiple plans queued → Processed in order
- [ ] Plan fails → Retries automatically
- [ ] Plan cancelled → Stops processing
- [ ] Progress updates visible in real-time

### **Load Tests**

- [ ] 10 plans created simultaneously
- [ ] 180-post plan completes successfully
- [ ] Worker doesn't crash under load
- [ ] Database queries remain fast

### **Edge Cases**

- [ ] Server restarts mid-generation → Job resumes
- [ ] User cancels mid-generation → Stops cleanly
- [ ] Database connection lost → Retries work
- [ ] AI rate limit hit → Backoff works

---

## 🔄 **Migration Plan**

### **Backward Compatibility**

**Option 1: Support Both (Recommended)**
```go
// Check if client wants async (via header or query param)
if r.Header.Get("X-Async-Job") == "true" {
    // New behavior: Return 202 with job_id
    return AsyncCreatePlan(w, r)
} else {
    // Old behavior: Wait for completion
    return SyncCreatePlan(w, r)
}
```

**Option 2: Hard Cutover**
- Frontend updates first
- Backend deploys new version
- All clients use async immediately

**Recommendation:** Use **Option 1** for smooth transition.

---

### **Rollout Steps**

1. **Week 1: Backend Development**
   - Implement all changes
   - Test thoroughly
   - Deploy to staging

2. **Week 1: Frontend Updates**
   - Add polling logic
   - Add progress UI
   - Test with staging backend

3. **Week 2: Production Deployment**
   - Deploy backend (supports both sync/async)
   - Deploy frontend (uses async)
   - Monitor closely

4. **Week 3: Deprecation**
   - Remove sync support
   - Simplify code

---

## 📊 **Monitoring & Alerts**

### **Metrics to Track**

```go
// Prometheus metrics
var (
    jobsQueued = prometheus.NewGauge(...)
    jobsGenerating = prometheus.NewGauge(...)
    jobsCompleted = prometheus.NewCounter(...)
    jobsFailed = prometheus.NewCounter(...)
    avgGenerationTime = prometheus.NewHistogram(...)
    postsPerSecond = prometheus.NewGauge(...)
)
```

### **Alerts**

- 🚨 **High**: >5 failed jobs in 10 minutes
- ⚠️ **Medium**: Avg generation time >5 minutes
- ℹ️ **Low**: >10 jobs queued (might need more workers)

---

## 📚 **API Summary Table**

| Endpoint | Method | Status Code | Purpose |
|----------|--------|-------------|---------|
| `/brands/:id/content-plan` | POST | 202 Accepted | Queue new plan |
| `/brands/:id/content-plan/:plan_id` | GET | 200 OK | Check status |
| `/brands/:id/content-plans` | GET | 200 OK | List all plans |
| `/brands/:id/content-plan/:plan_id` | DELETE | 204 No Content | Cancel/delete |

---

## 🎯 **Success Criteria**

- ✅ POST /content-plan responds in <1 second
- ✅ Frontend can poll and see progress
- ✅ 30-post plan completes in <60 seconds
- ✅ 180-post plan completes successfully
- ✅ Failed jobs retry automatically
- ✅ No timeout errors in frontend
- ✅ User can create multiple plans simultaneously

---

## 📞 **Questions & Answers**

**Q: What if server restarts mid-generation?**  
**A:** Use database status. On startup, check for "generating" plans and re-queue them.

**Q: Can multiple servers run workers?**  
**A:** Yes! Use `FOR UPDATE SKIP LOCKED` in SQL or Redis queue for coordination.

**Q: How to handle AI rate limits?**  
**A:** Implement exponential backoff and retry logic. Reduce parallelization if needed.

**Q: Should we send notifications when complete?**  
**A:** Yes! Push notification or email when status changes to "completed" or "failed".

---

## ✅ **Ready to Implement!**

This specification is complete and ready to hand off to your backend AI coder. All endpoints, database changes, and logic are fully specified.

**Estimated Implementation Time:** 2-3 days  
**Priority:** HIGH 🔴  
**Dependencies:** None (all internal changes)

**Good luck with implementation!** 🚀

---

**Questions?** Feel free to ask for clarification on any section!

