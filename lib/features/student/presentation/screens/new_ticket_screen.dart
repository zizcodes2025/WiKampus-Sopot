import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/app_colors.dart';
import '../../../../core/error_messages.dart';
import '../../application/helpdesk_scope.dart';
import '../../domain/form_validators.dart';
import '../../domain/ticket.dart';
import '../widgets/common_widgets.dart';
import '../widgets/status_styles.dart';

/// Form for reporting a new IT problem. Pops with `true` when a ticket
/// was created.
class NewTicketScreen extends StatefulWidget {
  const NewTicketScreen({super.key});

  @override
  State<NewTicketScreen> createState() => _NewTicketScreenState();
}

class _NewTicketScreenState extends State<NewTicketScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();

  TicketCategory? _category;
  TicketPriority _priority = TicketPriority.medium;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting || !_formKey.currentState!.validate()) return;

    final repository = HelpdeskScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);

    setState(() => _isSubmitting = true);
    try {
      final ticket = await repository.createTicket(
        title: _titleController.text,
        description: _descriptionController.text,
        category: _category!,
        priority: _priority,
      );
      showAppSnackBar(
        messenger,
        'Ticket ${ticket.ticketNumber} submitted. '
        'A technician will pick it up soon.',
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
      appBar: AppBar(title: const Text('Submit a Ticket')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text(
                'Tell us what is wrong and we will get a technician on it.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 24),
              const _Label('Title'),
              TextFormField(
                controller: _titleController,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  hintText: 'For example: Cannot connect to campus Wi-Fi',
                ),
                validator: validateTicketTitle,
              ),
              const SizedBox(height: 20),
              const _Label('Category'),
              DropdownButtonFormField<TicketCategory>(
                initialValue: _category,
                hint: const Text('Choose a category'),
                items: [
                  for (final category in TicketCategory.values)
                    DropdownMenuItem(
                      value: category,
                      child: Row(
                        children: [
                          Icon(
                            categoryIcon(category),
                            size: 20,
                            color: AppColors.actionBlue,
                          ),
                          const SizedBox(width: 10),
                          Text(category.label),
                        ],
                      ),
                    ),
                ],
                onChanged: _isSubmitting
                    ? null
                    : (value) => setState(() => _category = value),
                validator: (value) =>
                    value == null ? 'Please choose a category' : null,
              ),
              const SizedBox(height: 20),
              const _Label('Priority'),
              DropdownButtonFormField<TicketPriority>(
                initialValue: _priority,
                items: [
                  for (final priority in TicketPriority.values)
                    DropdownMenuItem(
                      value: priority,
                      child: Text(priority.label),
                    ),
                ],
                onChanged: _isSubmitting
                    ? null
                    : (value) => setState(
                          () => _priority = value ?? TicketPriority.medium,
                        ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Use "Urgent" only when you cannot work or study at all.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 20),
              const _Label('Description'),
              TextFormField(
                controller: _descriptionController,
                textCapitalization: TextCapitalization.sentences,
                minLines: 5,
                maxLines: 10,
                decoration: const InputDecoration(
                  hintText: 'What happened, where you are, and what you '
                      'have already tried.',
                  alignLabelWithHint: true,
                ),
                validator: validateTicketDescription,
              ),
              const SizedBox(height: 28),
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
                      : const Text('Submit Ticket'),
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
