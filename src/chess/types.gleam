import gleam/dict.{type Dict}
import gleam/option.{type Option}

pub type Color {
  White
  Black
}

pub type PieceKind {
  Pawn
  Knight
  Bishop
  Rook
  Queen
  King
}

pub type Piece {
  Piece(kind: PieceKind, color: Color, has_moved: Bool)
}

pub type Square {
  Square(file: Int, rank: Int)
}

pub type Board =
  Dict(Square, Piece)

pub type GameStatus {
  InProgress
  Check
  Checkmate
  Stalemate
}

pub type Game {
  Game(
    board: Board,
    turn: Color,
    selected: Option(Square),
    status: GameStatus,
    last_move: Option(#(Square, Square)),
    captured: List(Piece),
    move_log: List(String),
  )
}

pub fn other_color(c: Color) -> Color {
  case c {
    White -> Black
    Black -> White
  }
}

pub fn color_name(c: Color) -> String {
  case c {
    White -> "White"
    Black -> "Black"
  }
}
