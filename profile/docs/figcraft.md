# FigCraft (design tool)

When the user asks for a design in FigCraft, or to open something with it, start the app yourself; don't ask the user to do it.

1. Check the control port: `lsof -nP -iTCP:7979 -sTCP:LISTEN`. Listening: go ahead.
2. Not listening: run `open -n -a FigCraft --args --control 7979`, then wait until the port listens (a few seconds).
3. Never quit a FigCraft window that runs without the control port: it may hold unsaved work. `-n` opens a second instance beside it.
4. The `figcraft-app` MCP server (`figcraft-cli mcp --attach 7979`) only attaches to an app started with `--control 7979`, and it closes at once ("Connection closed") when nothing listens. If its tools are still missing once the port listens, ask the user to run `/mcp` and reconnect `figcraft-app`: an agent cannot reconnect an MCP server itself.
