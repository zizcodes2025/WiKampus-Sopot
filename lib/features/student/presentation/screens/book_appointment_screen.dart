import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/app_colors.dart';
import '../../../../core/error_messages.dart';
import '../../../../core/formatting.dart';
import '../../application/helpdesk_scope.dart';
import '../../domain/form_validators.dart';
import '../../domain/ticket.dart';
import '../widgets/common_widgets.dart';

/// Request an in-person appointment. A technician confirms it later.
/// Pops with `true` when the request was sent.
class BookAppointmentScreen extends StatefulWidget {
  const BookAppointmentScreen({super.key});

  @override
  State<BookAppointmentScreen> createState() => _BookAppointmentScreenState();
}

class _BookAppointmentScreenState extends State<BookAppointmentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _reasonController = TextEditingController();

  /// Tickets that can be linked. Loading failures only hide the option.
  Future<List<Ticket>>? _ticketsFuture;

  DateTime? _date;
  TimeOfDay? _time;
  String? _ticketId;
  bool _isSubmitting = false;

  DateTime? get _appointmentDate {
    final date = _date;
    final time = _time;
    if (date == null || time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ticketsFuture ??= HelpdeskScope.of(context).fetchMyTickets().then(
          (tickets) => tickets.where((t) => !t.status.isDone).toList(),
        );
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? today,
      firstDate: DateTime(today.year, today.month, today.day),
      lastDate: today.add(const Duration(days: 90)),
      helpText: 'Choose a day',
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 10, minute: 0),
      helpText: 'Choose a time',
    );
    if (picked != null) setState(() => _time = picked);
  }

  Future<void> _submit() async {
    if (_isSubmitting || !_formKey.currentState!.validate()) return;

    final repository = HelpdeskScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);

    setState(() => _isSubmitting = true);
    try {
      await repository.bookAppointment(
        appointmentDate: _appointmentDate!,
        reason: _reasonController.text,
        ticketId: _ticketId,
      );
      showAppSnackBar(
        messenger,
        'Appointment requested. A technician will confirm it.',
      );
      router.pop(true);
    } catch (error) {
      showAppSnackBar(messenger, friendlyError(error), isError: true);
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Book an Appointment')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text(
                'Pick a time to meet a technician at the IT office. You will '
                'get a notification when it is confirmed.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 24),
              const _Label('Date and time'),
              FormField<DateTime>(
                validator: (_) => validateAppointmentTime(_appointmentDate),
                builder: (field) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _PickerButton(
                            icon: Icons.calendar_today_outlined,
                            text: _date == null
                                ? 'Choose day'
                                : formatDate(_date!),
                            onPressed: _isSubmitting
                                ? null
                                : () async {
                                    await _pickDate();
                                    field.didChange(_appointmentDate);
                                  },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _PickerButton(
                            icon: Icons.schedule,
                            text: _time == null
                                ? 'Choose time'
                                : _time!.format(context),
                            onPressed: _isSubmitting
                                ? null
                                : () async {
                                    await _pickTime();
                                    field.didChange(_appointmentDate);
                                  },
                          ),
                        ),
                      ],
                    ),
                    if (field.hasError)
                      Padding(
                        padding: const EdgeInsets.only(top: 8, left: 12),
                        child: Text(
                          field.errorText!,
                          style: const TextStyle(
                            color: AppColors.error,
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const _Label('What do you need help with?'),
              TextFormField(
                controller: _reasonController,
                textCapitalization: TextCapitalization.sentences,
                minLines: 3,
                maxLines: 6,
                decoration: const InputDecoration(
                  hintText: 'For example: My laptop will not connect to the '
                      'student Wi-Fi',
                ),
                validator: validateAppointmentReason,
              ),
              const SizedBox(height: 20),
              FutureBuilder<List<Ticket>>(
                future: _ticketsFuture,
                builder: (context, snapshot) {
                  final tickets = snapshot.data ?? const <Ticket>[];
                  if (tickets.isEmpty) return const SizedBox.shrink();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _Label('Related ticket (optional)'),
                      DropdownButtonFormField<String?>(
                        initialValue: _ticketId,
                        isExpanded: true,
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('No ticket'),
                          ),
                          for (final ticket in tickets)
                            DropdownMenuItem<String?>(
                              value: ticket.id,
                              child: Text(
                                '${ticket.ticketNumber} · ${ticket.title}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: _isSubmitting
                            ? null
                            : (value) => setState(() => _ticketId = value),
                      ),
                      const SizedBox(height: 20),
                    ],
                  );
                },
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 54,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submit,
                  child: _isSubmitting
                      ? const SizedBox(
                          height: 24,
                          width: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Request Appointment'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PickerButton extends StatelessWidget {
  const _PickerButton({
    required this.icon,
    required this.text,
    required this.onPressed,
  });

  final IconData icon;
  final String text;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Icon(icon, size: 20, color: AppColors.actionBlue),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.textPrimary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }
}
