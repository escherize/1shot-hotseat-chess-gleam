import chess/board
import chess/moves
import chess/types.{
  type Game, Black, Game, InProgress, Knight, Pawn, Piece, Square, White,
}
import gleam/dict
import gleam/list
import gleam/option.{None, Some}
import gleeunit

pub fn main() -> Nil {
  gleeunit.main()
}

fn fresh_game() -> Game {
  Game(
    board: board.starting_board(),
    turn: White,
    selected: None,
    status: InProgress,
    last_move: None,
    captured: [],
    move_log: [],
  )
}

pub fn square_roundtrip_test() {
  let assert Ok(sq) = board.square_from_string("e4")
  assert sq == Square(4, 3)
  assert board.square_to_string(sq) == "e4"
}

pub fn starting_board_has_32_pieces_test() {
  let pieces = dict.size(board.starting_board())
  assert pieces == 32
}

pub fn pawn_has_two_initial_moves_test() {
  let game = fresh_game()
  let assert Ok(e2) = board.square_from_string("e2")
  let mvs = moves.legal_moves(game, e2)
  assert list.length(mvs) == 2
  let assert Ok(e3) = board.square_from_string("e3")
  let assert Ok(e4) = board.square_from_string("e4")
  assert list.contains(mvs, e3)
  assert list.contains(mvs, e4)
}

pub fn knight_has_two_initial_moves_test() {
  let game = fresh_game()
  let assert Ok(b1) = board.square_from_string("b1")
  let mvs = moves.legal_moves(game, b1)
  assert list.length(mvs) == 2
}

pub fn cannot_move_opponents_piece_test() {
  let game = fresh_game()
  let assert Ok(e7) = board.square_from_string("e7")
  // White's turn; e7 is a black pawn
  assert moves.legal_moves(game, e7) == []
}

pub fn applying_move_flips_turn_test() {
  let game = fresh_game()
  let assert Ok(e2) = board.square_from_string("e2")
  let assert Ok(e4) = board.square_from_string("e4")
  let next = moves.apply_move(game, e2, e4)
  assert next.turn == Black
  // e4 should now have a white pawn
  let assert Some(piece) = board.piece_at(next.board, e4)
  assert piece == Piece(Pawn, White, True)
  // e2 should be empty
  assert board.piece_at(next.board, e2) == None
}

pub fn fools_mate_is_checkmate_test() {
  // 1. f3 e5  2. g4?? Qh4#
  let game = fresh_game()
  let assert Ok(f2) = board.square_from_string("f2")
  let assert Ok(f3) = board.square_from_string("f3")
  let assert Ok(e7) = board.square_from_string("e7")
  let assert Ok(e5) = board.square_from_string("e5")
  let assert Ok(g2) = board.square_from_string("g2")
  let assert Ok(g4) = board.square_from_string("g4")
  let assert Ok(d8) = board.square_from_string("d8")
  let assert Ok(h4) = board.square_from_string("h4")
  let g1 =
    game
    |> moves.apply_move(f2, f3)
    |> moves.apply_move(e7, e5)
    |> moves.apply_move(g2, g4)
    |> moves.apply_move(d8, h4)
  assert g1.status == types.Checkmate
}

pub fn promotion_to_queen_test() {
  // Hand-build a position: white pawn on a7, nothing on a8, kings off the relevant file
  let board_pos =
    dict.new()
    |> dict.insert(Square(0, 6), Piece(Pawn, White, True))
    |> dict.insert(Square(4, 0), Piece(types.King, White, True))
    |> dict.insert(Square(4, 7), Piece(types.King, Black, True))
  let game =
    Game(
      board: board_pos,
      turn: White,
      selected: None,
      status: InProgress,
      last_move: None,
      captured: [],
      move_log: [],
    )
  let assert Ok(a7) = board.square_from_string("a7")
  let assert Ok(a8) = board.square_from_string("a8")
  let after = moves.apply_move(game, a7, a8)
  let assert Some(p) = board.piece_at(after.board, a8)
  assert p.kind == types.Queen
  assert p.color == White
}

pub fn knight_initial_path_test() {
  let game = fresh_game()
  let assert Ok(b1) = board.square_from_string("b1")
  let assert Ok(c3) = board.square_from_string("c3")
  let after = moves.apply_move(game, b1, c3)
  let assert Some(p) = board.piece_at(after.board, c3)
  assert p == Piece(Knight, White, True)
}
