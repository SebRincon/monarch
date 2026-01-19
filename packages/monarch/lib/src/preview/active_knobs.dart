import 'dart:collection';

import 'active_value.dart';

typedef KnobsValues = Map<String, Object?>;

class ActiveKnobs extends ActiveValue<KnobsValues> {
  KnobsValues _activeKnobs = const {};

  @override
  KnobsValues get value => _activeKnobs;

  @override
  void setValue(KnobsValues newValue) {
    _activeKnobs = UnmodifiableMapView({...newValue});
  }

  @override
  String get valueSetMessage =>
      'active knobs updated (${_activeKnobs.length} values)';
}

final activeKnobs = ActiveKnobs();

