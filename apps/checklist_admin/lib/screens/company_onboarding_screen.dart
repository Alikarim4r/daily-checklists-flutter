import 'package:checklist_shared/checklist_shared.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design/checkadmin_errors.dart';

class CompanyOnboardingScreen extends ConsumerStatefulWidget {
  const CompanyOnboardingScreen({
    super.key,
    required this.profile,
    required this.language,
  });

  final Profile profile;
  final String language;

  @override
  ConsumerState<CompanyOnboardingScreen> createState() =>
      _CompanyOnboardingScreenState();
}

class _CompanyOnboardingScreenState
    extends ConsumerState<CompanyOnboardingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameEn = TextEditingController();
  final _nameAr = TextEditingController();
  final _country = TextEditingController(text: 'QA');
  String _defaultLanguage = 'en';
  bool _busy = false;
  String? _message;

  bool get ar => widget.language == 'ar';

  @override
  void dispose() {
    _nameEn.dispose();
    _nameAr.dispose();
    _country.dispose();
    super.dispose();
  }

  Future<void> _createCompany() async {
    if (!_formKey.currentState!.validate() || _busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await ref
          .read(organizationRepositoryProvider)
          .createSelfServiceCompany(
            nameEn: _nameEn.text,
            nameAr: _nameAr.text,
            countryCode: _country.text,
            defaultLanguage: _defaultLanguage,
          );
      ref.invalidate(currentProfileProvider);
    } catch (error) {
      if (mounted) {
        setState(
          () => _message = checkAdminUserMessage(error, widget.language),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.profile.selfServiceCompanySignup) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.hourglass_top_rounded, size: 48),
                const SizedBox(height: 14),
                Text(
                  ar
                      ? 'هذا الحساب بانتظار اعتماد مسؤول الشركة.'
                      : 'This account is waiting for company administrator approval.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: () => ref.read(authRepositoryProvider).signOut(),
                  child: Text(ar ? 'تسجيل الخروج' : 'Sign out'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(ar ? 'إنشاء الشركة' : 'Create company'),
        actions: [
          TextButton(
            onPressed: () => ref.read(authRepositoryProvider).signOut(),
            child: Text(ar ? 'خروج' : 'Sign out'),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Icon(
                          Icons.domain_add_outlined,
                          size: 48,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          ar ? 'إعداد حساب الشركة' : 'Set up your company',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          ar
                              ? 'أدخل بيانات الشركة. ستصبح مالك إدارة هذه الشركة تلقائيًا، ثم تنتقل لاختيار الاشتراك عبر Google Play.'
                              : 'Enter the company details. You will become this company’s administrator automatically, then continue to Google Play subscription selection.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 22),
                        TextFormField(
                          controller: _nameEn,
                          textCapitalization: TextCapitalization.words,
                          decoration: InputDecoration(
                            labelText: ar
                                ? 'اسم الشركة بالإنجليزية'
                                : 'Company name',
                            prefixIcon: const Icon(Icons.business_outlined),
                            border: const OutlineInputBorder(),
                          ),
                          validator: (value) => (value?.trim().length ?? 0) < 2
                              ? (ar
                                    ? 'اسم الشركة مطلوب'
                                    : 'Company name is required')
                              : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _nameAr,
                          textDirection: TextDirection.rtl,
                          decoration: InputDecoration(
                            labelText: ar
                                ? 'اسم الشركة بالعربية'
                                : 'Company name in Arabic (optional)',
                            prefixIcon: const Icon(Icons.translate_rounded),
                            border: const OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _country,
                                textCapitalization:
                                    TextCapitalization.characters,
                                maxLength: 2,
                                decoration: InputDecoration(
                                  counterText: '',
                                  labelText: ar ? 'رمز الدولة' : 'Country code',
                                  hintText: 'QA',
                                  border: const OutlineInputBorder(),
                                ),
                                validator: (value) {
                                  final code = (value ?? '')
                                      .trim()
                                      .toUpperCase();
                                  return RegExp(r'^[A-Z]{2}$').hasMatch(code)
                                      ? null
                                      : (ar
                                            ? 'استخدم رمزًا من حرفين'
                                            : 'Use a 2-letter code');
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                initialValue: _defaultLanguage,
                                decoration: InputDecoration(
                                  labelText: ar
                                      ? 'اللغة الافتراضية'
                                      : 'Default language',
                                  border: const OutlineInputBorder(),
                                ),
                                items: const [
                                  DropdownMenuItem(
                                    value: 'en',
                                    child: Text('English'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'ar',
                                    child: Text('العربية'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'bn',
                                    child: Text('বাংলা'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'hi',
                                    child: Text('हिन्दी'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'ml',
                                    child: Text('മലയാളം'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'tl',
                                    child: Text('Filipino'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'ta',
                                    child: Text('தமிழ்'),
                                  ),
                                ],
                                onChanged: (value) {
                                  if (value != null) {
                                    setState(() => _defaultLanguage = value);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        if (_message != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            _message!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ],
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          onPressed: _busy ? null : _createCompany,
                          icon: _busy
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.arrow_forward_rounded),
                          label: Text(
                            ar
                                ? 'إنشاء الشركة والمتابعة للاشتراك'
                                : 'Create company & continue to subscription',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
