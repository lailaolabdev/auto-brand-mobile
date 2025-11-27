# 📘 AI Content Wizard - User Guide

## ✅ What You Just Completed

Great work! You've successfully used the AI Content Planning Wizard. Here's what happened:

### 1. **Content Plan Created** ✓
- Your AI analyzed your brand
- Generated **7 posts** based on your goals and themes
- Scheduled them over the next **7 days**
- Status: **Ready to review**

### 2. **What Happens After "View Calendar"**

When you click **"View Calendar →"**, you will:

1. **Navigate to the Calendar Screen** (Home tab)
   - This is the main screen with the calendar view
   - You'll see your generated posts on the calendar

2. **Review Your Posts**
   - Each day will have scheduled posts
   - Posts include:
     - AI-written captions
     - Suggested images from your uploaded assets
     - Optimal posting times
     - Platform-specific formatting

3. **Take Action**
   - ✏️ **Edit**: Click any post to modify text, change images
   - ✅ **Approve**: Mark posts as ready to publish
   - 🗑️ **Delete**: Remove posts you don't want
   - ➕ **Add More**: Create additional posts manually

---

## 🔄 Complete User Flow

```
AI Wizard Complete
       ↓
Click "View Calendar"
       ↓
📅 Calendar Screen Opens
       ↓
See 7 Generated Posts
       ↓
Review & Edit Posts
       ↓
Connect Social Accounts (Settings → Connect Accounts)
       ↓
Approve Posts
       ↓
🚀 Auto-Publish at Scheduled Times
```

---

## 📍 Where Are You Now?

After clicking **"View Calendar →"**, you're at:
- **Screen**: Calendar (Home Tab)
- **Bottom Nav**: Calendar icon is selected
- **View**: Month/Week calendar with your posts

---

## 🎯 Next Actions Explained

### 1. **Review posts in your calendar**
   - **Where**: Home (Calendar) tab
   - **What**: See all 7 generated posts on their scheduled dates
   - **How**: Tap any date to see posts, tap a post to view details

### 2. **Approve or edit posts**
   - **Where**: Tap any post → Post Detail screen
   - **What**: Edit caption, change image, modify posting time
   - **How**: Click edit icon, make changes, save

### 3. **Connect social accounts**
   - **Where**: Settings → Connect Accounts
   - **What**: Link Instagram, Facebook, Twitter, etc.
   - **Why**: Required for auto-publishing
   - **How**: Follow OAuth flow for each platform

### 4. **We'll publish automatically**
   - **When**: At the scheduled time for each post
   - **Where**: All connected social media accounts
   - **What**: Posts go live automatically
   - **Note**: You can manually publish anytime

---

## 🔁 Want to Create More Content?

You have 2 ways to access the wizard again:

### Option 1: From Success Screen
- Click **"Plan More Content"**
- Restarts the wizard

### Option 2: From Settings
- Go to **Settings** tab (bottom nav)
- Tap **"AI Content Planning"** (purple highlighted)
- Starts a new content plan

---

## 📊 Your Current Plan Summary

Based on the terminal output, your plan includes:

- **Plan ID**: `fc3e9267-8525-492c-a4b6-458e40ea1ee6`
- **Brand ID**: `de7fe2f2-a5c0-468b-b017-7055a86a7eb7`
- **Goals**: Increase Awareness, Drive Sales
- **Themes**: 
  - Product Highlights (2 posts)
  - Brand Story (1 post)
  - Customer Stories (1 post)
  - Industry Insights (3 posts)
- **Target Audience**: Restaurant owners
- **Posting Times**: 9:00 AM, 3:00 PM, 9:00 PM
- **Duration**: 7 days (Nov 28 - Dec 4, 2025)
- **Total Posts**: 7
- **Status**: ✅ Completed

---

## ❓ FAQ

### Q: I don't see my posts on the calendar?
**A**: The backend needs to ensure generated posts are returned via `GET /posts` endpoint with the correct dates.

### Q: Can I edit the AI-generated posts?
**A**: Yes! Tap any post to edit caption, change images, or modify scheduling.

### Q: How do I publish now instead of waiting?
**A**: Open post details → Click "Publish Now" button

### Q: Can I create more than 7 posts?
**A**: Yes! Either:
- Run the wizard again with a longer package (30/90/180 days)
- Manually create posts using the "+" button

### Q: What if I want to change my content strategy?
**A**: Run the wizard again! Each run creates a new plan and generates fresh content.

---

## 🚨 Troubleshooting

### The calendar is empty after clicking "View Calendar"
**Cause**: Backend hasn't synced generated posts yet  
**Solution**: 
1. Pull down to refresh the calendar
2. Check that `GET /posts` returns your 7 posts
3. Verify post dates are between Nov 28 - Dec 4, 2025

### I want to go back to the wizard
**Solution**: 
- From anywhere: **Settings → AI Content Planning**

### I accidentally closed the success screen
**No problem!** Your posts are saved. Just:
- Tap **Calendar** tab (home icon)
- Your 7 posts will be there

---

## 🎉 You're All Set!

Your AI-generated content plan is ready. Click **"View Calendar →"** to see your posts and start reviewing them!

**Happy posting! 🚀**

