import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/widgets/widgets.dart';
import '../../domain/entities/lead_entity.dart';
import '../../domain/entities/lead_enums.dart';
import 'lead_badge_helpers.dart';

typedef UpdateLeadSubmitCallback = Future<bool> Function({
  required LeadStatus status,
  required LeadPriority priority,
  required String notesInput,
});

class LeadUpdateCard extends StatefulWidget {
  const LeadUpdateCard({
    super.key,
    required this.lead,
    required this.isUpdating,
    this.errorMessage,
    required this.onClearError,
    required this.onSave,
  });

  final LeadEntity lead;
  final bool isUpdating;
  final String? errorMessage;
  final VoidCallback onClearError;
  final UpdateLeadSubmitCallback onSave;

  @override
  State<LeadUpdateCard> createState() => _LeadUpdateCardState();
}

class _LeadUpdateCardState extends State<LeadUpdateCard> {
  final TextEditingController _notesController = TextEditingController();
  bool _isEditing = false;
  late LeadStatus _selectedStatus;
  late LeadPriority _selectedPriority;

  @override
  void initState() {
    super.initState();
    _syncFromLead(widget.lead);
  }

  @override
  void didUpdateWidget(covariant LeadUpdateCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isEditing && oldWidget.lead != widget.lead) {
      _syncFromLead(widget.lead);
    }
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  void _syncFromLead(LeadEntity lead) {
    _selectedStatus = lead.status;
    _selectedPriority = lead.priority;
    _notesController.text = lead.notes ?? '';
  }

  void _startEditing() {
    widget.onClearError();
    setState(() {
      _syncFromLead(widget.lead);
      _isEditing = true;
    });
  }

  void _cancelEditing() {
    widget.onClearError();
    setState(() {
      _syncFromLead(widget.lead);
      _isEditing = false;
    });
  }

  Future<void> _submit() async {
    final success = await widget.onSave(
      status: _selectedStatus,
      priority: _selectedPriority,
      notesInput: _notesController.text,
    );
    if (!mounted) return;
    if (success) {
      setState(() {
        _isEditing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lead updated successfully.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lead = widget.lead;
    final notesText = lead.notes?.trim();

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.edit_note_rounded,
                size: 20,
                color: AppColors.employeePrimary,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Status, Priority & Notes',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              if (!_isEditing)
                TextButton.icon(
                  onPressed: _startEditing,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Edit'),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (!_isEditing) ...[
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                CrmStatusBadge(status: mapLeadStatusToBadge(lead.status)),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colorForLeadPriority(lead.priority)
                        .withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Text(
                    '${lead.priority.label} Priority',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colorForLeadPriority(lead.priority),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text('Notes', style: theme.textTheme.labelMedium),
            const SizedBox(height: AppSpacing.xs),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.slate50,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.slate200),
              ),
              child: Text(
                notesText != null && notesText.isNotEmpty
                    ? notesText
                    : 'No notes added yet.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: notesText != null && notesText.isNotEmpty
                      ? AppColors.slate900
                      : AppColors.slate400,
                ),
              ),
            ),
          ] else ...[
            if (widget.errorMessage != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.statusOverdueBg,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(
                    color: AppColors.error.withValues(alpha: 0.3),
                  ),
                ),
                child: Text(
                  widget.errorMessage!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: AppColors.error,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            Text('Status', style: theme.textTheme.labelLarge),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                for (final status in LeadStatus.values)
                  ChoiceChip(
                    label: Text(status.label),
                    selected: _selectedStatus == status,
                    showCheckmark: false,
                    selectedColor: AppColors.softBlueSurface,
                    backgroundColor: AppColors.slate50,
                    side: BorderSide(
                      color: _selectedStatus == status
                          ? AppColors.employeePrimary
                          : AppColors.slate200,
                    ),
                    onSelected: widget.isUpdating
                        ? null
                        : (_) {
                            widget.onClearError();
                            setState(() => _selectedStatus = status);
                          },
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text('Priority', style: theme.textTheme.labelLarge),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                for (final priority in LeadPriority.values)
                  ChoiceChip(
                    label: Text(priority.label),
                    selected: _selectedPriority == priority,
                    showCheckmark: false,
                    selectedColor: AppColors.softBlueSurface,
                    backgroundColor: AppColors.slate50,
                    side: BorderSide(
                      color: _selectedPriority == priority
                          ? AppColors.employeePrimary
                          : AppColors.slate200,
                    ),
                    onSelected: widget.isUpdating
                        ? null
                        : (_) {
                            widget.onClearError();
                            setState(() => _selectedPriority = priority);
                          },
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _notesController,
              labelText: 'Notes',
              hintText: 'Add call outcomes or follow-up notes',
              maxLines: 3,
              enabled: !widget.isUpdating,
              onChanged: (_) {
                widget.onClearError();
                setState(() {});
              },
              suffixIcon: _notesController.text.isNotEmpty
                  ? IconButton(
                      tooltip: 'Clear notes',
                      onPressed: widget.isUpdating
                          ? null
                          : () {
                              widget.onClearError();
                              setState(() => _notesController.clear());
                            },
                      icon: const Icon(Icons.close_rounded),
                    )
                  : null,
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: AppSecondaryButton(
                    label: 'Cancel',
                    onPressed: widget.isUpdating ? null : _cancelEditing,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: AppPrimaryButton(
                    label: 'Save Changes',
                    isLoading: widget.isUpdating,
                    onPressed: _submit,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
