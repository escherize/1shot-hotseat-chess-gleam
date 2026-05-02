import chess/board
import chess/moves
import chess/types.{
  type Game, type Square, Game, InProgress, White,
}
import gleam/erlang/process.{type Subject}
import gleam/list
import gleam/option.{None, Some}
import gleam/otp/actor

pub type Message {
  Get(reply_with: Subject(Game))
  Click(square: Square, reply_with: Subject(Game))
  Reset(reply_with: Subject(Game))
}

pub fn start() -> Subject(Message) {
  let assert Ok(started) =
    actor.new(initial_game())
    |> actor.on_message(handle)
    |> actor.start
  started.data
}

pub fn get(subject: Subject(Message)) -> Game {
  actor.call(subject, 1000, fn(reply) { Get(reply) })
}

pub fn click(subject: Subject(Message), square: Square) -> Game {
  actor.call(subject, 1000, fn(reply) { Click(square, reply) })
}

pub fn reset(subject: Subject(Message)) -> Game {
  actor.call(subject, 1000, fn(reply) { Reset(reply) })
}

fn initial_game() -> Game {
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

fn handle(state: Game, msg: Message) -> actor.Next(Game, Message) {
  case msg {
    Get(reply) -> {
      process.send(reply, state)
      actor.continue(state)
    }
    Click(sq, reply) -> {
      let new_state = handle_click(state, sq)
      process.send(reply, new_state)
      actor.continue(new_state)
    }
    Reset(reply) -> {
      let new_state = initial_game()
      process.send(reply, new_state)
      actor.continue(new_state)
    }
  }
}

fn handle_click(game: Game, sq: Square) -> Game {
  case game.selected {
    None -> select_if_own_piece(game, sq)
    Some(from) ->
      case from == sq {
        True -> Game(..game, selected: None)
        False -> {
          let legal = moves.legal_moves(game, from)
          case list.contains(legal, sq) {
            True -> moves.apply_move(game, from, sq)
            False -> select_if_own_piece(game, sq)
          }
        }
      }
  }
}

fn select_if_own_piece(game: Game, sq: Square) -> Game {
  case board.piece_at(game.board, sq) {
    None -> Game(..game, selected: None)
    Some(p) ->
      case p.color == game.turn {
        True -> Game(..game, selected: Some(sq))
        False -> Game(..game, selected: None)
      }
  }
}
