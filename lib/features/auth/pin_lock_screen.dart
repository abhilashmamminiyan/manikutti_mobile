import 'package:flutter/material.dart';

import '../../core/services/app_lock_service.dart';
import '../../core/theme/app_theme.dart';

/// Simple 4-digit PIN screen supporting both Unlock and Setup modes.
class PinLockScreen extends StatefulWidget {
  const PinLockScreen({super.key, required this.isSetup});

  final bool isSetup;

  @override
  State<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<PinLockScreen> {
  String _entered = '';
  String? _firstPin;
  String? _error;

  String get _title {
    if (!widget.isSetup) return 'Enter 4-Digit PIN';
    return _firstPin == null ? 'Set 4-Digit PIN' : 'Confirm Your PIN';
  }

  String get _subtitle {
    if (!widget.isSetup) return 'Unlock Manikutti to view your 2027 data.';
    return _firstPin == null
        ? 'Choose a quick PIN to protect this app.'
        : 'Re-enter the same 4 digits to confirm.';
  }

  Future<void> _onDigit(String digit) async {
    if (_entered.length >= 4) return;
    setState(() {
      _entered += digit;
      _error = null;
    });

    if (_entered.length < 4) return;

    if (widget.isSetup) {
      if (_firstPin == null) {
        await Future<void>.delayed(const Duration(milliseconds: 120));
        if (!mounted) return;
        setState(() {
          _firstPin = _entered;
          _entered = '';
        });
      } else if (_entered == _firstPin) {
        await AppLockService.instance.setPin(_entered);
        if (mounted) Navigator.of(context).pop(true);
      } else {
        setState(() {
          _error = 'PINs did not match. Try again.';
          _firstPin = null;
          _entered = '';
        });
      }
    } else {
      final ok = AppLockService.instance.verifyPin(_entered);
      if (!ok) {
        setState(() {
          _error = 'Wrong PIN. Try again.';
          _entered = '';
        });
      }
    }
  }

  void _onBackspace() {
    if (_entered.isEmpty) return;
    setState(() {
      _entered = _entered.substring(0, _entered.length - 1);
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: widget.isSetup
          ? AppBar(
              title: const Text(
                'App Lock',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            )
          : null,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.lock_outline,
                size: 48,
                color: AppTheme.brandTeal,
              ),
              const SizedBox(height: 16),
              Text(
                _title,
                style: textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _subtitle,
                style: textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(4, (index) {
                  final filled = index < _entered.length;
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: filled ? AppTheme.brandTeal : Colors.transparent,
                      border: Border.all(
                        color: filled ? AppTheme.brandTeal : Colors.grey,
                        width: 2,
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 20,
                child: _error == null
                    ? null
                    : Text(
                        _error!,
                        style: const TextStyle(
                          color: AppTheme.expenseRed,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
              const SizedBox(height: 20),
              for (final row in const [
                ['1', '2', '3'],
                ['4', '5', '6'],
                ['7', '8', '9'],
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: row
                        .map(
                          (digit) => _PinKey(
                            label: digit,
                            onTap: () => _onDigit(digit),
                          ),
                        )
                        .toList(),
                  ),
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  const SizedBox(width: 68, height: 68),
                  _PinKey(label: '0', onTap: () => _onDigit('0')),
                  SizedBox(
                    width: 68,
                    height: 68,
                    child: IconButton(
                      tooltip: 'Backspace',
                      onPressed: _onBackspace,
                      icon: const Icon(Icons.backspace_outlined),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PinKey extends StatelessWidget {
  const _PinKey({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 68,
      height: 68,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          shape: const CircleBorder(),
          padding: EdgeInsets.zero,
        ),
        onPressed: onTap,
        child: Text(
          label,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
