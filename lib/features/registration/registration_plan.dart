/// The sign-up plan returned by `get_registration_plan`.
///
/// The app asks these questions and no others. A server suggestion
/// (`state: prefilled`) is not shown as a chosen answer.
class RegistrationPlan {
  const RegistrationPlan({
    required this.role,
    required this.steps,
    required this.answered,
    required this.total,
    this.status,
    this.nextStep,
    this.nextKey,
  });

  final String role;
  final String? status;
  final String? nextStep;
  final String? nextKey;
  final int answered;
  final int total;
  final List<RegistrationStep> steps;

  RegistrationStep? stepByKey(String key) {
    for (final step in steps) {
      if (step.key == key) {
        return step;
      }
    }
    return null;
  }

  RegistrationField? fieldByKey(String key) {
    for (final step in steps) {
      for (final field in step.fields) {
        if (field.key == key) {
          return field;
        }
      }
    }
    return null;
  }

  /// Page to open: the first unfinished step in the plan's own order
  /// (account, consent, basic, then the role steps). The server's `next`
  /// field skips the mobile and consent steps, so it is only a fallback.
  int get resumeIndex {
    final pending = steps.indexWhere((step) => !step.complete);
    if (pending >= 0) {
      return pending;
    }
    final next = nextStep;
    if (next != null) {
      final index = steps.indexWhere((step) => step.key == next);
      if (index >= 0) {
        return index;
      }
    }
    if (steps.isEmpty) {
      return 0;
    }
    return steps.length - 1;
  }

  /// Leading steps that sign-in itself finished: the mobile (`account`)
  /// step once the number is verified. A new sign-up does not count them,
  /// so its first page reads "Step 1 of N".
  int get signInStepsDone {
    var done = 0;
    for (final step in steps) {
      if (step.key != 'account' || !step.complete) {
        break;
      }
      done++;
    }
    return done;
  }

  bool get finished {
    if (steps.isEmpty) {
      return false;
    }
    return nextKey == null && steps.every((step) => step.complete);
  }
}

class RegistrationStep {
  const RegistrationStep({
    required this.key,
    required this.title,
    required this.fields,
    this.subtitle,
    this.complete = false,
  });

  final String key;
  final String title;
  final String? subtitle;
  final bool complete;
  final List<RegistrationField> fields;
}

class RegistrationOption {
  const RegistrationOption({required this.value, required this.label});

  final String value;
  final String label;
}

class RegistrationField {
  const RegistrationField({
    required this.key,
    required this.label,
    required this.input,
    required this.options,
    required this.required,
    required this.state,
    this.help,
    this.validation = const {},
    this.value,
    this.defaultValue,
    this.defaultSource,
  });

  final String key;
  final String label;
  final String? help;
  final String input;
  final List<RegistrationOption> options;
  final Map<String, Object?> validation;
  final bool required;

  /// `answered`, `prefilled`, or `empty`.
  final String state;
  final Object? value;
  final Object? defaultValue;
  final String? defaultSource;

  bool get linkedScreen => const {
    'place',
    'photo',
    'consent',
    'kyc',
    'phone',
    'email',
  }.contains(input);

  /// What the page shows before the person edits it.
  ///
  /// Only an answer they saved. A server suggestion stays unselected.
  Object? get shown {
    if (state == 'answered') {
      return value;
    }
    return null;
  }
}

/// Server message for a failed `save_registration_answer`.
class RegistrationSaveException implements Exception {
  const RegistrationSaveException(this.message);

  final String message;

  @override
  String toString() => message;
}

String registrationErrorText(Object error) {
  if (error is RegistrationSaveException) {
    return error.message;
  }
  final text = error.toString().trim();
  // A raw database error is never shown. A taken mobile gets a plain line.
  if (text.contains('account_contacts_mobile_key')) {
    return 'This mobile number is already on another HOMIZI account. Use a different number.';
  }
  if (text.startsWith('PostgrestException')) {
    return 'That answer could not be saved. Try again.';
  }
  const prefix = 'Exception: ';
  if (text.startsWith(prefix)) {
    return text.substring(prefix.length).trim();
  }
  return text.isEmpty ? 'That answer could not be saved.' : text;
}

bool registrationQuestionSkipped(String message) {
  final folded = message.toLowerCase();
  return folded.contains('does not apply') ||
      folded.contains('not asked') ||
      folded.contains('on its own screen');
}

/// One registration role for the goals picked on the role page.
///
/// A PG operator is `pg_owner`. A roommate or home-sharer is a tenant.
String registrationRoleForGoals(Iterable<String> roles, {bool pg = false}) {
  final picked = roles.toSet();
  if (picked.contains('partner') || picked.contains('broker')) {
    return 'broker';
  }
  final hosts =
      picked.contains('host') ||
      picked.contains('owner') ||
      picked.contains('pg') ||
      picked.contains('pg_owner');
  if (hosts && (pg || picked.contains('pg') || picked.contains('pg_owner'))) {
    return 'pg_owner';
  }
  if (hosts) {
    return 'owner';
  }
  return 'tenant';
}

RegistrationPlan registrationPlanFromJson(Map<String, dynamic> json) {
  final stepsRaw = json['steps'];
  final steps = <RegistrationStep>[];
  if (stepsRaw is List) {
    for (final step in stepsRaw) {
      if (step is Map) {
        steps.add(_step(Map<String, dynamic>.from(step)));
      }
    }
  }
  final next = json['next'];
  final progress = json['progress'];
  return RegistrationPlan(
    role: json['role']?.toString() ?? '',
    status: json['status']?.toString(),
    nextStep: next is Map ? next['step']?.toString() : null,
    nextKey: next is Map ? next['key']?.toString() : null,
    answered: progress is Map ? _int(progress['answered']) : 0,
    total: progress is Map ? _int(progress['total']) : 0,
    steps: steps,
  );
}

RegistrationStep _step(Map<String, dynamic> json) {
  final fieldsRaw = json['fields'];
  final fields = <RegistrationField>[];
  if (fieldsRaw is List) {
    for (final field in fieldsRaw) {
      if (field is Map) {
        fields.add(_field(Map<String, dynamic>.from(field)));
      }
    }
  }
  final subtitle = json['subtitle']?.toString();
  return RegistrationStep(
    key: json['step']?.toString() ?? '',
    title: json['title']?.toString() ?? '',
    subtitle: subtitle == null || subtitle.isEmpty ? null : subtitle,
    complete: json['complete'] == true,
    fields: fields,
  );
}

RegistrationField _field(Map<String, dynamic> json) {
  final options = <RegistrationOption>[];
  final rawOptions = json['options'];
  if (rawOptions is List) {
    for (final option in rawOptions) {
      if (option is Map) {
        final value = option['value']?.toString() ?? '';
        if (value.isEmpty) {
          continue;
        }
        options.add(
          RegistrationOption(
            value: value,
            label: option['label']?.toString() ?? value,
          ),
        );
      }
    }
  }
  final validationRaw = json['validation'];
  final source = json['default_source']?.toString();
  return RegistrationField(
    key: json['key']?.toString() ?? '',
    label: json['label']?.toString() ?? '',
    help: json['help']?.toString(),
    input: json['input']?.toString() ?? 'text',
    options: options,
    validation: validationRaw is Map
        ? Map<String, Object?>.from(validationRaw)
        : const {},
    required: json['required'] == true,
    state: json['state']?.toString() ?? 'empty',
    value: json['value'],
    defaultValue: json['default'],
    defaultSource: source == null || source.isEmpty ? null : source,
  );
}

int _int(Object? raw) {
  if (raw is int) {
    return raw;
  }
  if (raw is num) {
    return raw.toInt();
  }
  return int.tryParse(raw?.toString() ?? '') ?? 0;
}
