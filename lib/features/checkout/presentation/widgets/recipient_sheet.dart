import 'package:flutter/material.dart';

import '../../../../generated/l10n/app_localizations.dart';
import '../../../auth/domain/uzbek_phone.dart';
import '../../../auth/presentation/widgets/phone_field.dart';

/// Oluvchini o'zgartirish: ism + telefon (boshqa odamga buyurtma).
class RecipientSheet extends StatefulWidget {
  const RecipientSheet({
    required this.initialName,
    required this.initialPhone,
    required this.profileName,
    required this.profilePhone,
    super.key,
  });

  final String initialName;
  final String initialPhone;
  final String profileName;
  final String profilePhone;

  @override
  State<RecipientSheet> createState() => _RecipientSheetState();
}

class _RecipientSheetState extends State<RecipientSheet> {
  late final _name = TextEditingController(text: widget.initialName);
  late final _phone = TextEditingController(
    text: UzbekPhone.formatLocal(UzbekPhone.localDigits(widget.initialPhone)),
  );
  String? _phoneError;
  String? _nameError;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _save() {
    final l10n = AppLocalizations.of(context);
    final normalized = UzbekPhone.normalize(_phone.text);
    // Bo'sh ism ham qabul qilinardi — kuryer kimni so'rashini bilmaydi.
    final nameMissing = _name.text.trim().isEmpty;
    if (normalized == null || nameMissing) {
      setState(() {
        _nameError = nameMissing ? l10n.checkoutRecipientNameRequired : null;
        _phoneError = normalized == null
            ? l10n.checkoutRecipientPhoneInvalid
            : null;
      });
      return;
    }
    Navigator.pop(context, (name: _name.text.trim(), phone: normalized));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Kichik ekranda klaviatura ochilganda tugmalar uning ostida qolmasin:
    // tarkib suriladi.
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.checkoutRecipient,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 16),
          TextField(
            key: const ValueKey('recipient-name'),
            controller: _name,
            maxLength: 120,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.name],
            onChanged: (_) {
              if (_nameError != null) setState(() => _nameError = null);
            },
            decoration: InputDecoration(
              labelText: l10n.checkoutRecipientName,
              errorText: _nameError,
              // "0/120" hisoblagichi keraksiz shovqin edi.
              counterText: '',
            ),
          ),
          const SizedBox(height: 8),
          PhoneField(
            key: const ValueKey('recipient-phone'),
            controller: _phone,
            errorText: _phoneError,
            onChanged: (_) {
              if (_phoneError != null) setState(() => _phoneError = null);
            },
            onSubmitted: _save,
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const ValueKey('recipient-save'),
            onPressed: _save,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            child: Text(l10n.checkoutRecipientSave),
          ),
          if (widget.profilePhone.isNotEmpty)
            TextButton(
              key: const ValueKey('recipient-reset'),
              onPressed: () => Navigator.pop(context, (
                name: widget.profileName,
                phone: widget.profilePhone,
              )),
              child: Text(l10n.checkoutRecipientReset),
            ),
        ],
      ),
    );
  }
}
