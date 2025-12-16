-- ============================================================================
-- Database Migration: Page-Brand Many-to-Many Relationship
-- Version: 2.0.0
-- Date: December 15, 2025
-- Estimated Time: 5-10 minutes
-- Rollback: Available (see end of file)
-- ============================================================================

-- Start transaction for safety
BEGIN;

-- ============================================================================
-- STEP 1: Create Junction Table
-- ============================================================================

CREATE TABLE IF NOT EXISTS page_brands (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  page_id UUID NOT NULL,
  brand_id UUID NOT NULL,
  is_primary BOOLEAN DEFAULT false,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  
  -- Constraints
  CONSTRAINT fk_page_brands_page 
    FOREIGN KEY (page_id) REFERENCES pages(id) ON DELETE CASCADE,
  CONSTRAINT fk_page_brands_brand 
    FOREIGN KEY (brand_id) REFERENCES brands(id) ON DELETE CASCADE,
  CONSTRAINT unique_page_brand 
    UNIQUE(page_id, brand_id)
);

-- Ensure only one primary brand per page
CREATE UNIQUE INDEX idx_page_brands_single_primary 
  ON page_brands(page_id, is_primary) 
  WHERE is_primary = true;

-- Performance indexes
CREATE INDEX idx_page_brands_page_id ON page_brands(page_id);
CREATE INDEX idx_page_brands_brand_id ON page_brands(brand_id);
CREATE INDEX idx_page_brands_created ON page_brands(created_at DESC);

-- ============================================================================
-- STEP 2: Migrate Existing Data
-- ============================================================================

-- Migrate existing page-brand relationships from pages table
INSERT INTO page_brands (page_id, brand_id, is_primary, created_at, updated_at)
SELECT 
  id AS page_id,
  brand_id,
  true AS is_primary,  -- All existing relationships become primary
  created_at,
  updated_at
FROM pages
WHERE brand_id IS NOT NULL
ON CONFLICT (page_id, brand_id) DO NOTHING;

-- Verify migration count
DO $$
DECLARE
  pages_count INT;
  page_brands_count INT;
BEGIN
  SELECT COUNT(*) INTO pages_count FROM pages WHERE brand_id IS NOT NULL;
  SELECT COUNT(*) INTO page_brands_count FROM page_brands;
  
  RAISE NOTICE 'Migration: % pages with brand_id → % page_brands records', 
    pages_count, page_brands_count;
  
  IF page_brands_count < pages_count THEN
    RAISE EXCEPTION 'Migration incomplete! Expected at least % records, got %', 
      pages_count, page_brands_count;
  END IF;
END $$;

-- ============================================================================
-- STEP 3: Update Conversations Table
-- ============================================================================

-- Add page_id to conversations for filtering
ALTER TABLE conversations 
ADD COLUMN IF NOT EXISTS page_id UUID;

-- Update existing conversations with page_id from pages table
-- This assumes conversations have a relationship to pages through another field
-- Adjust the logic based on your actual schema
UPDATE conversations c
SET page_id = p.id
FROM pages p
WHERE c.page_id IS NULL
  AND p.brand_id = c.brand_id
  AND p.is_primary = true;  -- Use primary page for brand

-- Add foreign key constraint (non-blocking)
ALTER TABLE conversations 
ADD CONSTRAINT fk_conversations_page 
  FOREIGN KEY (page_id) REFERENCES pages(id) ON DELETE SET NULL;

-- Add indexes for performance
CREATE INDEX IF NOT EXISTS idx_conversations_page_id 
  ON conversations(page_id);

CREATE INDEX IF NOT EXISTS idx_conversations_brand_page 
  ON conversations(brand_id, page_id);

CREATE INDEX IF NOT EXISTS idx_conversations_updated 
  ON conversations(updated_at DESC);

-- ============================================================================
-- STEP 4: Update Messages Table (if needed)
-- ============================================================================

-- Add page_id to messages for direct filtering (optional optimization)
ALTER TABLE messages 
ADD COLUMN IF NOT EXISTS page_id UUID;

-- Populate from conversations
UPDATE messages m
SET page_id = c.page_id
FROM conversations c
WHERE m.conversation_id = c.id
  AND m.page_id IS NULL;

-- Add index
CREATE INDEX IF NOT EXISTS idx_messages_page_id 
  ON messages(page_id) WHERE page_id IS NOT NULL;

-- ============================================================================
-- STEP 5: Clean Up Old Schema (CAREFUL!)
-- ============================================================================

-- DO NOT drop brand_id yet! Keep for rollback safety
-- Uncomment only after verification in production

-- ALTER TABLE pages DROP COLUMN IF EXISTS brand_id;

-- Instead, just mark it as deprecated
COMMENT ON COLUMN pages.brand_id IS 'DEPRECATED: Use page_brands table instead. Will be removed in v3.0.0';

-- ============================================================================
-- STEP 6: Add Useful Views
-- ============================================================================

-- View: Pages with all their brands
CREATE OR REPLACE VIEW v_pages_with_brands AS
SELECT 
  p.id AS page_id,
  p.page_id AS facebook_page_id,
  p.name AS page_name,
  p.access_token,
  p.created_at AS page_created_at,
  p.updated_at AS page_updated_at,
  json_agg(
    json_build_object(
      'id', b.id,
      'name', b.name,
      'is_primary', pb.is_primary,
      'created_at', pb.created_at
    ) ORDER BY pb.is_primary DESC, b.name
  ) AS brands
FROM pages p
LEFT JOIN page_brands pb ON p.id = pb.page_id
LEFT JOIN brands b ON pb.brand_id = b.id
GROUP BY p.id, p.page_id, p.name, p.access_token, p.created_at, p.updated_at;

-- View: Brands with all their pages
CREATE OR REPLACE VIEW v_brands_with_pages AS
SELECT 
  b.id AS brand_id,
  b.name AS brand_name,
  b.created_at AS brand_created_at,
  json_agg(
    json_build_object(
      'id', p.id,
      'name', p.name,
      'facebook_page_id', p.page_id,
      'is_primary', pb.is_primary,
      'created_at', pb.created_at
    ) ORDER BY pb.is_primary DESC, p.name
  ) AS pages
FROM brands b
LEFT JOIN page_brands pb ON b.id = pb.brand_id
LEFT JOIN pages p ON pb.page_id = p.id
GROUP BY b.id, b.name, b.created_at;

-- View: Conversation with page and brand info
CREATE OR REPLACE VIEW v_conversations_enriched AS
SELECT 
  c.*,
  p.name AS page_name,
  p.page_id AS facebook_page_id,
  b.name AS brand_name,
  pb.is_primary AS is_primary_brand
FROM conversations c
LEFT JOIN pages p ON c.page_id = p.id
LEFT JOIN brands b ON c.brand_id = b.id
LEFT JOIN page_brands pb ON p.id = pb.page_id AND b.id = pb.brand_id;

-- ============================================================================
-- STEP 7: Add Trigger for updated_at
-- ============================================================================

CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_page_brands_updated_at
BEFORE UPDATE ON page_brands
FOR EACH ROW
EXECUTE FUNCTION update_updated_at_column();

-- ============================================================================
-- STEP 8: Add Data Validation Constraints
-- ============================================================================

-- Ensure is_primary is never NULL
ALTER TABLE page_brands 
ALTER COLUMN is_primary SET NOT NULL;

-- Add check constraint for valid relationships
ALTER TABLE page_brands
ADD CONSTRAINT check_valid_page_brand
CHECK (page_id IS NOT NULL AND brand_id IS NOT NULL);

-- ============================================================================
-- VERIFICATION QUERIES
-- ============================================================================

-- Check migration results
DO $$
DECLARE
  total_pages INT;
  total_brands INT;
  total_page_brands INT;
  orphaned_conversations INT;
BEGIN
  SELECT COUNT(*) INTO total_pages FROM pages;
  SELECT COUNT(*) INTO total_brands FROM brands;
  SELECT COUNT(*) INTO total_page_brands FROM page_brands;
  SELECT COUNT(*) INTO orphaned_conversations 
    FROM conversations WHERE page_id IS NULL;
  
  RAISE NOTICE '=== Migration Statistics ===';
  RAISE NOTICE 'Total Pages: %', total_pages;
  RAISE NOTICE 'Total Brands: %', total_brands;
  RAISE NOTICE 'Total Page-Brand Relationships: %', total_page_brands;
  RAISE NOTICE 'Orphaned Conversations (no page_id): %', orphaned_conversations;
  
  IF orphaned_conversations > 0 THEN
    RAISE WARNING 'Found % conversations without page_id! Manual review needed.', 
      orphaned_conversations;
  END IF;
END $$;

-- ============================================================================
-- COMMIT TRANSACTION
-- ============================================================================

-- Review the changes above before committing!
-- COMMIT;

-- For now, keep it as a transaction to review
ROLLBACK;  -- Comment this out when ready to commit

-- ============================================================================
-- ROLLBACK SCRIPT (USE ONLY IF MIGRATION FAILS)
-- ============================================================================

/*
BEGIN;

-- Drop views
DROP VIEW IF EXISTS v_conversations_enriched;
DROP VIEW IF EXISTS v_brands_with_pages;
DROP VIEW IF EXISTS v_pages_with_brands;

-- Drop trigger
DROP TRIGGER IF EXISTS trigger_page_brands_updated_at ON page_brands;
DROP FUNCTION IF EXISTS update_updated_at_column();

-- Drop indexes
DROP INDEX IF EXISTS idx_messages_page_id;
DROP INDEX IF EXISTS idx_conversations_updated;
DROP INDEX IF EXISTS idx_conversations_brand_page;
DROP INDEX IF EXISTS idx_conversations_page_id;
DROP INDEX IF EXISTS idx_page_brands_created;
DROP INDEX IF EXISTS idx_page_brands_brand_id;
DROP INDEX IF EXISTS idx_page_brands_page_id;
DROP INDEX IF EXISTS idx_page_brands_single_primary;

-- Remove foreign key constraints
ALTER TABLE conversations DROP CONSTRAINT IF EXISTS fk_conversations_page;
ALTER TABLE page_brands DROP CONSTRAINT IF EXISTS fk_page_brands_brand;
ALTER TABLE page_brands DROP CONSTRAINT IF EXISTS fk_page_brands_page;

-- Remove columns
ALTER TABLE messages DROP COLUMN IF EXISTS page_id;
ALTER TABLE conversations DROP COLUMN IF EXISTS page_id;

-- Drop junction table
DROP TABLE IF EXISTS page_brands;

COMMIT;

-- Verify rollback
SELECT 'Rollback completed successfully' AS status;
*/

-- ============================================================================
-- POST-MIGRATION TASKS (Run after verification)
-- ============================================================================

/*
-- After 1 week of successful production operation:

BEGIN;

-- Drop deprecated column
ALTER TABLE pages DROP COLUMN IF EXISTS brand_id;

-- Add NOT NULL constraint to conversations.page_id (after cleanup)
ALTER TABLE conversations 
ALTER COLUMN page_id SET NOT NULL;

-- Add foreign key constraint on messages.page_id
ALTER TABLE messages
ADD CONSTRAINT fk_messages_page 
  FOREIGN KEY (page_id) REFERENCES pages(id) ON DELETE CASCADE;

COMMIT;
*/

-- ============================================================================
-- PERFORMANCE TUNING QUERIES
-- ============================================================================

-- Analyze tables for query planner
ANALYZE page_brands;
ANALYZE conversations;
ANALYZE messages;
ANALYZE pages;
ANALYZE brands;

-- Check index usage
SELECT 
  schemaname,
  tablename,
  indexname,
  idx_scan,
  idx_tup_read,
  idx_tup_fetch
FROM pg_stat_user_indexes
WHERE schemaname = 'public'
  AND tablename IN ('page_brands', 'conversations', 'messages')
ORDER BY idx_scan DESC;

-- ============================================================================
-- END OF MIGRATION
-- ============================================================================




