import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:dio/dio.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../data/models/order_model.dart';

class OrderDetailScreen extends StatefulWidget {
  final String orderId;

  const OrderDetailScreen({super.key, required this.orderId});

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  bool _isLoading = true;
  bool _isUpdating = false;
  OrderModel? _order;

  @override
  void initState() {
    super.initState();
    _loadOrder();
  }

  Future<void> _loadOrder() async {
    setState(() => _isLoading = true);
    try {
      final dio = DioClient().dio;
      final response = await dio.get('/orders/${widget.orderId}');

      if (response.data != null) {
        setState(() {
          _order = OrderModel.fromJson(response.data);
        });
      }
    } on DioException catch (e) {
      print('ERROR - Loading order: $e');
      if (mounted) {
        AppSnackBar.showError(
            context, e.response?.data['error'] ?? 'Failed to load order');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _updateStatus(String newStatus) async {
    setState(() => _isUpdating = true);
    try {
      final dio = DioClient().dio;
      await dio.patch('/orders/${widget.orderId}/status', data: {
        'status': newStatus,
      });

      if (mounted) {
        AppSnackBar.showSuccess(context, 'Order status updated');
        _loadOrder();
      }
    } on DioException catch (e) {
      print('ERROR - Updating order: $e');
      if (mounted) {
        AppSnackBar.showError(
            context, e.response?.data['error'] ?? 'Failed to update order');
      }
    } finally {
      if (mounted) {
        setState(() => _isUpdating = false);
      }
    }
  }

  Future<void> _sendPaymentRequest() async {
    setState(() => _isUpdating = true);
    try {
      final dio = DioClient().dio;
      final response =
          await dio.post('/orders/${widget.orderId}/payments', data: {
        'method': 'bcel_onepay',
      });

      if (mounted) {
        final paymentUrl = response.data['payment_url'];
        final qrCode = response.data['qr_code'];

        if (qrCode != null) {
          _showPaymentQRDialog(qrCode, paymentUrl);
        } else {
          AppSnackBar.showSuccess(context, 'Payment request sent to customer');
        }
        _loadOrder();
      }
    } on DioException catch (e) {
      print('ERROR - Creating payment: $e');
      if (mounted) {
        AppSnackBar.showError(
            context, e.response?.data['error'] ?? 'Failed to create payment');
      }
    } finally {
      if (mounted) {
        setState(() => _isUpdating = false);
      }
    }
  }

  void _showPaymentQRDialog(String qrCode, String? paymentUrl) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Payment QR Code'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Image.network(
                qrCode,
                width: 200,
                height: 200,
                errorBuilder: (context, error, stackTrace) => Container(
                  width: 200,
                  height: 200,
                  color: AppColors.divider,
                  child: const Icon(Icons.qr_code, size: 100),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Amount: ${_formatCurrency(_order?.total ?? 0)}',
              style: AppTextStyles.h3,
            ),
            if (paymentUrl != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: paymentUrl));
                  AppSnackBar.showSuccess(context, 'Payment link copied!');
                },
                icon: const Icon(Icons.copy, size: 18),
                label: const Text('Copy Payment Link'),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _cancelOrder() async {
    final confirmed = await AppDialog.showConfirm(
      context: context,
      title: 'Cancel Order',
      message: 'Are you sure you want to cancel this order?',
      confirmText: 'Cancel Order',
      isDestructive: true,
    );

    if (confirmed != true) return;

    setState(() => _isUpdating = true);
    try {
      final dio = DioClient().dio;
      await dio.post('/orders/${widget.orderId}/cancel');

      if (mounted) {
        AppSnackBar.showSuccess(context, 'Order cancelled');
        _loadOrder();
      }
    } on DioException catch (e) {
      print('ERROR - Cancelling order: $e');
      if (mounted) {
        AppSnackBar.showError(
            context, e.response?.data['error'] ?? 'Failed to cancel order');
      }
    } finally {
      if (mounted) {
        setState(() => _isUpdating = false);
      }
    }
  }

  String _formatCurrency(double amount) {
    return '₭${amount.toStringAsFixed(0).replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]},',
        )}';
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'pending':
        return AppColors.warning;
      case 'confirmed':
        return AppColors.primary;
      case 'preparing':
        return Colors.orange;
      case 'delivered':
        return AppColors.success;
      case 'cancelled':
        return AppColors.error;
      default:
        return AppColors.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          title: const Text('Order Details'),
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_order == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          title: const Text('Order Details'),
        ),
        body: const Center(child: Text('Order not found')),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: Text('Order #${_order!.id.substring(0, 8).toUpperCase()}'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'cancel') _cancelOrder();
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'cancel',
                child: Row(
                  children: [
                    Icon(Icons.cancel, color: Colors.red),
                    SizedBox(width: 8),
                    Text('Cancel Order', style: TextStyle(color: Colors.red)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadOrder,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Status Card
              _buildStatusCard(),
              const SizedBox(height: 16),

              // Customer Info Card
              _buildCustomerCard(),
              const SizedBox(height: 16),

              // Order Items Card
              _buildItemsCard(),
              const SizedBox(height: 16),

              // Payment Card
              _buildPaymentCard(),
              const SizedBox(height: 16),

              // Conversation Link
              if (_order!.conversationId != null) ...[
                _buildConversationCard(),
                const SizedBox(height: 16),
              ],

              // Notes
              if (_order!.notes != null && _order!.notes!.isNotEmpty) ...[
                _buildNotesCard(),
                const SizedBox(height: 16),
              ],

              // Order History
              _buildHistoryCard(),
              const SizedBox(height: 100),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _buildBottomActions(),
    );
  }

  Widget _buildStatusCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: _getStatusColor(_order!.status).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      Text(_order!.statusIcon,
                          style: const TextStyle(fontSize: 20)),
                      const SizedBox(width: 8),
                      Text(
                        _order!.statusLabel,
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: _getStatusColor(_order!.status),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Text(
                  _order!.sourceLabel,
                  style: AppTextStyles.small.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.access_time,
                    size: 16, color: AppColors.textSecondary),
                const SizedBox(width: 8),
                Text(
                  'Created: ${DateFormat('MMM d, yyyy h:mm a').format(_order!.createdAt)}',
                  style: AppTextStyles.small.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCustomerCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.person_outline, color: AppColors.primary),
                const SizedBox(width: 8),
                Text('Customer', style: AppTextStyles.h3),
              ],
            ),
            const SizedBox(height: 16),
            _buildInfoRow(Icons.badge_outlined, 'Name', _order!.customerName),
            _buildInfoRow(Icons.phone_outlined, 'Phone', _order!.customerPhone),
            if (_order!.customerAddress != null)
              _buildInfoRow(Icons.location_on_outlined, 'Address',
                  _order!.customerAddress!),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                Text(value, style: AppTextStyles.body),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildItemsCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.shopping_cart_outlined, color: AppColors.primary),
                const SizedBox(width: 8),
                Text('Order Items', style: AppTextStyles.h3),
              ],
            ),
            const SizedBox(height: 16),
            ..._order!.items.map((item) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      Text(
                        '${item.quantity}x',
                        style: AppTextStyles.bodyMedium.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Text(item.productName)),
                      Text(_formatCurrency(item.total)),
                    ],
                  ),
                )),
            const Divider(),
            _buildTotalRow('Subtotal', _order!.subtotal),
            _buildTotalRow('Delivery Fee', _order!.deliveryFee),
            const Divider(),
            _buildTotalRow('Total', _order!.total, isTotal: true),
          ],
        ),
      ),
    );
  }

  Widget _buildTotalRow(String label, double amount, {bool isTotal = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: isTotal
                ? AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600)
                : AppTextStyles.body,
          ),
          Text(
            _formatCurrency(amount),
            style: isTotal
                ? AppTextStyles.h3.copyWith(color: AppColors.primary)
                : AppTextStyles.body,
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.payment, color: AppColors.primary),
                const SizedBox(width: 8),
                Text('Payment', style: AppTextStyles.h3),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Method',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      Text(
                        _order!.paymentMethod ?? 'Not selected',
                        style: AppTextStyles.body,
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _order!.paymentStatus == 'paid'
                        ? AppColors.success.withOpacity(0.1)
                        : AppColors.warning.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    _order!.paymentStatusLabel,
                    style: AppTextStyles.small.copyWith(
                      color: _order!.paymentStatus == 'paid'
                          ? AppColors.success
                          : AppColors.warning,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            if (_order!.paymentStatus != 'paid') ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isUpdating ? null : _sendPaymentRequest,
                      icon: const Icon(Icons.qr_code),
                      label: const Text('Show QR Code'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        // TODO: Copy payment link
                        AppSnackBar.showInfo(context, 'Payment link copied');
                      },
                      icon: const Icon(Icons.link),
                      label: const Text('Copy Link'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildConversationCard() {
    return Card(
      child: ListTile(
        leading: Icon(Icons.chat_outlined, color: AppColors.primary),
        title: const Text('View Conversation'),
        subtitle: const Text('See the chat with this customer'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push('/chats/${_order!.conversationId}'),
      ),
    );
  }

  Widget _buildNotesCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.note_outlined, color: AppColors.primary),
                const SizedBox(width: 8),
                Text('Notes', style: AppTextStyles.h3),
              ],
            ),
            const SizedBox(height: 12),
            Text(_order!.notes!, style: AppTextStyles.body),
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.history, color: AppColors.primary),
                const SizedBox(width: 8),
                Text('Order History', style: AppTextStyles.h3),
              ],
            ),
            const SizedBox(height: 16),
            _buildHistoryItem(
              'Order Created',
              DateFormat('MMM d, h:mm a').format(_order!.createdAt),
              Icons.add_circle_outline,
            ),
            // TODO: Add more history items from API
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryItem(String title, String time, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.textSecondary),
          const SizedBox(width: 12),
          Expanded(child: Text(title, style: AppTextStyles.body)),
          Text(
            time,
            style:
                AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomActions() {
    if (_order!.status == 'cancelled' || _order!.status == 'delivered') {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: SafeArea(
        child: Row(
          children: [
            if (_order!.status != 'cancelled')
              Expanded(
                child: OutlinedButton(
                  onPressed: _isUpdating ? null : _cancelOrder,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.error,
                    side: const BorderSide(color: AppColors.error),
                  ),
                  child: const Text('Cancel'),
                ),
              ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: ElevatedButton(
                onPressed: _isUpdating ? null : () => _showStatusUpdateSheet(),
                child: _isUpdating
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Update Status'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showStatusUpdateSheet() {
    showModalBottomSheet(
      context: context,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Update Order Status', style: AppTextStyles.h3),
            const SizedBox(height: 16),
            _buildStatusOption('confirmed', 'Confirmed', Icons.check),
            _buildStatusOption('preparing', 'Preparing', Icons.restaurant),
            _buildStatusOption('ready', 'Ready for Pickup', Icons.inventory),
            _buildStatusOption('delivered', 'Delivered', Icons.check_circle),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusOption(String status, String label, IconData icon) {
    final isCurrentStatus = _order!.status == status;
    return ListTile(
      leading: Icon(icon,
          color: isCurrentStatus ? AppColors.success : AppColors.textSecondary),
      title: Text(label),
      trailing: isCurrentStatus
          ? const Icon(Icons.check, color: AppColors.success)
          : null,
      onTap: isCurrentStatus
          ? null
          : () {
              Navigator.pop(context);
              _updateStatus(status);
            },
    );
  }
}
