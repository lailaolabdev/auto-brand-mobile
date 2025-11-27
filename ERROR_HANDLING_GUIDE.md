# Error Handling Guide

## Overview
This guide documents the standardized error handling system implemented across the mobile app.

## Components

### 1. AppDialog (`lib/shared/widgets/app_dialog.dart`)
A reusable dialog component for displaying important messages to users.

#### Types:
- **Success** - Green check icon, for successful operations
- **Error** - Red error icon, for failures and errors
- **Warning** - Yellow warning icon, for warnings
- **Info** - Blue info icon, for informational messages

#### Usage Examples:

**Show Error Dialog:**
```dart
await AppDialog.showError(
  context: context,
  title: 'Error Creating Brand',
  message: 'Failed to create your brand. Please try again.',
);
```

**Show Success Dialog:**
```dart
await AppDialog.showSuccess(
  context: context,
  message: 'Brand created successfully!',
);
```

**Show Warning Dialog:**
```dart
await AppDialog.showWarning(
  context: context,
  title: 'Unsaved Changes',
  message: 'You have unsaved changes that will be lost.',
);
```

**Show Confirmation Dialog:**
```dart
final confirmed = await AppDialog.showConfirm(
  context: context,
  title: 'Delete Brand',
  message: 'Are you sure you want to delete this brand?',
  confirmText: 'Delete',
  cancelText: 'Cancel',
  type: DialogType.error,
);

if (confirmed) {
  // User confirmed
}
```

### 2. AppSnackBar (`lib/shared/widgets/app_snackbar.dart`)
A reusable snackbar component for quick, non-intrusive feedback.

#### Types:
- **Success** - Green background
- **Error** - Red background
- **Warning** - Yellow background
- **Info** - Blue background

#### Usage Examples:

**Show Error Snackbar:**
```dart
AppSnackBar.showError(
  context,
  'Failed to upload image',
  actionLabel: 'Retry',
  onActionPressed: () => _retryUpload(),
);
```

**Show Success Snackbar:**
```dart
AppSnackBar.showSuccess(
  context,
  'Changes saved successfully!',
);
```

**Show Warning Snackbar:**
```dart
AppSnackBar.showWarning(
  context,
  'Low storage space available',
);
```

**Show Info Snackbar:**
```dart
AppSnackBar.showInfo(
  context,
  'Syncing data in background...',
);
```

## When to Use What

### Use Dialog When:
- The error is critical and requires user attention
- The user needs to make a decision (confirmation)
- The operation failed and user needs to know details
- Success message is important (e.g., payment completed)

### Use SnackBar When:
- Providing quick feedback (success, error, info)
- Non-critical information
- Confirmation of background operations
- Quick status updates

## Error Analysis & Debugging

### The "Brand ID Not Found" Error

**What Happened:**
When submitting the brand creation form, the app received a successful response (201 status) from the backend, but the response structure didn't contain the expected `id` field.

**Root Cause Analysis:**

#### Frontend Expected:
```json
{
  "id": "123",
  "name": "Brand Name",
  "industry": "Technology",
  "tone": "Friendly"
}
```

#### Backend Might Be Returning:
```json
// Option 1: Nested data
{
  "success": true,
  "data": {
    "id": "123",
    "name": "Brand Name"
  }
}

// Option 2: Different field name
{
  "brand_id": "123",
  "name": "Brand Name"
}

// Option 3: No ID at all
{
  "success": true,
  "message": "Brand created"
}
```

**Is This a Frontend or Backend Issue?**

This is primarily a **Backend Issue** because:
1. ✅ Frontend is making the correct request with proper data
2. ✅ Backend responds with 201 (success)
3. ❌ Backend is not returning the brand ID in the expected format
4. ❌ API contract mismatch - frontend expects specific response structure

**Solution Implemented:**

The frontend has been updated to:
1. **Handle Multiple Response Formats** - Check for `id`, `brand_id`, `brandId`, `_id`, `data.id`
2. **Detailed Debug Logging** - Print the exact response structure
3. **Better Error Messages** - Show users exactly what went wrong
4. **Proper Error UI** - Use standardized dialogs and snackbars

### How to Debug API Issues

When you get an error, check the console for:

```
==================== API RESPONSE DEBUG ====================
Status Code: 201
Response Data Type: _InternalLinkedHashMap<String, dynamic>
Response Data: {success: true, message: Brand created}
Response Keys: [success, message]
Full Response Map: {success: true, message: Brand created}
===========================================================
Extracted Brand ID: null
```

This tells you:
- ✅ The API call succeeded (201)
- ✅ The response is a Map
- ❌ The response doesn't have an `id` field
- ❌ Brand ID is null

**Action Required:** Update the backend to return the brand ID in the response.

## Best Practices

1. **Always wrap API calls in try-catch**
   ```dart
   try {
     final response = await dio.post('/endpoint');
     // handle success
   } on DioException catch (e) {
     // handle network/server errors
   } catch (e) {
     // handle unexpected errors
   }
   ```

2. **Use specific error types**
   - `DioException` for network/API errors
   - Custom exceptions for business logic errors

3. **Provide actionable error messages**
   - ❌ "Error occurred"
   - ✅ "Failed to upload image. Please check your internet connection and try again."

4. **Log errors for debugging**
   ```dart
   print('Error: $e');
   print('Stack Trace: $stackTrace');
   ```

5. **Show appropriate UI based on error severity**
   - Critical errors → Dialog
   - Quick feedback → SnackBar
   - Background errors → Silent with retry

6. **Always check mounted before showing UI**
   ```dart
   if (mounted) {
     AppDialog.showError(context: context, message: 'Error');
   }
   ```

## Testing Error Handling

### Test Network Errors:
- Turn off internet
- Try operation
- Should show "No Internet Connection" dialog

### Test Server Errors:
- Backend returns 500
- Should show "Server Error" dialog with details

### Test Validation Errors:
- Invalid input
- Should show validation message inline

### Test Success:
- Successful operation
- Should show success feedback

## Conclusion

The standardized error handling system ensures:
- ✅ Consistent user experience
- ✅ Better debugging capabilities
- ✅ Clear communication of errors
- ✅ Actionable error messages
- ✅ Professional error UI

Always use `AppDialog` and `AppSnackBar` instead of raw Flutter widgets for consistency.

