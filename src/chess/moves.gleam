import chess/board as b
import chess/types.{
  type Board, type Color, type Game, type GameStatus, type Square, Bishop,
  Black, Check, Checkmate, Game, InProgress, King, Knight, Pawn, Piece, Queen,
  Rook, Square, Stalemate, White,
}
import gleam/dict
import gleam/list
import gleam/option.{None, Some}

const knight_offsets = [
  #(1, 2),
  #(2, 1),
  #(2, -1),
  #(1, -2),
  #(-1, -2),
  #(-2, -1),
  #(-2, 1),
  #(-1, 2),
]

const king_offsets = [
  #(1, 0),
  #(-1, 0),
  #(0, 1),
  #(0, -1),
  #(1, 1),
  #(1, -1),
  #(-1, 1),
  #(-1, -1),
]

const bishop_dirs = [#(1, 1), #(1, -1), #(-1, 1), #(-1, -1)]

const rook_dirs = [#(1, 0), #(-1, 0), #(0, 1), #(0, -1)]

const queen_dirs = [
  #(1, 0),
  #(-1, 0),
  #(0, 1),
  #(0, -1),
  #(1, 1),
  #(1, -1),
  #(-1, 1),
  #(-1, -1),
]

pub fn pseudo_legal_moves(board: Board, from: Square) -> List(Square) {
  case b.piece_at(board, from) {
    None -> []
    Some(piece) ->
      case piece.kind {
        Pawn -> pawn_moves(board, from, piece.color)
        Knight -> step_moves(board, from, piece.color, knight_offsets)
        Bishop -> slide_moves(board, from, piece.color, bishop_dirs)
        Rook -> slide_moves(board, from, piece.color, rook_dirs)
        Queen -> slide_moves(board, from, piece.color, queen_dirs)
        King -> step_moves(board, from, piece.color, king_offsets)
      }
  }
}

fn step_moves(
  board: Board,
  from: Square,
  color: Color,
  offsets: List(#(Int, Int)),
) -> List(Square) {
  list.filter_map(offsets, fn(off) {
    let #(df, dr) = off
    let to = Square(from.file + df, from.rank + dr)
    case b.in_bounds(to) {
      False -> Error(Nil)
      True ->
        case b.piece_at(board, to) {
          None -> Ok(to)
          Some(p) ->
            case p.color == color {
              True -> Error(Nil)
              False -> Ok(to)
            }
        }
    }
  })
}

fn slide_moves(
  board: Board,
  from: Square,
  color: Color,
  dirs: List(#(Int, Int)),
) -> List(Square) {
  list.flat_map(dirs, fn(dir) {
    let #(df, dr) = dir
    slide_in_dir(board, from, color, df, dr, [])
  })
}

fn slide_in_dir(
  board: Board,
  from: Square,
  color: Color,
  df: Int,
  dr: Int,
  acc: List(Square),
) -> List(Square) {
  let next = Square(from.file + df, from.rank + dr)
  case b.in_bounds(next) {
    False -> list.reverse(acc)
    True ->
      case b.piece_at(board, next) {
        None -> slide_in_dir(board, next, color, df, dr, [next, ..acc])
        Some(p) ->
          case p.color == color {
            True -> list.reverse(acc)
            False -> list.reverse([next, ..acc])
          }
      }
  }
}

fn pawn_moves(board: Board, from: Square, color: Color) -> List(Square) {
  let dir = case color {
    White -> 1
    Black -> -1
  }
  let start_rank = case color {
    White -> 1
    Black -> 6
  }
  let one = Square(from.file, from.rank + dir)
  let two = Square(from.file, from.rank + dir * 2)
  let forward = case b.in_bounds(one) {
    False -> []
    True ->
      case b.piece_at(board, one) {
        Some(_) -> []
        None ->
          case from.rank == start_rank {
            False -> [one]
            True ->
              case b.piece_at(board, two) {
                None -> [one, two]
                Some(_) -> [one]
              }
          }
      }
  }
  let cap_squares = [
    Square(from.file - 1, from.rank + dir),
    Square(from.file + 1, from.rank + dir),
  ]
  let captures =
    list.filter_map(cap_squares, fn(sq) {
      case b.in_bounds(sq) {
        False -> Error(Nil)
        True ->
          case b.piece_at(board, sq) {
            None -> Error(Nil)
            Some(p) ->
              case p.color == color {
                True -> Error(Nil)
                False -> Ok(sq)
              }
          }
      }
    })
  list.append(forward, captures)
}

pub fn find_king(board: Board, color: Color) -> option.Option(Square) {
  dict.fold(board, None, fn(acc, sq, piece) {
    case acc {
      Some(_) -> acc
      None ->
        case piece.kind == King && piece.color == color {
          True -> Some(sq)
          False -> None
        }
    }
  })
}

pub fn is_attacked(board: Board, sq: Square, by_color: Color) -> Bool {
  dict.fold(board, False, fn(acc, from, piece) {
    case acc {
      True -> True
      False ->
        case piece.color == by_color {
          False -> False
          True -> list.contains(pseudo_legal_moves(board, from), sq)
        }
    }
  })
}

pub fn is_in_check(board: Board, color: Color) -> Bool {
  case find_king(board, color) {
    None -> False
    Some(king_sq) -> is_attacked(board, king_sq, types.other_color(color))
  }
}

pub fn legal_moves(game: Game, from: Square) -> List(Square) {
  case b.piece_at(game.board, from) {
    None -> []
    Some(piece) ->
      case piece.color == game.turn {
        False -> []
        True -> {
          let pseudo = pseudo_legal_moves(game.board, from)
          let safe =
            list.filter(pseudo, fn(to) {
              let trial = apply_move_raw(game, from, to)
              !is_in_check(trial.board, piece.color)
            })
          let castling = case piece.kind == King && !piece.has_moved {
            False -> []
            True -> castling_moves(game, from, piece.color)
          }
          list.append(safe, castling)
        }
      }
  }
}

fn castling_moves(game: Game, from: Square, color: Color) -> List(Square) {
  case is_in_check(game.board, color) {
    True -> []
    False -> {
      let kingside = check_castling(game, from, color, 7)
      let queenside = check_castling(game, from, color, 0)
      let acc = case kingside {
        True -> [Square(6, from.rank)]
        False -> []
      }
      case queenside {
        True -> [Square(2, from.rank), ..acc]
        False -> acc
      }
    }
  }
}

fn check_castling(
  game: Game,
  king_from: Square,
  color: Color,
  rook_file: Int,
) -> Bool {
  let rook_sq = Square(rook_file, king_from.rank)
  case b.piece_at(game.board, rook_sq) {
    None -> False
    Some(rook) ->
      case rook.kind == Rook && rook.color == color && !rook.has_moved {
        False -> False
        True -> {
          let between_files = case rook_file {
            7 -> [5, 6]
            _ -> [1, 2, 3]
          }
          let all_empty =
            list.all(between_files, fn(f) {
              case b.piece_at(game.board, Square(f, king_from.rank)) {
                None -> True
                Some(_) -> False
              }
            })
          case all_empty {
            False -> False
            True -> {
              let pass_files = case rook_file {
                7 -> [5, 6]
                _ -> [2, 3]
              }
              list.all(pass_files, fn(f) {
                !is_attacked(
                  game.board,
                  Square(f, king_from.rank),
                  types.other_color(color),
                )
              })
            }
          }
        }
      }
  }
}

pub fn apply_move(game: Game, from: Square, to: Square) -> Game {
  let stepped = apply_move_raw(game, from, to)
  Game(..stepped, status: compute_status(stepped))
}

fn apply_move_raw(game: Game, from: Square, to: Square) -> Game {
  case b.piece_at(game.board, from) {
    None -> game
    Some(piece) -> {
      let captured = b.piece_at(game.board, to)
      let promoted_kind = case
        piece.kind == Pawn && { to.rank == 0 || to.rank == 7 }
      {
        True -> Queen
        False -> piece.kind
      }
      let new_piece = Piece(promoted_kind, piece.color, True)
      let board1 =
        game.board
        |> dict.delete(from)
        |> dict.insert(to, new_piece)
      let board2 = case
        piece.kind == King && int_abs(to.file - from.file) == 2
      {
        False -> board1
        True -> {
          let #(rook_from_file, rook_to_file) = case to.file > from.file {
            True -> #(7, to.file - 1)
            False -> #(0, to.file + 1)
          }
          let rook_from = Square(rook_from_file, from.rank)
          let rook_to = Square(rook_to_file, from.rank)
          case b.piece_at(game.board, rook_from) {
            None -> board1
            Some(rook) ->
              board1
              |> dict.delete(rook_from)
              |> dict.insert(rook_to, Piece(rook.kind, rook.color, True))
          }
        }
      }
      let new_captured = case captured {
        Some(c) -> [c, ..game.captured]
        None -> game.captured
      }
      let log_entry =
        b.square_to_string(from) <> "→" <> b.square_to_string(to)
      Game(
        ..game,
        board: board2,
        turn: types.other_color(game.turn),
        selected: None,
        last_move: Some(#(from, to)),
        captured: new_captured,
        move_log: [log_entry, ..game.move_log],
      )
    }
  }
}

pub fn compute_status(game: Game) -> GameStatus {
  let in_check = is_in_check(game.board, game.turn)
  let has_moves = has_any_legal_move(game)
  case has_moves, in_check {
    False, True -> Checkmate
    False, False -> Stalemate
    True, True -> Check
    True, False -> InProgress
  }
}

pub fn has_any_legal_move(game: Game) -> Bool {
  dict.fold(game.board, False, fn(acc, sq, piece) {
    case acc {
      True -> True
      False ->
        case piece.color == game.turn {
          False -> False
          True ->
            case legal_moves(game, sq) {
              [] -> False
              _ -> True
            }
        }
    }
  })
}

fn int_abs(i: Int) -> Int {
  case i < 0 {
    True -> -i
    False -> i
  }
}
