// Schermata di review con campi pre-compilati editabili
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/di/providers.dart';
import '../../domain/repositories/crm_repository.dart';
import 'scan_provider.dart';
import 'package:pocketcrm/core/utils/demo_utils.dart';
import 'package:pocketcrm/core/localization/l10n_extension.dart';

class ScanReviewScreen extends ConsumerStatefulWidget {
  const ScanReviewScreen({super.key});

  @override
  ConsumerState<ScanReviewScreen> createState() => _ScanReviewScreenState();
}

class _ScanReviewScreenState extends ConsumerState<ScanReviewScreen> {
  late TextEditingController _firstName;
  late TextEditingController _lastName;
  late TextEditingController _email;
  late TextEditingController _phone;
  late TextEditingController _company;
  late TextEditingController _jobTitle;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final state = ref.read(scanNotifierProvider);
    final data = state.parsedData;
    if (kDebugMode) {
      debugPrint('REVIEW: initState - status: ${state.status}, data: $data');
    }
    _firstName = TextEditingController(text: data?.firstName ?? '');
    _lastName = TextEditingController(text: data?.lastName ?? '');
    _email = TextEditingController(text: data?.email ?? '');
    _phone = TextEditingController(text: data?.phone ?? '');
    _company = TextEditingController(text: data?.company ?? '');
    _jobTitle = TextEditingController(text: data?.jobTitle ?? '');
  }

  @override
  Widget build(BuildContext context) {
    final scanState = ref.watch(scanNotifierProvider);
    if (kDebugMode) {
      debugPrint(
          'REVIEW: build - status: ${scanState.status}, data: ${scanState.parsedData}');
    }

    final l10n = context.l10n;

    // Mostra loading se ancora in elaborazione
    if (scanState.status == ScanStatus.processing) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text(l10n.analyzingBusinessCard),
            ],
          ),
        ),
      );
    }

    // Mostra errore
    if (scanState.status == ScanStatus.error) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              Text(scanState.errorMessage ?? (l10n.error)),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: Text(l10n.tryAgain),
              ),
            ],
          ),
        ),
      );
    }

    // Confidence indicator
    final confidence = scanState.parsedData?.confidence ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.verifyData),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            ref.read(scanNotifierProvider.notifier).reset();
            Navigator.pop(context);
          },
        ),
      ),
      body: Column(
        children: [
          // Banner confidenza
          _ConfidenceBanner(confidence: confidence),

          // Form campi editabili
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.contacts.toUpperCase(),
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600,
                        letterSpacing: 1.2, color: Colors.grey)),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(child: _buildField(l10n.firstName, _firstName, Icons.person)),
                    const SizedBox(width: 12),
                    Expanded(child: _buildField(l10n.lastName, _lastName, null)),
                  ]),
                  const SizedBox(height: 12),
                  _buildField(l10n.email, _email, Icons.email),
                  const SizedBox(height: 12),
                  _buildField(l10n.phone, _phone, Icons.phone),
                  const SizedBox(height: 24),
                  Text(l10n.company.toUpperCase(),
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600,
                        letterSpacing: 1.2, color: Colors.grey)),
                  const SizedBox(height: 8),
                  _buildField(l10n.company, _company, Icons.business),
                  const SizedBox(height: 12),
                  _buildField(l10n.jobTitle, _jobTitle, Icons.work_outline),
                ],
              ),
            ),
          ),

          // Bottone salva
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton(
              onPressed: _isSaving ? null : _save,
              child: _isSaving
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : Text(l10n.addContact),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildField(String label, TextEditingController ctrl, IconData? icon) {
    return TextField(
      controller: ctrl,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: icon != null ? Icon(icon, size: 20) : null,
      ),
    );
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    if (!await DemoUtils.checkDemoAction(context, ref)) return;

    if (_firstName.text.trim().isEmpty && _email.text.trim().isEmpty) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.enterNameOrEmail)),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final repo = ref.read(crmRepositoryProvider).requireValue;
      final contact = await repo.createContact(
        firstName: _firstName.text.trim(),
        lastName: _lastName.text.trim(),
        email: _email.text.trim().isEmpty ? null : _email.text.trim(),
        phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
      );

      // The contact exists from here on: a failure below must not reach the
      // outer catch, or saving again would create a duplicate.
      var detailsSaved = true;
      try {
        await _saveCompanyAndJobTitle(repo, contact.id);
      } catch (e) {
        debugPrint('SCAN: company/job title not saved: $e');
        detailsSaved = false;
      }

      if (!mounted) return;
      ref.read(scanNotifierProvider.notifier).reset();
      ref.invalidate(contactsProvider);
      ref.invalidate(companiesProvider);

      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              detailsSaved ? '✅ ${l10n.contactAdded}' : l10n.scanPartialSave,
            ),
            backgroundColor: detailsSaved ? Colors.green : Colors.orange,
          ),
        );
        // Navigate to contact details
        context.go('/contacts/${contact.id}');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${l10n.error}: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  /// Links the scanned company (reusing one with the same name, creating it
  /// otherwise) and stores the job title.
  Future<void> _saveCompanyAndJobTitle(
    CRMRepository repo,
    String contactId,
  ) async {
    final companyName = _company.text.trim();
    final jobTitle = _jobTitle.text.trim();
    if (companyName.isEmpty && jobTitle.isEmpty) return;

    String? companyId;
    Object? companyError;
    if (companyName.isNotEmpty) {
      try {
        final found = await repo.getCompanies(search: companyName);
        final matches = found.companies.where(
          (c) => c.name.trim().toLowerCase() == companyName.toLowerCase(),
        );
        companyId = matches.isNotEmpty
            ? matches.first.id
            : (await repo.createCompany(name: companyName)).id;
      } catch (e) {
        // Still save the job title before reporting the failure.
        companyError = e;
      }
    }

    if (companyId != null || jobTitle.isNotEmpty) {
      await repo.updateContact(
        contactId,
        companyId: companyId,
        customFields: jobTitle.isEmpty ? null : {'jobTitle': jobTitle},
      );
    }
    if (companyError != null) throw companyError;
  }

  @override
  void dispose() {
    _firstName.dispose(); _lastName.dispose();
    _email.dispose(); _phone.dispose();
    _company.dispose(); _jobTitle.dispose();
    super.dispose();
  }
}

// Banner che mostra confidenza del parsing
class _ConfidenceBanner extends StatelessWidget {
  final double confidence;
  const _ConfidenceBanner({required this.confidence});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final color = confidence >= 0.7
        ? Colors.green
        : confidence >= 0.4
            ? Colors.orange
            : Colors.red;

    final message = confidence >= 0.7
        ? (l10n.confidenceHigh)
        : confidence >= 0.4
            ? (l10n.confidenceMedium)
            : (l10n.confidenceLow);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: color.withValues(alpha: 0.1),
      child: Text(message,
        style: TextStyle(color: color, fontWeight: FontWeight.w500, fontSize: 13)),
    );
  }
}