import '../models/cube_move.dart';
import '../models/cube_state.dart';
import 'cube_engine.dart';
import 'cube_move_parser.dart';
import 'cube_validator.dart';

final class CubeHistory {
  CubeHistory({CubeEngine engine = const CubeEngine()})
    : this._(engine, CubeState.solved(), null, null);

  CubeHistory.fromState(
    CubeState state, {
    CubeEngine engine = const CubeEngine(),
  }) : this._(
         engine,
         const CubeValidator().requireValid(state).state,
         null,
         null,
       );

  CubeHistory._(this._engine, this.state, this._past, this._future);

  final CubeEngine _engine;
  final CubeState state;
  final _MoveStack? _past;
  final _MoveStack? _future;

  late final List<CubeMove> moves = List.unmodifiable(
    _past?.oldestFirst ?? const <CubeMove>[],
  );
  late final String notation = const CubeMoveParser().format(moves);
  int get redoCount => _future?.length ?? 0;
  CubeMove? get undoMove => _past?.move.inverse;
  CubeMove? get redoMove => _future?.move;

  CubeHistory apply(CubeMove move) => CubeHistory._(
    _engine,
    _engine.apply(state, move),
    _MoveStack(move, _past),
    null,
  );

  CubeHistory applySequence(Iterable<CubeMove> moves) =>
      moves.fold(this, (history, move) => history.apply(move));

  CubeHistory undo() {
    final past = _past;
    if (past == null) return this;
    return CubeHistory._(
      _engine,
      _engine.apply(state, past.move.inverse),
      past.previous,
      _MoveStack(past.move, _future),
    );
  }

  CubeHistory redo() {
    final future = _future;
    if (future == null) return this;
    return CubeHistory._(
      _engine,
      _engine.apply(state, future.move),
      _MoveStack(future.move, _past),
      future.previous,
    );
  }

  CubeHistory reset() => CubeHistory(engine: _engine);
}

final class _MoveStack {
  _MoveStack(this.move, this.previous) : length = 1 + (previous?.length ?? 0);

  final CubeMove move;
  final _MoveStack? previous;
  final int length;

  Iterable<CubeMove> get oldestFirst {
    final stack = <CubeMove>[];
    for (_MoveStack? node = this; node != null; node = node.previous) {
      stack.add(node.move);
    }
    return stack.reversed;
  }
}
