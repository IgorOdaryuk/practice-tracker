import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../viewmodels/exercises_view_model.dart';

/// Rebuilds the calling widget when the user renames one of their own
/// exercises, so the plan, the timer card and the report show the new name
/// straight away. Screens tested without the list in the tree just skip it.
void watchExerciseNames(BuildContext context) {
  try {
    context.watch<ExercisesViewModel>();
  } on ProviderNotFoundException {
    // Nothing to follow.
  }
}
