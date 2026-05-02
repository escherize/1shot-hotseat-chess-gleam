import chess/board
import chess/game_state
import chess/render
import gleam/erlang/process
import gleam/http
import mist
import wisp
import wisp/wisp_mist

pub fn main() -> Nil {
  wisp.configure_logger()
  let secret = wisp.random_string(64)
  let game = game_state.start()

  let handler = fn(req) { handle_request(req, game) }

  let assert Ok(_) =
    handler
    |> wisp_mist.handler(secret)
    |> mist.new
    |> mist.port(port())
    |> mist.bind("0.0.0.0")
    |> mist.start

  process.sleep_forever()
}

fn port() -> Int {
  3000
}

fn handle_request(
  req: wisp.Request,
  game: process.Subject(game_state.Message),
) -> wisp.Response {
  case wisp.path_segments(req), req.method {
    [], http.Get -> {
      let g = game_state.get(game)
      wisp.html_response(render.page(g), 200)
    }

    ["click", square_str], http.Post ->
      case board.square_from_string(square_str) {
        Error(_) -> wisp.bad_request("invalid square")
        Ok(sq) -> {
          let g = game_state.click(game, sq)
          wisp.html_response(render.game_section(g), 200)
        }
      }

    ["reset"], http.Post -> {
      let g = game_state.reset(game)
      wisp.html_response(render.game_section(g), 200)
    }

    _, _ -> wisp.not_found()
  }
}
