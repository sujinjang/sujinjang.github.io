#!/bin/bash
set -e
# Jekyll development server for local testing
#
# Usage:
#   ./serve.sh            start the server (Ctrl+C stops it)
#   ./serve.sh start      same as above
#   ./serve.sh stop       stop a running server (even one started in another terminal)
#   ./serve.sh restart    stop, then start again

cd "$(dirname "$0")"

HOST=127.0.0.1
PORT=4000
PID_FILE=".jekyll-serve.pid"

stop_server() {
  local stopped=0

  # 1) Server started by this script (PID recorded)
  if [ -f "$PID_FILE" ]; then
    local pid
    pid=$(cat "$PID_FILE")
    if kill -0 "$pid" 2>/dev/null; then
      echo "Stopping Jekyll server (PID $pid)..."
      kill "$pid" 2>/dev/null || true
      stopped=1
    fi
    rm -f "$PID_FILE"
  fi

  # 2) Any other 'jekyll serve' still running (e.g. started manually)
  if pgrep -f "jekyll serve" >/dev/null 2>&1; then
    echo "Stopping remaining 'jekyll serve' processes..."
    pkill -f "jekyll serve" 2>/dev/null || true
    stopped=1
  fi

  # Wait briefly for the port to be released
  if [ "$stopped" -eq 1 ]; then
    for _ in 1 2 3 4 5; do
      pgrep -f "jekyll serve" >/dev/null 2>&1 || break
      sleep 1
    done
    if pgrep -f "jekyll serve" >/dev/null 2>&1; then
      echo "Server did not exit; forcing it..."
      pkill -9 -f "jekyll serve" 2>/dev/null || true
    fi
    echo "Jekyll server stopped."
  else
    echo "No Jekyll server is running."
  fi
}

start_server() {
  if pgrep -f "jekyll serve" >/dev/null 2>&1; then
    echo "A Jekyll server is already running (http://localhost:$PORT/)."
    echo "Run './serve.sh stop' or './serve.sh restart' first."
    exit 1
  fi

  echo ""
  echo "The site will be available at:"
  echo "http://localhost:$PORT/index.html"
  echo ""

  # Install Bundler if missing
  if ! command -v bundle >/dev/null 2>&1; then
    echo "Bundler not found; installing bundler..."
    gem install bundler
  fi

  # Install Jekyll's optional Ruby stdlib dependency if required
  if ! gem list -i '^base64$' -v '0.3.0' >/dev/null 2>&1; then
    echo "Installing base64 gem dependency..."
    gem install base64
  fi

  # Ensure bundle dependencies are installed before serving
  bundle check >/dev/null 2>&1 || bundle install

  echo "Starting Jekyll development server... (press Ctrl+C to stop)"
  # --force_polling: file-change events from Windows don't reach WSL on /mnt/c,
  # so poll for changes to rebuild immediately after each save.
  bundle exec jekyll serve --host="$HOST" --port="$PORT" --force_polling &
  SERVER_PID=$!
  echo "$SERVER_PID" > "$PID_FILE"

  # Stop the server when this script is interrupted (Ctrl+C) or terminated
  trap 'echo ""; stop_server; exit 0' INT TERM

  # Wait for server to start and open browser
  sleep 3
  if command -v explorer.exe >/dev/null 2>&1; then
    explorer.exe "http://localhost:$PORT/" 2>/dev/null || true
  elif command -v xdg-open >/dev/null 2>&1; then
    xdg-open "http://localhost:$PORT/" 2>/dev/null || true
  fi

  # Keep the server running
  wait "$SERVER_PID" || true
  rm -f "$PID_FILE"
}

case "${1:-start}" in
  start)   start_server ;;
  stop)    stop_server ;;
  restart) stop_server; start_server ;;
  *)
    echo "Usage: $0 [start|stop|restart]"
    exit 1
    ;;
esac
