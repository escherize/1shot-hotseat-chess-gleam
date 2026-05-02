import chess/types.{
  type Board, type Piece, type Square, Bishop, Black, King, Knight, Pawn, Piece,
  Queen, Rook, Square, White,
}
import gleam/dict
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string

pub fn in_bounds(sq: Square) -> Bool {
  sq.file >= 0 && sq.file <= 7 && sq.rank >= 0 && sq.rank <= 7
}

pub fn piece_at(board: Board, sq: Square) -> Option(Piece) {
  case dict.get(board, sq) {
    Ok(p) -> Some(p)
    Error(_) -> None
  }
}

pub fn square_to_string(sq: Square) -> String {
  let file_char = case sq.file {
    0 -> "a"
    1 -> "b"
    2 -> "c"
    3 -> "d"
    4 -> "e"
    5 -> "f"
    6 -> "g"
    7 -> "h"
    _ -> "?"
  }
  file_char <> int.to_string(sq.rank + 1)
}

pub fn square_from_string(s: String) -> Result(Square, Nil) {
  case string.to_graphemes(s) {
    [file_str, rank_str] -> {
      let file_result = case file_str {
        "a" -> Ok(0)
        "b" -> Ok(1)
        "c" -> Ok(2)
        "d" -> Ok(3)
        "e" -> Ok(4)
        "f" -> Ok(5)
        "g" -> Ok(6)
        "h" -> Ok(7)
        _ -> Error(Nil)
      }
      use file <- result.try(file_result)
      use rank <- result.try(int.parse(rank_str))
      case rank >= 1 && rank <= 8 {
        True -> Ok(Square(file, rank - 1))
        False -> Error(Nil)
      }
    }
    _ -> Error(Nil)
  }
}

pub fn starting_board() -> Board {
  let board = dict.new()
  let back_rank = [
    #(0, Rook),
    #(1, Knight),
    #(2, Bishop),
    #(3, Queen),
    #(4, King),
    #(5, Bishop),
    #(6, Knight),
    #(7, Rook),
  ]
  let board =
    list.fold(back_rank, board, fn(b, entry) {
      let #(file, kind) = entry
      b
      |> dict.insert(Square(file, 0), Piece(kind, White, False))
      |> dict.insert(Square(file, 7), Piece(kind, Black, False))
    })
  let pawn_files = [0, 1, 2, 3, 4, 5, 6, 7]
  list.fold(pawn_files, board, fn(b, file) {
    b
    |> dict.insert(Square(file, 1), Piece(Pawn, White, False))
    |> dict.insert(Square(file, 6), Piece(Pawn, Black, False))
  })
}

pub fn piece_glyph(p: Piece) -> String {
  case p.color, p.kind {
    White, King -> "♔"
    White, Queen -> "♕"
    White, Rook -> "♖"
    White, Bishop -> "♗"
    White, Knight -> "♘"
    White, Pawn -> "♙"
    Black, King -> "♚"
    Black, Queen -> "♛"
    Black, Rook -> "♜"
    Black, Bishop -> "♝"
    Black, Knight -> "♞"
    Black, Pawn -> "♟"
  }
}
