import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'widgets.dart';

String? normalizePhone(String raw) {
  var value = raw.replaceAll(RegExp(r'[\s()\-]'), '');
  if (RegExp(r'^03[0-9]{9}$').hasMatch(value)) {
    value = '+92${value.substring(1)}';
  }
  if (RegExp(r'^923[0-9]{9}$').hasMatch(value)) value = '+$value';
  if (value.startsWith('+92') && !RegExp(r'^\+923[0-9]{9}$').hasMatch(value)) {
    return null;
  }
  return RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(value) ? value : null;
}

class PhoneLogin extends StatefulWidget {
  const PhoneLogin(this.api, this.load, {super.key});
  final CampusApi api;
  final Future<void> Function() load;
  @override
  State<PhoneLogin> createState() => _PhoneLoginState();
}

class _PhoneLoginState extends State<PhoneLogin> {
  final field = TextEditingController();
  Timer? countdown;
  String? phone, challenge, ticket, error;
  int remaining = 0;
  bool busy = false;
  @override
  void dispose() {
    countdown?.cancel();
    field.dispose();
    super.dispose();
  }

  int get step => widget.api.signedIn
      ? 3
      : ticket != null
      ? 2
      : challenge != null
      ? 1
      : 0;

  Future<void> submit({bool resend = false}) async {
    if (busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final value = field.text.trim();
      if (step == 0 || resend) {
        final number = resend ? phone : normalizePhone(value);
        if (number == null) {
          throw const ApiError(
            'Enter a Pakistani mobile number or an international number starting with +.',
          );
        }
        final sent = await widget.api.requestCode(number);
        if (!mounted) return;
        phone = number;
        challenge = sent['challenge'];
        remaining = sent['retry_after'];
        countdown?.cancel();
        countdown = Timer.periodic(const Duration(seconds: 1), (t) {
          if (!mounted || remaining <= 1) t.cancel();
          if (mounted) setState(() => remaining--);
        });
        field.clear();
        TextInput.finishAutofillContext(shouldSave: false);
        return;
      }
      if (step == 1) {
        if (!RegExp(r'^[0-9]{4,10}$').hasMatch(value)) {
          throw const ApiError('Enter the code from your text message.');
        }
        ticket = await widget.api.verifyCode(challenge!, value);
        if (!mounted) return;
        field.clear();
        TextInput.finishAutofillContext(shouldSave: false);
        countdown?.cancel();
        if (ticket != null) return;
      } else if (step == 2) {
        if (!RegExp(r'^[a-zA-Z0-9_]{3,24}$').hasMatch(value)) {
          throw const ApiError('Use 3–24 letters, digits or underscores.');
        }
        await widget.api.chooseName(ticket!, value);
        TextInput.finishAutofillContext(shouldSave: false);
      }
      if (mounted) await widget.load();
    } on ApiError catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Your saved week could not be opened. Retry to keep your existing data.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void startOver() {
    if (widget.api.signedIn) {
      widget.api.signOut();
      return;
    }
    countdown?.cancel();
    field.text = phone ?? '';
    setState(() {
      error = null;
      challenge = null;
      ticket = null;
      remaining = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final index = step;
    final titles = [
      'Sign in by phone',
      'Check your messages',
      'Choose your nickname',
      'Open your week',
    ];
    final labels = ['Mobile number', 'Verification code', 'Nickname', ''];
    final actions = ['Send code', 'Verify code', 'Save nickname', 'Retry'];
    final help = [
      'We’ll send a one-time code by SMS. Standard message rates may apply.',
      'Enter the code sent to ${phone == null ? "" : "••• ${phone!.substring(phone!.length - 4)}"}.',
      'Friends and group members will see this exact nickname. Choose once using 3–24 letters, digits or underscores.',
      'Your number is verified. Load your private timetable and saved chats.',
    ];
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 18),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Align(alignment: Alignment.centerLeft, child: Brand()),
                  gap(22),
                  Cover(
                    desk: index == 2,
                    fraction: .7,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Kicker(
                          'FAST ISLAMABAD',
                          Icons.account_balance_outlined,
                        ),
                        gap(20),
                        Text(
                          'Your week,\nyour people.',
                          style: heading(33, color: paper),
                        ),
                        gap(8),
                      ],
                    ),
                  ),
                  gap(18),
                  Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(titles[index], style: heading(26)),
                        gap(9),
                        Text(
                          help[index],
                          style: type(14, color: secondary, weight: 500),
                        ),
                        gap(18),
                        if (index != 3)
                          TextField(
                            key: ValueKey(index),
                            controller: field,
                            enabled: !busy,
                            autocorrect: false,
                            enableSuggestions: false,
                            keyboardType: [
                              TextInputType.phone,
                              TextInputType.number,
                              TextInputType.text,
                            ][index],
                            autofillHints: [
                              [AutofillHints.telephoneNumber],
                              [AutofillHints.oneTimeCode],
                              [AutofillHints.nickname],
                            ][index],
                            inputFormatters: [
                              if (index == 1)
                                FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(
                                index == 1 ? 10 : 24,
                              ),
                            ],
                            decoration: InputDecoration(
                              labelText: labels[index],
                              hintText: [
                                '03XX XXXXXXX',
                                'SMS code',
                                'e.g. Zaid_25',
                              ][index],
                              prefixIcon: Icon(
                                [
                                  Icons.phone_outlined,
                                  Icons.sms_outlined,
                                  Icons.alternate_email_rounded,
                                ][index],
                              ),
                            ),
                            onSubmitted: (_) => submit(),
                          ),
                        if (error != null) ...[
                          gap(12),
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              error!,
                              style: type(13, color: warning),
                            ),
                          ),
                        ],
                        gap(15),
                        FilledButton(
                          onPressed: busy ? null : submit,
                          child: busy
                              ? const SizedBox.square(
                                  dimension: 19,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(actions[index]),
                        ),
                        if (index == 1)
                          TextButton(
                            onPressed: busy || remaining > 0
                                ? null
                                : () => submit(resend: true),
                            child: Text(
                              remaining > 0
                                  ? 'Resend in ${remaining}s'
                                  : 'Resend code',
                            ),
                          ),
                        if (index > 0)
                          TextButton(
                            onPressed: busy ? null : startOver,
                            child: const Text('Use another number'),
                          ),
                      ],
                    ),
                  ),
                  gap(18),
                  Text(
                    'Your phone number stays private. Your nickname appears in chats.',
                    textAlign: TextAlign.center,
                    style: type(12, color: secondary, weight: 600),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
