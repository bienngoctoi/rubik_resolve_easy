import 'dart:convert';

import '../models/cube_layout.dart';
import '../models/cube_orientation.dart';
import '../models/cube_state.dart';
import '../models/cubie_state.dart';
import '../models/grid_position.dart';
import 'cube_validator.dart';

final class CubeStateCodec {
  const CubeStateCodec();

  static const _version = 1;
  static const _validator = CubeValidator();
  static final _layout = CubeLayout.solved();

  String encode(CubeState state) {
    _validator.requireValid(state);
    return jsonEncode({
      'version': _version,
      'cubies': [
        for (final definition in _layout.cubies)
          _encodeCubie(state.cubieById(definition.id)),
      ],
    });
  }

  Map<String, Object> _encodeCubie(CubieState cubie) => {
    'id': cubie.id,
    'position': [cubie.position.x, cubie.position.y, cubie.position.z],
    'orientation': cubie.orientation.values,
  };

  CubeState decode(String source) {
    final Object? data = jsonDecode(source);
    if (data is! Map<String, dynamic> ||
        data.length != 2 ||
        data['version'] is! int ||
        data['version'] != _version) {
      throw const FormatException('Expected a version 1 cube snapshot.');
    }
    final entries = data['cubies'];
    if (entries is! List || entries.length != _layout.cubies.length) {
      throw const FormatException('Expected 26 cubies.');
    }
    final cubies = entries.map(_decodeCubie).toList();
    final result = _validator.validateCubies(cubies);
    if (!result.isValid) {
      throw FormatException('Invalid cube: ${result.errors.join(', ')}');
    }
    return CubeState(cubies);
  }

  CubieState _decodeCubie(Object? entry) {
    if (entry is! Map<String, dynamic> ||
        entry.length != 3 ||
        entry['id'] is! String) {
      throw const FormatException('Expected a cubie with a string ID.');
    }
    final definition = _layout.byId[entry['id']];
    if (definition == null) throw const FormatException('Unknown cubie ID.');
    final position = _integers(entry['position'], 3, 'position');
    final orientation = _integers(entry['orientation'], 9, 'orientation');
    try {
      return CubieState(
        definition: definition,
        position: GridPosition(position[0], position[1], position[2]),
        orientation: CubeOrientation(orientation),
      );
    } on ArgumentError catch (error) {
      throw FormatException(
        'Invalid pose for ${definition.id}: ${error.message}',
      );
    }
  }

  List<int> _integers(Object? value, int count, String field) {
    if (value is! List ||
        value.length != count ||
        value.any((item) => item is! int)) {
      throw FormatException('Expected $count integers for $field.');
    }
    return value.cast<int>();
  }
}
