import chess/board as b
import chess/moves
import chess/types.{
  type Game, type Piece, type Square, Black, Check, Checkmate, InProgress,
  Square, Stalemate, White,
}
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string

pub fn page(game: Game) -> String {
  "<!doctype html>"
  <> "<html lang=\"en\">"
  <> "<head>"
  <> "<meta charset=\"utf-8\">"
  <> "<title>Gleam Chess</title>"
  <> "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">"
  <> "<script src=\"https://unpkg.com/htmx.org@1.9.10\" "
  <> "integrity=\"sha384-D1Kt99CQMDuVetoL1lrYwg5t+9QdHe7NLX/SoJYkXDFfX37iInKRy5xLSi8nO7UC\" "
  <> "crossorigin=\"anonymous\"></script>"
  <> "<style>"
  <> css()
  <> "</style>"
  <> "</head>"
  <> "<body>"
  <> "<header>"
  <> "<h1>Gleam Chess</h1>"
  <> "<p class=\"tagline\">Two-player hot-seat chess. Built with Gleam + HTMX.</p>"
  <> "</header>"
  <> "<main>"
  <> game_section(game)
  <> "</main>"
  <> "</body></html>"
}

pub fn game_section(game: Game) -> String {
  "<div id=\"game\">"
  <> render_status(game)
  <> render_board(game)
  <> render_sidebar(game)
  <> "</div>"
}

fn render_status(game: Game) -> String {
  let mover = types.color_name(game.turn)
  let other = types.color_name(types.other_color(game.turn))
  let #(text, class) = case game.status {
    Checkmate -> #("Checkmate. " <> other <> " wins.", "status status-end")
    Stalemate -> #("Stalemate. Draw.", "status status-end")
    Check -> #(mover <> " is in check.", "status status-check")
    InProgress -> #(mover <> " to move.", "status")
  }
  "<div class=\"" <> class <> "\">" <> text <> "</div>"
}

fn render_board(game: Game) -> String {
  let highlights = case game.selected {
    None -> []
    Some(sq) -> moves.legal_moves(game, sq)
  }
  let last_squares = case game.last_move {
    None -> []
    Some(#(from, to)) -> [from, to]
  }
  let king_check = case game.status {
    Check -> moves.find_king(game.board, game.turn)
    Checkmate -> moves.find_king(game.board, game.turn)
    _ -> None
  }
  let ranks = [7, 6, 5, 4, 3, 2, 1, 0]
  let files = [0, 1, 2, 3, 4, 5, 6, 7]
  let rows =
    list.map(ranks, fn(rank) {
      let cells =
        list.map(files, fn(file) {
          render_square(
            game,
            Square(file, rank),
            highlights,
            last_squares,
            king_check,
          )
        })
      "<div class=\"rank\">"
      <> "<div class=\"rank-label\">"
      <> int.to_string(rank + 1)
      <> "</div>"
      <> string.concat(cells)
      <> "</div>"
    })
  let footer =
    "<div class=\"rank rank-files\">"
    <> "<div class=\"rank-label\"></div>"
    <> string.concat(
      list.map(files, fn(f) {
        "<div class=\"file-label\">" <> file_letter(f) <> "</div>"
      }),
    )
    <> "</div>"
  "<div class=\"board\">" <> string.concat(rows) <> footer <> "</div>"
}

fn render_square(
  game: Game,
  sq: Square,
  highlights: List(Square),
  last_squares: List(Square),
  king_check: Option(Square),
) -> String {
  let piece = b.piece_at(game.board, sq)
  let glyph = case piece {
    None -> ""
    Some(p) -> b.piece_glyph(p)
  }
  let light = { sq.file + sq.rank } % 2 == 1
  let base = case light {
    True -> "sq sq-light"
    False -> "sq sq-dark"
  }
  let selected_class = case game.selected == Some(sq) {
    True -> " selected"
    False -> ""
  }
  let legal_class = case list.contains(highlights, sq) {
    True ->
      case piece {
        Some(_) -> " legal-capture"
        None -> " legal"
      }
    False -> ""
  }
  let last_class = case list.contains(last_squares, sq) {
    True -> " last-move"
    False -> ""
  }
  let check_class = case king_check == Some(sq) {
    True -> " in-check"
    False -> ""
  }
  let own_piece = case piece {
    Some(p) -> p.color == game.turn
    None -> False
  }
  let is_legal_dest = list.contains(highlights, sq)
  let interactive_class = case own_piece || is_legal_dest {
    True -> " interactive"
    False -> ""
  }
  let classes =
    base
    <> selected_class
    <> legal_class
    <> last_class
    <> check_class
    <> interactive_class
  let sq_id = b.square_to_string(sq)
  "<button type=\"button\" class=\""
  <> classes
  <> "\" hx-post=\"/click/"
  <> sq_id
  <> "\" hx-target=\"#game\" hx-swap=\"outerHTML\""
  <> " aria-label=\""
  <> sq_id
  <> "\">"
  <> "<span class=\"piece\">"
  <> glyph
  <> "</span>"
  <> "<span class=\"dot\"></span>"
  <> "</button>"
}

fn render_sidebar(game: Game) -> String {
  let by_white = list.filter(game.captured, fn(p) { p.color == Black })
  let by_black = list.filter(game.captured, fn(p) { p.color == White })
  let log_html = render_log(game.move_log)
  "<aside class=\"sidebar\">"
  <> "<div class=\"captured-row\">"
  <> "<div class=\"cap-label\">Captured by White</div>"
  <> "<div class=\"cap-pieces\">"
  <> render_pieces(by_white)
  <> "</div>"
  <> "</div>"
  <> "<div class=\"captured-row\">"
  <> "<div class=\"cap-label\">Captured by Black</div>"
  <> "<div class=\"cap-pieces\">"
  <> render_pieces(by_black)
  <> "</div>"
  <> "</div>"
  <> "<button class=\"reset\" hx-post=\"/reset\" hx-target=\"#game\" hx-swap=\"outerHTML\">"
  <> "↺ New game"
  <> "</button>"
  <> log_html
  <> "</aside>"
}

fn render_pieces(pieces: List(Piece)) -> String {
  case pieces {
    [] -> "<span class=\"cap-empty\">—</span>"
    _ ->
      pieces
      |> list.map(b.piece_glyph)
      |> string.concat
  }
}

fn render_log(log: List(String)) -> String {
  case log {
    [] -> ""
    _ -> {
      let entries =
        log
        |> list.reverse
        |> list.index_map(fn(entry, i) {
          "<li><span class=\"num\">"
          <> int.to_string(i + 1)
          <> ".</span> "
          <> entry
          <> "</li>"
        })
        |> string.concat
      "<details class=\"log\" open><summary>Move log</summary><ol>"
      <> entries
      <> "</ol></details>"
    }
  }
}

fn file_letter(f: Int) -> String {
  case f {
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
}

fn css() -> String {
  "
  :root {
    --bg: #1a1a1d;
    --panel: #232327;
    --text: #e8e8ea;
    --muted: #888892;
    --accent: #d4a574;
    --light: #f0d9b5;
    --dark: #b58863;
    --selected: #f7ec74;
    --legal: rgba(20, 80, 20, 0.55);
    --capture: rgba(220, 60, 60, 0.55);
    --last: rgba(255, 220, 100, 0.35);
    --check: rgba(220, 60, 60, 0.7);
  }
  * { box-sizing: border-box; }
  html, body {
    margin: 0;
    padding: 0;
    background: var(--bg);
    color: var(--text);
    font-family: ui-sans-serif, system-ui, -apple-system, 'Segoe UI', Roboto, sans-serif;
    min-height: 100vh;
  }
  header {
    text-align: center;
    padding: 1.6rem 1rem 0.4rem;
  }
  h1 {
    margin: 0;
    font-size: 1.8rem;
    letter-spacing: 0.05em;
    color: var(--accent);
  }
  .tagline {
    margin: 0.3rem 0 0;
    color: var(--muted);
    font-size: 0.95rem;
  }
  main {
    display: flex;
    justify-content: center;
    padding: 1rem;
  }
  #game {
    display: grid;
    grid-template-columns: minmax(0, auto) 280px;
    grid-template-rows: auto auto;
    gap: 1rem 1.4rem;
    align-items: start;
    max-width: 100%;
  }
  .status, .status-check, .status-end {
    grid-column: 1 / -1;
    text-align: center;
    font-size: 1.05rem;
    padding: 0.6rem 1rem;
    background: var(--panel);
    border-radius: 8px;
    border: 1px solid #2f2f33;
  }
  .status-check { color: #ffb86b; border-color: #6d4520; }
  .status-end { color: #ffd166; border-color: #6d5520; font-weight: 600; }
  .board {
    display: flex;
    flex-direction: column;
    background: #15151a;
    padding: 12px;
    border-radius: 10px;
    box-shadow: 0 12px 28px rgba(0,0,0,0.4);
  }
  .rank { display: flex; }
  .rank-label, .file-label {
    width: 24px;
    height: 64px;
    display: flex;
    align-items: center;
    justify-content: center;
    color: var(--muted);
    font-size: 0.8rem;
    font-variant-numeric: tabular-nums;
  }
  .rank-files .file-label { height: 24px; width: 64px; }
  .sq {
    width: 64px;
    height: 64px;
    border: 0;
    margin: 0;
    padding: 0;
    cursor: default;
    position: relative;
    display: flex;
    align-items: center;
    justify-content: center;
    font-family: 'Segoe UI Symbol', 'Apple Color Emoji', sans-serif;
    transition: background-color 0.08s ease;
  }
  .sq-light { background: var(--light); }
  .sq-dark  { background: var(--dark); }
  .sq.interactive { cursor: pointer; }
  .sq.interactive:hover { filter: brightness(1.07); }
  .sq.selected { box-shadow: inset 0 0 0 4px var(--selected); }
  .sq.last-move { background-image: linear-gradient(var(--last), var(--last)); }
  .sq.in-check { background-image: linear-gradient(var(--check), var(--check)); }
  .sq .piece {
    font-size: 44px;
    line-height: 1;
    color: #111;
    text-shadow: 0 1px 0 rgba(255,255,255,0.4);
    user-select: none;
    pointer-events: none;
    position: relative;
    z-index: 2;
  }
  .sq .dot {
    display: none;
    position: absolute;
    inset: 0;
    pointer-events: none;
  }
  .sq.legal .dot {
    display: block;
    background: radial-gradient(circle, var(--legal) 0 22%, transparent 23%);
  }
  .sq.legal-capture .dot {
    display: block;
    background: radial-gradient(circle, transparent 0 60%, var(--capture) 61% 70%, transparent 71%);
  }
  .sidebar {
    display: flex;
    flex-direction: column;
    gap: 0.8rem;
    width: 280px;
  }
  .captured-row {
    background: var(--panel);
    border: 1px solid #2f2f33;
    border-radius: 8px;
    padding: 0.6rem 0.8rem;
  }
  .cap-label {
    font-size: 0.78rem;
    color: var(--muted);
    text-transform: uppercase;
    letter-spacing: 0.06em;
    margin-bottom: 0.25rem;
  }
  .cap-pieces {
    font-size: 1.4rem;
    line-height: 1.4;
    min-height: 1.6rem;
    color: #fafafa;
    text-shadow: 0 1px 0 rgba(0,0,0,0.4);
  }
  .cap-empty { color: var(--muted); font-size: 1rem; }
  .reset {
    background: var(--accent);
    color: #1a1a1d;
    border: 0;
    padding: 0.7rem 1rem;
    border-radius: 8px;
    font-size: 1rem;
    font-weight: 600;
    cursor: pointer;
  }
  .reset:hover { filter: brightness(1.08); }
  .log {
    background: var(--panel);
    border: 1px solid #2f2f33;
    border-radius: 8px;
    padding: 0.5rem 0.8rem;
  }
  .log summary { cursor: pointer; color: var(--muted); font-size: 0.9rem; }
  .log ol {
    margin: 0.5rem 0 0;
    padding: 0;
    list-style: none;
    font-family: ui-monospace, 'SF Mono', Menlo, monospace;
    font-size: 0.85rem;
    max-height: 280px;
    overflow-y: auto;
  }
  .log li { padding: 0.1rem 0; }
  .log .num { color: var(--muted); display: inline-block; min-width: 2em; }
  @media (max-width: 760px) {
    #game { grid-template-columns: minmax(0, auto); }
    .sidebar { width: auto; }
    .sq { width: 44px; height: 44px; }
    .sq .piece { font-size: 32px; }
    .rank-label, .file-label { width: 20px; height: 44px; }
    .rank-files .file-label { width: 44px; height: 20px; }
  }
  "
}
